use gm_core::{
    action_to_key_combo, cycle_app_windows, parse_hotkey, CandidateWindow, GestureAction,
    PopupAction, Rect, WindowSummary,
};
use gm_overlay::{OverlayKind, OverlayPayload};
use gm_platform::{
    current_os, AudioController, DisplayController, InputInjector, Modifiers, SystemPower,
    WindowManager, WindowRect,
};
use tauri::{AppHandle, Manager};

use crate::{ipc, overlay, AppState};

#[derive(Debug, Clone)]
pub enum EngineTask {
    Scroll(i32),
    KeyCombo(&'static str),
    GestureAction(GestureAction),
    RightClick,
    StepVolume(i8),
    MoveResizeRect { id: u64, rect: Rect, show_osd: bool },
    HideOsd,
    ToggleAot,
    MinimizeActive,
    RestoreLast,
    CycleAppWindow(bool),
    ToggleMic,
    ScreenOff,
    LockFull,
    LockUnlocked,
    OpenQuickNote,
    OpenDashboard,
    PeriodicTick,
}

/// Kiểm tra mã phím ảo Windows `vk` + `modifiers` có khớp chuỗi phím tắt cấu hình hay không.
pub fn vk_matches_hotkey(vk: u32, mods: Modifiers, raw_hotkey: &str) -> bool {
    let Some(hk) = parse_hotkey(raw_hotkey) else {
        return false;
    };
    if hk.ctrl != mods.ctrl || hk.alt != mods.alt || hk.shift != mods.shift || hk.meta != mods.meta
    {
        return false;
    }
    let expected = match hk.key.to_ascii_lowercase().as_str() {
        "space" => Some(0x20),
        "enter" | "return" => Some(0x0D),
        "tab" => Some(0x09),
        "escape" | "esc" => Some(0x1B),
        "delete" | "del" => Some(0x2E),
        "left" => Some(0x25),
        "up" => Some(0x26),
        "right" => Some(0x27),
        "down" => Some(0x28),
        "pageup" => Some(0x21),
        "pagedown" => Some(0x22),
        "`" => Some(0xC0),
        "[" => Some(0xDB),
        "]" => Some(0xDD),
        k if k.len() == 1 => {
            let b = k.as_bytes()[0].to_ascii_uppercase();
            if b.is_ascii_alphanumeric() {
                Some(b as u32)
            } else {
                None
            }
        }
        k if k.starts_with('f') && k.len() <= 3 => k[1..]
            .parse::<u32>()
            .ok()
            .filter(|n| (1..=12).contains(n))
            .map(|n| 0x6F + n),
        _ => None,
    };
    expected == Some(vk)
}

/// Chuyển đổi mã phím ảo Windows (`A-Z`, `0-9`, `Space`) thành ký tự ASCII phục vụ `LockManager`.
pub fn vk_to_ascii_char(vk: u32) -> Option<char> {
    match vk {
        0x30..=0x39 | 0x41..=0x5A => char::from_u32(vk).map(|c| c.to_ascii_lowercase()),
        0x20 => Some(' '),
        _ => None,
    }
}

pub fn execute_task(app: &AppHandle, task: EngineTask) {
    let state = app.state::<AppState>();
    match task {
        EngineTask::Scroll(delta) => send_scroll(delta),
        EngineTask::KeyCombo(combo) => send_combo(combo),
        EngineTask::GestureAction(act) => send_combo(action_to_key_combo(act, current_os())),
        EngineTask::RightClick => send_right_click(),
        EngineTask::StepVolume(delta) => {
            #[cfg(target_os = "windows")]
            if let Ok(vol) = gm_platform::windows::WinAudioController.step_volume(delta) {
                overlay::emit_overlay(
                    app,
                    &OverlayPayload::Osd {
                        icon: "vol".into(),
                        title: "Âm lượng".into(),
                        value: format!("{vol}%"),
                        percent: Some(vol),
                        duration_ms: 1200,
                    },
                );
            }
            #[cfg(not(target_os = "windows"))]
            let _ = delta;
        }
        EngineTask::MoveResizeRect { id, rect, show_osd } => {
            #[cfg(target_os = "windows")]
            let _ = gm_platform::windows::WinWindowManager.set_window_rect(
                id,
                WindowRect {
                    x: rect.x,
                    y: rect.y,
                    width: rect.width,
                    height: rect.height,
                },
            );
            #[cfg(not(target_os = "windows"))]
            let _ = (id, WindowRect { x: rect.x, y: rect.y, width: rect.width, height: rect.height });
            if show_osd {
                overlay::emit_overlay(
                    app,
                    &OverlayPayload::Osd {
                        icon: "win".into(),
                        title: "Cửa sổ".into(),
                        value: format!("{}×{} @ {},{}", rect.width, rect.height, rect.x, rect.y),
                        percent: None,
                        duration_ms: 800,
                    },
                );
            }
        }
        EngineTask::HideOsd => overlay::hide_overlay(app, OverlayKind::Osd),
        EngineTask::ToggleAot => {
            #[cfg(target_os = "windows")]
            if let Ok(id) = gm_platform::windows::WinWindowManager.active_window_id() {
                let (default_op, auto_ct) = {
                    let c = state.config.lock().unwrap_or_else(|e| e.into_inner());
                    (c.aot_opacity, c.aot_auto_click_through)
                };
                let pinned = state
                    .aot
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .toggle_pin(id, default_op, auto_ct);
                let enabled = pinned.is_some();
                let _ = gm_platform::windows::WinWindowManager.set_always_on_top(id, enabled);
                overlay::emit_overlay(
                    app,
                    &OverlayPayload::Osd {
                        icon: "pin".into(),
                        title: "Always On Top".into(),
                        value: if enabled { "ON".into() } else { "OFF".into() },
                        percent: None,
                        duration_ms: 1200,
                    },
                );
            }
        }
        EngineTask::MinimizeActive => {
            #[cfg(target_os = "windows")]
            if let Ok(id) = gm_platform::windows::WinWindowManager.active_window_id() {
                state
                    .minimize_stack
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .push(id);
                let _ = gm_platform::windows::WinWindowManager.minimize_window(id);
            }
        }
        EngineTask::RestoreLast => {
            #[cfg(target_os = "windows")]
            {
                let wm = gm_platform::windows::WinWindowManager;
                let popped = state
                    .minimize_stack
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .pop_alive(|id| wm.is_window_alive(id));
                if let Some(id) = popped {
                    let _ = wm.restore_window(id);
                }
            }
        }
        EngineTask::CycleAppWindow(forward) => {
            #[cfg(target_os = "windows")]
            {
                let wm = gm_platform::windows::WinWindowManager;
                if let (Ok(active_id), Ok(windows)) = (wm.active_window_id(), wm.list_windows()) {
                    let summaries: Vec<WindowSummary> = windows
                        .into_iter()
                        .map(|w| WindowSummary {
                            id: w.id,
                            process_name: w.process_name,
                            title: w.title,
                        })
                        .collect();
                    if let Some(target_id) = cycle_app_windows(&summaries, active_id, forward) {
                        let _ = wm.focus_window(target_id);
                    }
                }
            }
            #[cfg(not(target_os = "windows"))]
            let _ = forward;
        }
        EngineTask::ToggleMic => {
            #[cfg(target_os = "windows")]
            {
                let audio = gm_platform::windows::WinAudioController;
                let next = audio.is_mic_muted().map(|m| !m).unwrap_or(true);
                let _ = audio.set_mic_muted(next);
                let (osd_on, dur) = {
                    let c = state.config.lock().unwrap_or_else(|e| e.into_inner());
                    (c.mic_osd_enabled, c.mic_osd_duration as u64)
                };
                if osd_on {
                    overlay::emit_overlay(
                        app,
                        &OverlayPayload::Osd {
                            icon: "mic".into(),
                            title: "Mic".into(),
                            value: if next { "Muted".into() } else { "Active".into() },
                            percent: Some(if next { 0 } else { 100 }),
                            duration_ms: dur,
                        },
                    );
                }
            }
        }
        EngineTask::ScreenOff => {
            #[cfg(target_os = "windows")]
            let _ = gm_platform::windows::WinDisplayController.turn_screen_off();
            #[cfg(target_os = "macos")]
            let _ = gm_platform::macos::MacDisplayController.turn_screen_off();
        }
        EngineTask::LockFull => {
            let keep = {
                let mut lock = state.lock.lock().unwrap_or_else(|e| e.into_inner());
                lock.lock_full();
                lock.should_keep_awake()
            };
            apply_keep_awake(keep);
            overlay::emit_overlay(
                app,
                &OverlayPayload::LockBanner {
                    title: "Đã khóa bàn phím / chuột".into(),
                    message: "Gõ mã mở khóa (mặc định: unlock) để mở".into(),
                    remaining_secs: None,
                },
            );
        }
        EngineTask::LockUnlocked => {
            let keep = state
                .lock
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .should_keep_awake();
            apply_keep_awake(keep);
            overlay::hide_overlay(app, OverlayKind::LockBanner);
            overlay::emit_overlay(
                app,
                &OverlayPayload::Osd {
                    icon: "lock".into(),
                    title: "Lock".into(),
                    value: "Unlocked".into(),
                    percent: None,
                    duration_ms: 1200,
                },
            );
        }
        EngineTask::OpenQuickNote => {
            ipc::miniapp_actions::open_quicknote_window(app, &state, None);
        }
        EngineTask::OpenDashboard => {
            ipc::miniapp_actions::open_dashboard_window(app);
        }
        EngineTask::PeriodicTick => run_periodic_tasks(app, &state),
    }
}

fn run_periodic_tasks(app: &AppHandle, state: &AppState) {
    // 1. EyeCare tick
    let (phase_changed, opacity) = {
        let mut eye = state.eyecare.lock().unwrap_or_else(|e| e.into_inner());
        let changed = eye.tick(1);
        (changed, eye.tint_opacity())
    };
    if phase_changed.is_some() {
        if opacity > 0.0 {
            overlay::emit_overlay(app, &OverlayPayload::EyeCareTint { opacity });
        } else {
            overlay::hide_overlay(app, OverlayKind::EyeCareTint);
        }
    }

    // 2. Idle auto-lock & keep_awake sync
    #[cfg(target_os = "windows")]
    if let Ok(idle_secs) = gm_platform::windows::WinSystemPower.idle_seconds() {
        let (locked_now, keep) = {
            let mut lock = state.lock.lock().unwrap_or_else(|e| e.into_inner());
            let triggered = lock.check_idle(idle_secs);
            (triggered, lock.should_keep_awake())
        };
        if locked_now {
            apply_keep_awake(keep);
            overlay::emit_overlay(
                app,
                &OverlayPayload::LockBanner {
                    title: "Đã tự động khóa".into(),
                    message: "Gõ mã mở khóa để tiếp tục".into(),
                    remaining_secs: None,
                },
            );
        }
    }

    // 3. Popup Blocker evaluation
    let popup_enabled = state
        .config
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .popup_enabled;
    if popup_enabled {
        #[cfg(target_os = "windows")]
        {
            let has_rules = state
                .popup
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .rules
                .iter()
                .any(|r| r.enabled);
            if has_rules {
                let wm = gm_platform::windows::WinWindowManager;
                if let Ok(windows) = wm.list_windows() {
                    let now_ms = std::time::SystemTime::now()
                        .duration_since(std::time::UNIX_EPOCH)
                        .map(|d| d.as_millis() as u64)
                        .unwrap_or(0);
                    let mut engine = state.popup.lock().unwrap_or_else(|e| e.into_inner());
                    for w in windows {
                        let cand = CandidateWindow {
                            process: &w.process_name,
                            class_name: &w.class_name,
                            title: &w.title,
                            text: "",
                        };
                        if let Some(rule) = engine.evaluate(&cand, now_ms) {
                            match rule.action {
                                PopupAction::Close | PopupAction::ClickButton => {
                                    let _ = wm.close_window(w.id);
                                }
                                PopupAction::Minimize => {
                                    let _ = wm.minimize_window(w.id);
                                }
                                PopupAction::Hide => {
                                    let _ = wm.hide_window(w.id);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

fn apply_keep_awake(enabled: bool) {
    #[cfg(target_os = "windows")]
    let _ = gm_platform::windows::WinSystemPower.keep_awake(enabled);
    #[cfg(not(target_os = "windows"))]
    let _ = enabled;
}

fn send_scroll(delta: i32) {
    #[cfg(target_os = "windows")]
    let _ = gm_platform::windows::WinInputInjector.scroll_vertical(delta);
    #[cfg(target_os = "macos")]
    let _ = gm_platform::macos::MacInputInjector.scroll_vertical(delta);
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    let _ = delta;
}

fn send_combo(combo: &str) {
    #[cfg(target_os = "windows")]
    let _ = gm_platform::windows::WinInputInjector.send_key_combo(combo);
    #[cfg(target_os = "macos")]
    let _ = gm_platform::macos::MacInputInjector.send_key_combo(combo);
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    let _ = combo;
}

fn send_right_click() {
    #[cfg(target_os = "windows")]
    let _ = gm_platform::windows::WinInputInjector.click_right();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn matches_virtual_keys_to_configured_hotkeys() {
        let ctrl_alt = Modifiers { ctrl: true, alt: true, shift: false, meta: false };
        assert!(vk_matches_hotkey(0x4C, ctrl_alt, "Ctrl+Alt+L"));
        assert!(!vk_matches_hotkey(0x4D, ctrl_alt, "Ctrl+Alt+L"));

        let alt = Modifiers { ctrl: false, alt: true, shift: false, meta: false };
        assert!(vk_matches_hotkey(0x4D, alt, "Alt+M"));
        assert!(vk_matches_hotkey(0xC0, alt, "Alt+`"));

        let ctrl_shift = Modifiers { ctrl: true, alt: false, shift: true, meta: false };
        assert!(vk_matches_hotkey(0x20, ctrl_shift, "Ctrl+Shift+Space"));

        assert_eq!(vk_to_ascii_char(0x55), Some('u'));
        assert_eq!(vk_to_ascii_char(0x37), Some('7'));
    }
}
