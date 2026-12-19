use std::sync::atomic::Ordering;

use gm_core::{hash_unlock_keyword, Language, PopupAction, PopupRule};
use gm_overlay::OverlayPayload;
use gm_platform::Autostart;
use serde_json::{json, Value};
use tauri::{AppHandle, Manager};

use crate::ipc::{
    build_init_payload, list_mic_devices_json, list_playback_devices_json, save_config,
    send_to_webview, set_app_language,
};
use crate::{overlay, AppState};

pub fn dispatch_action(app: &AppHandle, state: &AppState, window_label: &str, payload: &Value) {
    let Some(action) = payload.get("action").and_then(Value::as_str) else {
        return;
    };
    let val = payload.get("value");

    match action {
        "ready" => {
            send_to_webview(app, window_label, build_init_payload(state));
        }
        "Close" | "closeSettings" => {
            if let Some(win) = app.get_webview_window(window_label) {
                let _ = win.hide();
            }
        }
        "setLanguage" => {
            if let Some(code) = val.and_then(Value::as_str) {
                let lang = if code.eq_ignore_ascii_case("en") {
                    Language::En
                } else {
                    Language::Vi
                };
                set_app_language(app, state, lang);
                send_to_webview(app, window_label, build_init_payload(state));
            }
        }
        "setAutoStart" => {
            let enabled = val_bool(val, false);
            apply_autostart(enabled);
            update_cfg(app, state, |c| c.auto_start = enabled);
        }
        "setGestureEnabled" => {
            let enabled = val_bool(val, true);
            state.gesture_enabled.store(enabled, Ordering::Relaxed);
            update_cfg(app, state, |c| c.gesture_enabled = enabled);
            let lang = *state.language.lock().unwrap_or_else(|e| e.into_inner());
            let _ = crate::tray::refresh_tray(app, lang, enabled);
        }
        "setTheme" => {
            if let Some(s) = val.and_then(Value::as_str) {
                update_cfg(app, state, |c| c.theme = s.to_string());
            }
        }
        "setScrollStyle" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| c.scroll_style = if n == 2 { 2 } else { 1 });
            }
        }
        "setMoveResizeEnabled" => update_cfg(app, state, |c| c.mr_enabled = val_bool(val, true)),
        "setMoveResizeModifier" => {
            if let Some(s) = val.and_then(Value::as_str) {
                update_cfg(app, state, |c| c.mr_modifier = s.to_string());
            }
        }
        "setMoveResizeGameMode" => update_cfg(app, state, |c| c.mr_game_mode = val_bool(val, true)),
        "setMoveResizeOsd" => update_cfg(app, state, |c| c.mr_osd = val_bool(val, true)),
        "setAotEnabled" => update_cfg(app, state, |c| c.aot_enabled = val_bool(val, true)),
        "setAotBorder" => update_cfg(app, state, |c| c.aot_border = val_bool(val, true)),
        "setAotOpacity" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| c.aot_opacity = (n as u8).clamp(20, 100));
            }
        }
        "setAotAutoClickThrough" => {
            update_cfg(app, state, |c| c.aot_auto_click_through = val_bool(val, false));
        }
        "unpinAllAot" => {
            state.aot.lock().unwrap_or_else(|e| e.into_inner()).unpin_all();
            send_to_webview(app, window_label, build_init_payload(state));
        }
        "setWinMinRestoreEnabled" => {
            update_cfg(app, state, |c| c.win_min_enabled = val_bool(val, true));
        }
        "setWinMinRestoreTrackManual" => {
            update_cfg(app, state, |c| c.win_min_track_manual = val_bool(val, true));
        }
        "setAwsEnabled" => update_cfg(app, state, |c| c.aws_enabled = val_bool(val, true)),
        "setAwsPreview" => update_cfg(app, state, |c| c.aws_preview = val_bool(val, true)),
        "setMicEnabled" => update_cfg(app, state, |c| c.mic_enabled = val_bool(val, true)),
        "setMicDevice" => {
            if let Some(s) = val.and_then(Value::as_str) {
                update_cfg(app, state, |c| c.mic_device_val = s.to_string());
            }
        }
        "setMicPttInvert" => update_cfg(app, state, |c| c.mic_ptt_invert = val_bool(val, false)),
        "setMicReleaseDelay" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| c.mic_release_delay = n as u32);
            }
        }
        "setMicOsdEnabled" => update_cfg(app, state, |c| c.mic_osd_enabled = val_bool(val, true)),
        "setMicOsdDuration" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| c.mic_osd_duration = n as u32);
            }
        }
        "setMicBadgeEnabled" => {
            update_cfg(app, state, |c| c.mic_badge_enabled = val_bool(val, false));
        }
        "setMicBeepEnabled" => update_cfg(app, state, |c| c.mic_beep_enabled = val_bool(val, true)),
        "setAudioSwitchEnabled" => {
            update_cfg(app, state, |c| c.audio_switch_enabled = val_bool(val, true));
        }
        "setAudioSwitchDevices" => {
            if let Some(s) = val.and_then(Value::as_str) {
                update_cfg(app, state, |c| c.audio_switch_selected_ids = s.to_string());
            }
        }
        "setScreenOffEnabled" => {
            update_cfg(app, state, |c| c.screen_off_enabled = val_bool(val, true));
        }
        "triggerScreenOff" => {
            #[cfg(target_os = "windows")]
            {
                use gm_platform::DisplayController;
                let _ = gm_platform::windows::WinDisplayController.turn_screen_off();
            }
            #[cfg(target_os = "macos")]
            {
                use gm_platform::DisplayController;
                let _ = gm_platform::macos::MacDisplayController.turn_screen_off();
            }
        }
        "setPopupEnabled" => update_cfg(app, state, |c| c.popup_enabled = val_bool(val, true)),
        "setQuickTextEnabled" => {
            update_cfg(app, state, |c| c.quick_text_enabled = val_bool(val, true));
        }
        "setQuickTextButtons" => {
            if let Some(s) = val.and_then(Value::as_str) {
                update_cfg(app, state, |c| c.quick_text_buttons = s.to_string());
            }
        }
        "setEyeCareEnabled" => {
            let enabled = val_bool(val, false);
            update_cfg(app, state, |c| c.eye_care_enabled = enabled);
            if !enabled {
                overlay::hide_overlay(app, gm_overlay::OverlayKind::EyeCareTint);
            }
        }
        "setEyeCareWorkMinutes" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| c.eye_care_work_minutes = (n as u32).max(1));
            }
        }
        "setEyeCareBreakSeconds" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| c.eye_care_break_seconds = (n as u32).max(5));
            }
        }
        "setEyeCareDimScreen" => {
            update_cfg(app, state, |c| c.eye_care_dim_screen = val_bool(val, true));
        }
        "setAllHotkeysEnabled" => {
            update_cfg(app, state, |c| c.all_hotkeys_enabled = val_bool(val, true));
        }
        "setPastePlainEnabled" => {
            update_cfg(app, state, |c| c.paste_plain_enabled = val_bool(val, true));
        }
        "setSysMuteEnabled" => update_cfg(app, state, |c| c.sys_mute_enabled = val_bool(val, true)),
        "setBrightnessHotkeyEnabled" => {
            update_cfg(app, state, |c| c.brightness_hotkey_enabled = val_bool(val, true));
        }
        "setVolumeControlEnabled" => {
            update_cfg(app, state, |c| c.volume_control_enabled = val_bool(val, true));
        }
        "setLockKeyboard" => {
            let on = val_bool(val, true);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).lock_keyboard = on;
            update_cfg(app, state, |c| c.lock_keyboard = on);
        }
        "setLockMouse" => {
            let on = val_bool(val, true);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).lock_mouse = on;
            update_cfg(app, state, |c| c.lock_mouse = on);
        }
        "setAlwaysShowLockToast" => {
            update_cfg(app, state, |c| c.always_show_lock_toast = val_bool(val, true));
        }
        "setIdleLockEnabled" => {
            let on = val_bool(val, false);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).idle_lock_enabled = on;
            update_cfg(app, state, |c| c.idle_lock_enabled = on);
        }
        "setIdleLockMinutes" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                let mins = (n as u32).max(1);
                state.lock.lock().unwrap_or_else(|e| e.into_inner()).idle_lock_minutes = mins;
                update_cfg(app, state, |c| c.idle_lock_minutes = mins);
            }
        }
        "setShowDesktopOnIdleLock" => {
            update_cfg(app, state, |c| c.show_desktop_on_idle_lock = val_bool(val, false));
        }
        "setPreventSleep" => {
            let on = val_bool(val, false);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).prevent_sleep = on;
            update_cfg(app, state, |c| c.prevent_sleep = on);
        }
        "setPreventScreenOff" => {
            let on = val_bool(val, false);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).prevent_screen_off = on;
            update_cfg(app, state, |c| c.prevent_screen_off = on);
        }
        "setWindowsLogonOnly" => {
            update_cfg(app, state, |c| c.windows_logon_only = val_bool(val, false));
        }
        "setAllowSpace" => update_cfg(app, state, |c| c.allow_space = val_bool(val, false)),
        "setAllowMedia" => update_cfg(app, state, |c| c.allow_media = val_bool(val, true)),
        "setAllowNav" => update_cfg(app, state, |c| c.allow_nav = val_bool(val, false)),
        "setAllowMouseMove" => {
            update_cfg(app, state, |c| c.allow_mouse_move = val_bool(val, true));
        }
        "setAllowMouseWheel" => {
            update_cfg(app, state, |c| c.allow_mouse_wheel = val_bool(val, false));
        }
        "saveUnlockCode" => {
            if let Some(code) = val.and_then(Value::as_str) {
                if state
                    .lock
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .set_keyword(code)
                {
                    let hash = hash_unlock_keyword(code);
                    update_cfg(app, state, |c| c.unlock_keyword_hash = hash);
                }
            }
        }
        "getExcludedAppsData" => send_excluded_apps(app, state, window_label),
        "addExcludedApp" => {
            if let Some(name) = payload
                .get("app")
                .or(val)
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|s| !s.is_empty())
            {
                let target = payload
                    .get("target")
                    .and_then(Value::as_str)
                    .unwrap_or("gesture");
                update_cfg(app, state, |c| {
                    let list = if target == "moveResize" {
                        &mut c.mr_excluded_apps
                    } else {
                        &mut c.excluded_apps
                    };
                    if !list.iter().any(|x| x.eq_ignore_ascii_case(name)) {
                        list.push(name.to_string());
                    }
                });
                send_excluded_apps(app, state, window_label);
            }
        }
        "removeExcludedApp" => {
            if let Some(name) = payload.get("app").or(val).and_then(Value::as_str) {
                let target = payload
                    .get("target")
                    .and_then(Value::as_str)
                    .unwrap_or("gesture");
                update_cfg(app, state, |c| {
                    let list = if target == "moveResize" {
                        &mut c.mr_excluded_apps
                    } else {
                        &mut c.excluded_apps
                    };
                    list.retain(|x| !x.eq_ignore_ascii_case(name));
                });
                send_excluded_apps(app, state, window_label);
            }
        }
        "getPopupBlockerData" => send_popup_data(app, state, window_label),
        "savePopupRule" => {
            if let Some(rule_val) = payload.get("rule") {
                if let Ok(rule) = serde_json::from_value::<PopupRule>(rule_val.clone()) {
                    let mut guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
                    if let Some(existing) = guard.rules.iter_mut().find(|r| r.id == rule.id) {
                        *existing = rule;
                    } else {
                        guard.rules.push(rule);
                    }
                }
            }
            send_popup_data(app, state, window_label);
        }
        "deletePopupRule" => {
            if let Some(id) = payload.get("id").or(val).and_then(Value::as_str) {
                state
                    .popup
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .rules
                    .retain(|r| r.id != id);
            }
            send_popup_data(app, state, window_label);
        }
        "togglePopupRule" => {
            if let Some(id) = payload.get("id").or(val).and_then(Value::as_str) {
                let mut guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
                if let Some(rule) = guard.rules.iter_mut().find(|r| r.id == id) {
                    rule.enabled = !rule.enabled;
                }
            }
            send_popup_data(app, state, window_label);
        }
        "clearPopupLogs" => {
            state
                .popup
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .clear_logs();
            send_popup_data(app, state, window_label);
        }
        "resetPopupDefaults" => {
            let mut guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
            guard.rules = vec![PopupRule {
                id: "default-demo".to_string(),
                enabled: false,
                name: "Sample Updater Popup".to_string(),
                process: "updater.exe".to_string(),
                class_name: "#32770".to_string(),
                action: PopupAction::Close,
                ..Default::default()
            }];
            drop(guard);
            send_popup_data(app, state, window_label);
        }
        "refreshMicDevices" => {
            send_to_webview(
                app,
                window_label,
                json!({ "type": "init", "micDevices": list_mic_devices_json() }),
            );
        }
        "refreshAudioDevices" => {
            send_to_webview(
                app,
                window_label,
                json!({ "type": "init", "playbackDevices": list_playback_devices_json() }),
            );
        }
        "testMicOsd" => {
            overlay::emit_overlay(
                app,
                &OverlayPayload::Osd {
                    icon: "mic".to_string(),
                    title: "Mic".to_string(),
                    value: "Muted".to_string(),
                    percent: Some(0),
                    duration_ms: 1500,
                },
            );
        }
        "testAudioOsd" => {
            overlay::emit_overlay(
                app,
                &OverlayPayload::Osd {
                    icon: "vol".to_string(),
                    title: "Audio".to_string(),
                    value: "80%".to_string(),
                    percent: Some(80),
                    duration_ms: 1500,
                },
            );
        }
        "previewEyeCareOsd" => {
            overlay::emit_overlay(app, &OverlayPayload::EyeCareTint { opacity: 0.3 });
        }
        "openLockCenter" => {
            overlay::emit_overlay(
                app,
                &OverlayPayload::LockBanner {
                    title: "Lock Center".to_string(),
                    message: "Ctrl+Alt+L".to_string(),
                    remaining_secs: None,
                },
            );
        }
        _ => {
            let _ = crate::ipc::miniapp_actions::handle_miniapp_action(
                app,
                state,
                window_label,
                payload,
            );
        }
    }
}

fn val_bool(val: Option<&Value>, default: bool) -> bool {
    match val {
        Some(Value::Bool(b)) => *b,
        Some(Value::Number(n)) => n.as_u64().unwrap_or(0) != 0,
        _ => default,
    }
}

fn update_cfg<F: FnOnce(&mut gm_core::AppConfig)>(app: &AppHandle, state: &AppState, f: F) {
    let snapshot = {
        let mut cfg = state.config.lock().unwrap_or_else(|e| e.into_inner());
        f(&mut cfg);
        cfg.clone()
    };
    save_config(app, &snapshot);
}

fn apply_autostart(enabled: bool) {
    #[cfg(target_os = "windows")]
    {
        let _ = gm_platform::windows::WinAutostart::for_current_exe().set_enabled(enabled);
    }
    #[cfg(target_os = "macos")]
    {
        let _ = gm_platform::macos::MacAutostart.set_enabled(enabled);
    }
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    {
        let _ = enabled;
    }
}

fn send_excluded_apps(app: &AppHandle, state: &AppState, window_label: &str) {
    let cfg = state.config.lock().unwrap_or_else(|e| e.into_inner()).clone();
    send_to_webview(
        app,
        window_label,
        json!({
            "type": "excludedAppsData",
            "gestureApps": cfg.excluded_apps,
            "moveResizeApps": cfg.mr_excluded_apps,
            "runningApps": Vec::<String>::new(),
        }),
    );
}

fn send_popup_data(app: &AppHandle, state: &AppState, window_label: &str) {
    let guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
    send_to_webview(
        app,
        window_label,
        json!({
            "type": "popupBlockerData",
            "rules": guard.rules,
            "logs": guard.logs(),
        }),
    );
}
