use std::sync::{
    atomic::{AtomicBool, AtomicI32, Ordering},
    mpsc, Arc, Mutex,
};
use std::thread;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use gm_core::{
    is_draw_gesture_supported_process, is_process_excluded, ui_strings, FlingState,
    GestureOutcome, GestureTracker, LockDecision, MoveResizeSession, MoveUpdate, Rect, ScrollStyle,
};
use gm_overlay::{OverlayKind, OverlayPayload};
use gm_platform::{
    HookCallback, HookDecision, InputEvent, InputHook, Modifiers, MouseButtonKind, WindowManager,
};
use tauri::{AppHandle, Manager};

use crate::engine_actions::{execute_task, vk_matches_hotkey, vk_to_ascii_char, EngineTask};
use crate::{overlay, AppState};

pub struct InputEngine {
    hook: Mutex<Box<dyn InputHook>>,
    running: Arc<AtomicBool>,
}

impl InputEngine {
    pub fn start(app: AppHandle) -> Self {
        let running = Arc::new(AtomicBool::new(true));
        let (tx, rx) = mpsc::channel::<EngineTask>();

        let worker_app = app.clone();
        thread::Builder::new()
            .name("gm-engine-worker".to_string())
            .spawn(move || {
                while let Ok(task) = rx.recv() {
                    execute_task(&worker_app, task);
                }
            })
            .ok();

        let fling_slot: Arc<Mutex<Option<FlingState>>> = Arc::new(Mutex::new(None));
        let cursor_x = Arc::new(AtomicI32::new(0));
        let cursor_y = Arc::new(AtomicI32::new(0));

        // Fling ticker (~60Hz) + Periodic 1s ticker (EyeCare, Idle Lock, PopupBlocker)
        let tick_running = Arc::clone(&running);
        let tick_fling = Arc::clone(&fling_slot);
        let tick_tx = tx.clone();
        let tick_x = Arc::clone(&cursor_x);
        let tick_y = Arc::clone(&cursor_y);
        thread::Builder::new()
            .name("gm-engine-ticker".to_string())
            .spawn(move || {
                let mut last_periodic = Instant::now();
                while tick_running.load(Ordering::Relaxed) {
                    thread::sleep(Duration::from_millis(16));
                    let step_scroll = tick_fling
                        .lock()
                        .ok()
                        .and_then(|mut guard| {
                            let fling = guard.as_mut()?;
                            let steps = fling.step(
                                0.016,
                                tick_x.load(Ordering::Relaxed),
                                tick_y.load(Ordering::Relaxed),
                            );
                            if !fling.active {
                                *guard = None;
                            }
                            if steps != 0 { Some(steps * 120) } else { None }
                        });
                    if let Some(delta) = step_scroll {
                        let _ = tick_tx.send(EngineTask::Scroll(delta));
                    }
                    if last_periodic.elapsed() >= Duration::from_secs(1) {
                        last_periodic = Instant::now();
                        let _ = tick_tx.send(EngineTask::PeriodicTick);
                    }
                }
            })
            .ok();

        let tracker = Arc::new(Mutex::new(GestureTracker::default()));
        let mr_session: Arc<Mutex<Option<MoveResizeSession>>> = Arc::new(Mutex::new(None));
        let left_down = Arc::new(AtomicBool::new(false));
        let cb_app = app.clone();
        let cb_tx = tx;
        let cb_fling = Arc::clone(&fling_slot);
        let cb_x = Arc::clone(&cursor_x);
        let cb_y = Arc::clone(&cursor_y);

        let cb: HookCallback = Arc::new(move |event| {
            let state = cb_app.state::<AppState>();
            let now_ms = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .map(|d| d.as_millis() as u64)
                .unwrap_or(0);

            // 1. Ưu tiên cao nhất: LockManager
            let is_locked = state
                .lock
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .is_locked();
            if is_locked {
                return handle_locked_event(&state, &cb_tx, event);
            }

            match event {
                InputEvent::Key { vk, down, modifiers } => {
                    if down {
                        let cfg = state.config.lock().unwrap_or_else(|e| e.into_inner());
                        if cfg.all_hotkeys_enabled {
                            if let Some(task) = match_global_hotkey(vk, modifiers, &cfg) {
                                let _ = cb_tx.send(task);
                                return HookDecision::Consume;
                            }
                        }
                    }
                    HookDecision::Pass
                }
                InputEvent::MouseWheel { delta, .. } => {
                    let is_right_tracking = tracker
                        .lock()
                        .ok()
                        .is_some_and(|g| g.is_active());
                    if is_right_tracking {
                        let _ = cb_tx.send(EngineTask::KeyCombo(if delta > 0 {
                            "PageUp"
                        } else {
                            "PageDown"
                        }));
                        return HookDecision::Consume;
                    }
                    if left_down.load(Ordering::Relaxed) {
                        let vol_on = state
                            .config
                            .lock()
                            .unwrap_or_else(|e| e.into_inner())
                            .volume_control_enabled;
                        if vol_on {
                            let _ = cb_tx.send(EngineTask::StepVolume(if delta > 0 {
                                2
                            } else {
                                -2
                            }));
                            return HookDecision::Consume;
                        }
                    }
                    HookDecision::Pass
                }
                InputEvent::MouseButton {
                    button: MouseButtonKind::Left,
                    down,
                    x,
                    y,
                } => {
                    left_down.store(down, Ordering::Relaxed);
                    cb_x.store(x, Ordering::Relaxed);
                    cb_y.store(y, Ordering::Relaxed);
                    if down {
                        if try_begin_move_resize(&state, &mr_session, x, y, true, now_ms) {
                            return HookDecision::Consume;
                        }
                    } else if mr_session
                        .lock()
                        .ok()
                        .and_then(|mut g| g.take())
                        .is_some()
                    {
                        let _ = cb_tx.send(EngineTask::HideOsd);
                        return HookDecision::Consume;
                    }
                    HookDecision::Pass
                }
                InputEvent::MouseButton {
                    button: MouseButtonKind::Right,
                    down: true,
                    x,
                    y,
                } => {
                    cb_x.store(x, Ordering::Relaxed);
                    cb_y.store(y, Ordering::Relaxed);
                    if try_begin_move_resize(&state, &mr_session, x, y, false, now_ms) {
                        return HookDecision::Consume;
                    }
                    if !state.gesture_enabled.load(Ordering::Relaxed) {
                        return HookDecision::Pass;
                    }
                    let was_braking = cb_fling
                        .lock()
                        .ok()
                        .and_then(|mut g| g.take())
                        .is_some();
                    let (scroll_style, excluded) = {
                        let cfg = state.config.lock().unwrap_or_else(|e| e.into_inner());
                        (
                            ScrollStyle::from_u8(cfg.scroll_style),
                            cfg.excluded_apps.clone(),
                        )
                    };
                    let (should_skip, supports_draw) = check_active_window(&excluded);
                    if should_skip {
                        return HookDecision::Pass;
                    }
                    if let Ok(mut guard) = tracker.lock() {
                        guard.set_scroll_style(scroll_style);
                        guard.on_right_down(x, y, supports_draw, was_braking);
                    }
                    HookDecision::Consume
                }
                InputEvent::MouseButton {
                    button: MouseButtonKind::Right,
                    down: false,
                    x,
                    y,
                } => {
                    cb_x.store(x, Ordering::Relaxed);
                    cb_y.store(y, Ordering::Relaxed);
                    if mr_session
                        .lock()
                        .ok()
                        .and_then(|mut g| g.take())
                        .is_some()
                    {
                        let _ = cb_tx.send(EngineTask::HideOsd);
                        return HookDecision::Consume;
                    }
                    let was_active = tracker.lock().ok().is_some_and(|g| g.is_active());
                    if !was_active {
                        return HookDecision::Pass;
                    }
                    let outcome = tracker
                        .lock()
                        .ok()
                        .map(|mut g| g.on_right_up(x, y, now_ms))
                        .unwrap_or(GestureOutcome::None);
                    overlay::hide_overlay(&cb_app, OverlayKind::GestureHint);
                    match outcome {
                        GestureOutcome::Execute(action) => {
                            let _ = cb_tx.send(EngineTask::GestureAction(action));
                        }
                        GestureOutcome::PassRightClick => {
                            let _ = cb_tx.send(EngineTask::RightClick);
                        }
                        GestureOutcome::StartFling(fling) => {
                            if let Ok(mut guard) = cb_fling.lock() {
                                *guard = Some(fling);
                            }
                        }
                        GestureOutcome::Braked | GestureOutcome::None => {}
                    }
                    HookDecision::Consume
                }
                InputEvent::MouseMove { x, y } => {
                    cb_x.store(x, Ordering::Relaxed);
                    cb_y.store(y, Ordering::Relaxed);
                    if let Ok(mut guard) = mr_session.lock() {
                        if let Some(session) = guard.as_mut() {
                            if let Some(rect) = session.update(x, y, now_ms) {
                                let show_osd = state
                                    .config
                                    .lock()
                                    .unwrap_or_else(|e| e.into_inner())
                                    .mr_osd;
                                let _ = cb_tx.send(EngineTask::MoveResizeRect {
                                    id: session.window_id,
                                    rect,
                                    show_osd,
                                });
                            }
                            return HookDecision::Pass;
                        }
                    }
                    let update = tracker
                        .lock()
                        .ok()
                        .map(|mut g| g.on_move(x, y, now_ms))
                        .unwrap_or(MoveUpdate::None);
                    match update {
                        MoveUpdate::ScrollSteps(steps) => {
                            let _ = cb_tx.send(EngineTask::Scroll(steps * 120));
                        }
                        MoveUpdate::HintChanged { path, action } => {
                            let lang = *state.language.lock().unwrap_or_else(|e| e.into_inner());
                            let label = action
                                .and_then(|act| ui_strings(lang).get(act.hint_key()).cloned())
                                .unwrap_or_default();
                            overlay::emit_overlay(
                                &cb_app,
                                &OverlayPayload::GestureHint { code: path, label },
                            );
                        }
                        MoveUpdate::None => {}
                    }
                    HookDecision::Pass
                }
                _ => HookDecision::Pass,
            }
        });

        let mut hook = create_platform_hook(cb);
        let _ = hook.start();
        Self {
            hook: Mutex::new(hook),
            running,
        }
    }

    pub fn stop(&self) {
        self.running.store(false, Ordering::Relaxed);
        if let Ok(mut guard) = self.hook.lock() {
            let _ = guard.stop();
        }
    }
}

impl Drop for InputEngine {
    fn drop(&mut self) {
        self.stop();
    }
}

fn handle_locked_event(
    state: &AppState,
    tx: &mpsc::Sender<EngineTask>,
    event: InputEvent,
) -> HookDecision {
    let mut lock = state.lock.lock().unwrap_or_else(|e| e.into_inner());
    match event {
        InputEvent::Key { vk, down, modifiers } => {
            let is_cad = modifiers.ctrl && modifiers.alt && vk == 0x2E;
            if is_cad {
                return HookDecision::Pass;
            }
            if down {
                if let Some(ch) = vk_to_ascii_char(vk) {
                    if lock.feed_char(ch) == LockDecision::UnlockedByKeyword {
                        let _ = tx.send(EngineTask::LockUnlocked);
                        return HookDecision::Consume;
                    }
                }
            }
            if lock.evaluate_key(vk, false) == LockDecision::Block {
                HookDecision::Consume
            } else {
                HookDecision::Pass
            }
        }
        InputEvent::MouseMove { .. } => {
            if lock.evaluate_mouse(true, false) == LockDecision::Block {
                HookDecision::Consume
            } else {
                HookDecision::Pass
            }
        }
        InputEvent::MouseWheel { .. } => {
            if lock.evaluate_mouse(false, true) == LockDecision::Block {
                HookDecision::Consume
            } else {
                HookDecision::Pass
            }
        }
        InputEvent::MouseButton { .. } => {
            if lock.evaluate_mouse(false, false) == LockDecision::Block {
                HookDecision::Consume
            } else {
                HookDecision::Pass
            }
        }
    }
}

fn match_global_hotkey(
    vk: u32,
    mods: Modifiers,
    cfg: &gm_core::AppConfig,
) -> Option<EngineTask> {
    if cfg.aot_enabled && vk_matches_hotkey(vk, mods, &cfg.aot_hotkey) {
        return Some(EngineTask::ToggleAot);
    }
    if cfg.win_min_enabled && vk_matches_hotkey(vk, mods, &cfg.win_min_hotkey) {
        return Some(EngineTask::MinimizeActive);
    }
    if cfg.win_min_enabled && vk_matches_hotkey(vk, mods, &cfg.win_rest_hotkey) {
        return Some(EngineTask::RestoreLast);
    }
    if cfg.aws_enabled && vk_matches_hotkey(vk, mods, &cfg.aws_fwd_hotkey) {
        return Some(EngineTask::CycleAppWindow(true));
    }
    if cfg.aws_enabled && vk_matches_hotkey(vk, mods, &cfg.aws_back_hotkey) {
        return Some(EngineTask::CycleAppWindow(false));
    }
    if cfg.mic_enabled && vk_matches_hotkey(vk, mods, &cfg.mic_toggle_hotkey) {
        return Some(EngineTask::ToggleMic);
    }
    if cfg.screen_off_enabled && vk_matches_hotkey(vk, mods, &cfg.screen_off_hotkey) {
        return Some(EngineTask::ScreenOff);
    }
    if vk_matches_hotkey(vk, mods, &cfg.lock_center_hotkey) {
        return Some(EngineTask::LockFull);
    }
    if vk_matches_hotkey(vk, mods, &cfg.sticky_note_hotkey) {
        return Some(EngineTask::OpenQuickNote);
    }
    if cfg.quick_text_enabled && vk_matches_hotkey(vk, mods, &cfg.quick_text_hotkey) {
        return Some(EngineTask::OpenDashboard);
    }
    None
}

fn try_begin_move_resize(
    state: &AppState,
    mr_session: &Arc<Mutex<Option<MoveResizeSession>>>,
    x: i32,
    y: i32,
    is_move: bool,
    now_ms: u64,
) -> bool {
    let (enabled, modifier, game_mode, excluded) = {
        let cfg = state.config.lock().unwrap_or_else(|e| e.into_inner());
        (
            cfg.mr_enabled,
            cfg.mr_modifier.clone(),
            cfg.mr_game_mode,
            cfg.mr_excluded_apps.clone(),
        )
    };
    if !enabled {
        return false;
    }
    let mods = get_current_modifiers();
    let mod_held = if modifier.eq_ignore_ascii_case("win") {
        mods.meta
    } else {
        mods.alt
    };
    if !mod_held {
        return false;
    }

    #[cfg(target_os = "windows")]
    {
        let wm = gm_platform::windows::WinWindowManager;
        let Ok(id) = wm.active_window_id() else {
            return false;
        };
        let Ok(info) = wm.get_window_info(id) else {
            return false;
        };
        if is_process_excluded(&info.process_name, &excluded)
            || matches!(
                info.class_name.as_str(),
                "Progman" | "WorkerW" | "Shell_TrayWnd" | "DV2ControlHost"
            )
        {
            return false;
        }
        let rect = Rect {
            x: info.rect.x,
            y: info.rect.y,
            width: info.rect.width,
            height: info.rect.height,
        };
        if let Some(session) = MoveResizeSession::begin(
            id,
            rect,
            (x, y),
            is_move,
            game_mode,
            info.is_fullscreen,
            now_ms,
        ) {
            if let Ok(mut guard) = mr_session.lock() {
                *guard = Some(session);
            }
            return true;
        }
    }
    #[cfg(not(target_os = "windows"))]
    let _ = (mr_session, x, y, is_move, game_mode, excluded, now_ms);
    false
}

fn check_active_window(excluded: &[String]) -> (bool, bool) {
    #[cfg(target_os = "windows")]
    {
        let wm = gm_platform::windows::WinWindowManager;
        if let Ok(id) = wm.active_window_id() {
            if let Ok(info) = wm.get_window_info(id) {
                if matches!(
                    info.class_name.as_str(),
                    "Progman" | "WorkerW" | "Shell_TrayWnd" | "DV2ControlHost"
                ) || is_process_excluded(&info.process_name, excluded)
                {
                    return (true, false);
                }
                return (false, is_draw_gesture_supported_process(&info.process_name));
            }
        }
    }
    #[cfg(not(target_os = "windows"))]
    let _ = excluded;
    (false, true)
}

fn get_current_modifiers() -> Modifiers {
    #[cfg(target_os = "windows")]
    {
        gm_platform::windows::current_modifiers()
    }
    #[cfg(not(target_os = "windows"))]
    {
        Modifiers::default()
    }
}

#[cfg(target_os = "windows")]
fn create_platform_hook(cb: HookCallback) -> Box<dyn InputHook> {
    Box::new(gm_platform::windows::WinInputHook::new(cb))
}

#[cfg(target_os = "macos")]
fn create_platform_hook(cb: HookCallback) -> Box<dyn InputHook> {
    Box::new(gm_platform::macos::MacInputHook::new(cb))
}

#[cfg(not(any(target_os = "windows", target_os = "macos")))]
fn create_platform_hook(_cb: HookCallback) -> Box<dyn InputHook> {
    struct NoopHook;
    impl InputHook for NoopHook {
        fn start(&mut self) -> gm_platform::PlatformResult<()> {
            Ok(())
        }
        fn stop(&mut self) -> gm_platform::PlatformResult<()> {
            Ok(())
        }
    }
    Box::new(NoopHook)
}
