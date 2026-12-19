use std::sync::{
    atomic::{AtomicBool, Ordering},
    Arc, Mutex,
};
use std::time::{SystemTime, UNIX_EPOCH};

use gm_core::{
    action_to_key_combo, ui_strings, GestureOutcome, GestureTracker, Language, MoveUpdate,
    ScrollStyle,
};
use gm_overlay::{OverlayKind, OverlayPayload};
use gm_platform::{
    current_os, HookCallback, HookDecision, InputEvent, InputHook, InputInjector, MouseButtonKind,
};
use tauri::AppHandle;

use crate::overlay;

pub struct InputEngine {
    hook: Mutex<Box<dyn InputHook>>,
}

impl InputEngine {
    pub fn start(
        app: AppHandle,
        language: Arc<Mutex<Language>>,
        gesture_enabled: Arc<AtomicBool>,
        scroll_style: ScrollStyle,
    ) -> Self {
        let tracker = Arc::new(Mutex::new(GestureTracker::new(scroll_style)));

        let cb: HookCallback = Arc::new(move |event| {
            if !gesture_enabled.load(Ordering::Relaxed) {
                return HookDecision::Pass;
            }
            let now_ms = SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .map(|d| d.as_millis() as u64)
                .unwrap_or(0);

            match event {
                InputEvent::MouseButton {
                    button: MouseButtonKind::Right,
                    down: true,
                    x,
                    y,
                } => {
                    if let Ok(mut guard) = tracker.lock() {
                        guard.on_right_down(x, y, true, false);
                    }
                    HookDecision::Pass
                }
                InputEvent::MouseMove { x, y } => {
                    let update = tracker
                        .lock()
                        .ok()
                        .map(|mut guard| guard.on_move(x, y, now_ms))
                        .unwrap_or(MoveUpdate::None);
                    match update {
                        MoveUpdate::ScrollSteps(steps) => send_scroll(steps * 120),
                        MoveUpdate::HintChanged { path, action } => {
                            let lang = *language.lock().unwrap_or_else(|e| e.into_inner());
                            let label = action
                                .and_then(|act| ui_strings(lang).get(act.hint_key()).cloned())
                                .unwrap_or_default();
                            overlay::emit_overlay(
                                &app,
                                &OverlayPayload::GestureHint { code: path, label },
                            );
                        }
                        MoveUpdate::None => {}
                    }
                    HookDecision::Pass
                }
                InputEvent::MouseButton {
                    button: MouseButtonKind::Right,
                    down: false,
                    x,
                    y,
                } => {
                    let outcome = tracker
                        .lock()
                        .ok()
                        .map(|mut guard| guard.on_right_up(x, y, now_ms))
                        .unwrap_or(GestureOutcome::None);
                    overlay::hide_overlay(&app, OverlayKind::GestureHint);
                    if let GestureOutcome::Execute(action) = outcome {
                        let combo = action_to_key_combo(action, current_os());
                        send_combo(combo);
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
        }
    }

    pub fn stop(&self) {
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

fn send_scroll(delta: i32) {
    #[cfg(target_os = "windows")]
    {
        let _ = gm_platform::windows::WinInputInjector.scroll_vertical(delta);
    }
    #[cfg(target_os = "macos")]
    {
        let _ = gm_platform::macos::MacInputInjector.scroll_vertical(delta);
    }
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    {
        let _ = delta;
    }
}

fn send_combo(combo: &str) {
    #[cfg(target_os = "windows")]
    {
        let _ = gm_platform::windows::WinInputInjector.send_key_combo(combo);
    }
    #[cfg(target_os = "macos")]
    {
        let _ = gm_platform::macos::MacInputInjector.send_key_combo(combo);
    }
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    {
        let _ = combo;
    }
}
