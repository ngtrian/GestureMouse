use std::collections::BTreeSet;
use std::process::Command;
use std::sync::atomic::Ordering;
use std::time::{SystemTime, UNIX_EPOCH};

use gm_core::{hash_unlock_keyword, Language, PopupAction, PopupRule};
use gm_overlay::OverlayPayload;
use gm_platform::{Autostart, WindowManager};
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
        "ready" => send_to_webview(app, window_label, build_init_payload(state)),
        "Close" | "closeSettings" => {
            if let Some(win) = app.get_webview_window(window_label) {
                let _ = win.hide();
            }
        }
        "openExternal" => {
            if let Some(url) = payload.get("url").and_then(Value::as_str) {
                open_external_url(url);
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
                let style = if n == 2 { 2 } else { 1 };
                update_cfg(app, state, |c| c.scroll_style = style);
            }
        }
        "setMoveResizeEnabled" => update_cfg(app, state, |c| c.mr_enabled = val_bool(val, true)),
        "setMoveResizeModifier" => {
            if let Some(s) = val.and_then(Value::as_str) {
                let normalized = if s.eq_ignore_ascii_case("win") { "Win" } else { "Alt" };
                update_cfg(app, state, |c| c.mr_modifier = normalized.to_string());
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
            let ids = state.aot.lock().unwrap_or_else(|e| e.into_inner()).unpin_all();
            #[cfg(target_os = "windows")]
            for id in ids {
                let _ = gm_platform::windows::WinWindowManager.set_always_on_top(id, false);
            }
            #[cfg(not(target_os = "windows"))]
            let _ = ids;
            send_to_webview(app, window_label, build_init_payload(state));
        }
        "setWinMinRestoreEnabled" => update_cfg(app, state, |c| c.win_min_enabled = val_bool(val, true)),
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
        "setMicBadgeEnabled" => update_cfg(app, state, |c| c.mic_badge_enabled = val_bool(val, false)),
        "setMicBeepEnabled" => update_cfg(app, state, |c| c.mic_beep_enabled = val_bool(val, true)),
        "setAudioSwitchEnabled" => {
            update_cfg(app, state, |c| c.audio_switch_enabled = val_bool(val, true));
        }
        "setAudioSwitchDevices" => {
            if let Some(s) = val.and_then(Value::as_str) {
                update_cfg(app, state, |c| c.audio_switch_selected_ids = s.to_string());
            }
        }
        "setScreenOffEnabled" => update_cfg(app, state, |c| c.screen_off_enabled = val_bool(val, true)),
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
        "setQuickTextEnabled" => update_cfg(app, state, |c| c.quick_text_enabled = val_bool(val, true)),
        "setQuickTextButtons" => {
            if let Some(s) = val.and_then(Value::as_str) {
                update_cfg(app, state, |c| c.quick_text_buttons = s.to_string());
            }
        }
        "setEyeCareEnabled" => {
            let enabled = val_bool(val, false);
            update_cfg(app, state, |c| {
                c.eye_care_enabled = enabled;
                state.eyecare.lock().unwrap_or_else(|e| e.into_inner()).configure(
                    enabled,
                    c.eye_care_work_minutes,
                    c.eye_care_break_seconds,
                    c.eye_care_dim_screen,
                );
            });
            if !enabled {
                overlay::hide_overlay(app, gm_overlay::OverlayKind::EyeCareTint);
            }
        }
        "setEyeCareWorkMinutes" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| {
                    c.eye_care_work_minutes = (n as u32).max(1);
                    state.eyecare.lock().unwrap_or_else(|e| e.into_inner()).configure(
                        c.eye_care_enabled,
                        c.eye_care_work_minutes,
                        c.eye_care_break_seconds,
                        c.eye_care_dim_screen,
                    );
                });
            }
        }
        "setEyeCareBreakSeconds" => {
            if let Some(n) = val.and_then(Value::as_u64) {
                update_cfg(app, state, |c| {
                    c.eye_care_break_seconds = (n as u32).max(5);
                    state.eyecare.lock().unwrap_or_else(|e| e.into_inner()).configure(
                        c.eye_care_enabled,
                        c.eye_care_work_minutes,
                        c.eye_care_break_seconds,
                        c.eye_care_dim_screen,
                    );
                });
            }
        }
        "setEyeCareDimScreen" => {
            update_cfg(app, state, |c| {
                c.eye_care_dim_screen = val_bool(val, true);
                state.eyecare.lock().unwrap_or_else(|e| e.into_inner()).configure(
                    c.eye_care_enabled,
                    c.eye_care_work_minutes,
                    c.eye_care_break_seconds,
                    c.eye_care_dim_screen,
                );
            });
        }
        "setAllHotkeysEnabled" => update_cfg(app, state, |c| c.all_hotkeys_enabled = val_bool(val, true)),
        "setPastePlainEnabled" => update_cfg(app, state, |c| c.paste_plain_enabled = val_bool(val, true)),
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
        "setWindowsLogonOnly" => update_cfg(app, state, |c| c.windows_logon_only = val_bool(val, false)),
        "setAllowSpace" => {
            let on = val_bool(val, false);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).whitelist.allow_space = on;
            update_cfg(app, state, |c| c.allow_space = on);
        }
        "setAllowMedia" => {
            let on = val_bool(val, true);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).whitelist.allow_media = on;
            update_cfg(app, state, |c| c.allow_media = on);
        }
        "setAllowNav" => {
            let on = val_bool(val, false);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).whitelist.allow_nav = on;
            update_cfg(app, state, |c| c.allow_nav = on);
        }
        "setAllowMouseMove" => {
            let on = val_bool(val, true);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).whitelist.allow_mouse_move = on;
            update_cfg(app, state, |c| c.allow_mouse_move = on);
        }
        "setAllowMouseWheel" => {
            let on = val_bool(val, false);
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).whitelist.allow_mouse_wheel = on;
            update_cfg(app, state, |c| c.allow_mouse_wheel = on);
        }
        "saveUnlockCode" => {
            if let Some(code) = val.and_then(Value::as_str) {
                if state.lock.lock().unwrap_or_else(|e| e.into_inner()).set_keyword(code) {
                    let hash = hash_unlock_keyword(code);
                    update_cfg(app, state, |c| c.unlock_keyword_hash = hash);
                }
            }
        }
        "getExcludedAppsData" | "refreshRunningApps" => {
            send_excluded_apps(app, state, window_label, excluded_scope(payload));
        }
        "addExcludedApp" => {
            let scope = excluded_scope(payload);
            if let Some(name) = payload
                .get("app")
                .or_else(|| payload.get("proc"))
                .or(val)
                .and_then(Value::as_str)
                .map(str::trim)
                .filter(|s| !s.is_empty())
            {
                update_cfg(app, state, |c| {
                    let list = if scope == "moveResize" { &mut c.mr_excluded_apps } else { &mut c.excluded_apps };
                    if !list.iter().any(|x| x.eq_ignore_ascii_case(name)) {
                        list.push(name.to_string());
                    }
                });
                send_excluded_apps(app, state, window_label, scope);
            }
        }
        "removeExcludedApp" => {
            let scope = excluded_scope(payload);
            if let Some(name) = payload
                .get("app")
                .or_else(|| payload.get("proc"))
                .or(val)
                .and_then(Value::as_str)
            {
                update_cfg(app, state, |c| {
                    let list = if scope == "moveResize" { &mut c.mr_excluded_apps } else { &mut c.excluded_apps };
                    list.retain(|x| !x.eq_ignore_ascii_case(name));
                });
                send_excluded_apps(app, state, window_label, scope);
            }
        }
        "getPopupBlockerData" => send_popup_data(app, state, window_label),
        "savePopupRule" => {
            save_popup_rule(state, payload);
            send_popup_data(app, state, window_label);
        }
        "deletePopupRule" => {
            let mut guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
            if let Some(idx1) = payload.get("index").and_then(Value::as_u64) {
                let idx = idx1.saturating_sub(1) as usize;
                if idx < guard.rules.len() {
                    guard.rules.remove(idx);
                }
            } else if let Some(id) = payload.get("id").or(val).and_then(Value::as_str) {
                guard.rules.retain(|r| r.id != id);
            }
            drop(guard);
            send_popup_data(app, state, window_label);
        }
        "togglePopupRule" => {
            let mut guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
            if let Some(idx1) = payload.get("index").and_then(Value::as_u64) {
                let idx = idx1.saturating_sub(1) as usize;
                if let Some(rule) = guard.rules.get_mut(idx) {
                    rule.enabled = !rule.enabled;
                }
            } else if let Some(id) = payload.get("id").or(val).and_then(Value::as_str) {
                if let Some(rule) = guard.rules.iter_mut().find(|r| r.id == id) {
                    rule.enabled = !rule.enabled;
                }
            }
            drop(guard);
            send_popup_data(app, state, window_label);
        }
        "clearPopupLogs" => {
            state.popup.lock().unwrap_or_else(|e| e.into_inner()).clear_logs();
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
        "refreshMicDevices" => send_to_webview(app, window_label, json!({ "type": "init", "state": { "micDevices": list_mic_devices_json() } })),
        "refreshAudioDevices" => send_to_webview(app, window_label, json!({ "type": "init", "state": { "playbackDevices": list_playback_devices_json() } })),
        "testMicOsd" => overlay::emit_overlay(app, &OverlayPayload::Osd { icon: "mic".into(), title: "Mic".into(), value: "Muted".into(), percent: Some(0), duration_ms: 1500 }),
        "testAudioOsd" => overlay::emit_overlay(app, &OverlayPayload::Osd { icon: "vol".into(), title: "Audio".into(), value: "80%".into(), percent: Some(80), duration_ms: 1500 }),
        "previewEyeCareOsd" => overlay::emit_overlay(app, &OverlayPayload::EyeCareTint { opacity: 0.3 }),
        "openLockCenter" => {
            state.lock.lock().unwrap_or_else(|e| e.into_inner()).lock_full();
            overlay::emit_overlay(app, &OverlayPayload::LockBanner { title: "Đã khóa bàn phím / chuột".into(), message: "Gõ 'unlock' (hoặc mã của bạn) để mở khóa".into(), remaining_secs: None });
        }
        _ => {
            let _ = crate::ipc::miniapp_actions::handle_miniapp_action(app, state, window_label, payload);
        }
    }
}

fn excluded_scope(payload: &Value) -> &'static str {
    let raw = payload.get("scope").or_else(|| payload.get("target")).and_then(Value::as_str).unwrap_or("gesture");
    if raw.eq_ignore_ascii_case("moveResize") || raw.eq_ignore_ascii_case("mr") { "moveResize" } else { "gesture" }
}

fn save_popup_rule(state: &AppState, payload: &Value) {
    let rule = if let Some(rule_val) = payload.get("rule") {
        serde_json::from_value::<PopupRule>(rule_val.clone()).ok()
    } else if let Some(proc_name) = payload.get("process").and_then(Value::as_str).filter(|s| !s.trim().is_empty()) {
        let now_ms = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_millis() as u64).unwrap_or(0);
        let action = match payload.get("ruleAction").and_then(Value::as_str).map(|s| s.to_ascii_lowercase()).as_deref() {
            Some("minimize") => PopupAction::Minimize,
            Some("hide") => PopupAction::Hide,
            Some("clickbutton") | Some("click") => PopupAction::ClickButton,
            _ => PopupAction::Close,
        };
        Some(PopupRule {
            id: format!("rule-{now_ms}"),
            enabled: payload.get("enabled").and_then(Value::as_bool).unwrap_or(true),
            name: payload.get("name").and_then(Value::as_str).unwrap_or(proc_name).to_string(),
            process: proc_name.trim().to_string(),
            class_name: payload.get("class").and_then(Value::as_str).unwrap_or("").trim().to_string(),
            title: payload.get("title").and_then(Value::as_str).unwrap_or("").trim().to_string(),
            text: payload.get("text").and_then(Value::as_str).unwrap_or("").trim().to_string(),
            action,
            button: payload.get("button").and_then(Value::as_str).unwrap_or("").trim().to_string(),
        })
    } else {
        None
    };

    if let Some(mut new_rule) = rule {
        let mut guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(idx1) = payload.get("index").and_then(Value::as_u64).filter(|&i| i >= 1) {
            let idx = (idx1 - 1) as usize;
            if let Some(slot) = guard.rules.get_mut(idx) {
                new_rule.id = slot.id.clone();
                *slot = new_rule;
                return;
            }
        }
        guard.rules.push(new_rule);
    }
}

fn open_external_url(url: &str) {
    let trimmed = url.trim();
    if !(trimmed.starts_with("https://") || trimmed.starts_with("http://") || trimmed.starts_with("mailto:")) {
        return;
    }
    #[cfg(target_os = "windows")]
    let _ = Command::new("cmd").args(["/C", "start", "", trimmed]).spawn();
    #[cfg(target_os = "macos")]
    let _ = Command::new("open").arg(trimmed).spawn();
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
    let _ = gm_platform::windows::WinAutostart::for_current_exe().set_enabled(enabled);
    #[cfg(target_os = "macos")]
    let _ = gm_platform::macos::MacAutostart.set_enabled(enabled);
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    let _ = enabled;
}

fn send_excluded_apps(app: &AppHandle, state: &AppState, window_label: &str, scope: &str) {
    let excluded = {
        let cfg = state.config.lock().unwrap_or_else(|e| e.into_inner());
        if scope == "moveResize" { cfg.mr_excluded_apps.clone() } else { cfg.excluded_apps.clone() }
    };
    let mut seen = BTreeSet::new();
    let mut running = Vec::new();
    #[cfg(target_os = "windows")]
    if let Ok(windows) = gm_platform::windows::WinWindowManager.list_windows() {
        for w in windows {
            let proc_name = w.process_name.trim().to_string();
            if !proc_name.is_empty() && seen.insert(proc_name.to_ascii_lowercase()) {
                let display = if w.title.is_empty() { proc_name.clone() } else { format!("{proc_name} — {}", w.title) };
                running.push(json!({ "proc": proc_name, "display": display }));
            }
        }
    }
    let _ = (&mut seen, &mut running);
    send_to_webview(app, window_label, json!({ "type": "excludedAppsData", "excluded": excluded, "running": running }));
}

fn send_popup_data(app: &AppHandle, state: &AppState, window_label: &str) {
    let guard = state.popup.lock().unwrap_or_else(|e| e.into_inner());
    let active_rule_count = guard.rules.iter().filter(|r| r.enabled).count();
    let logs = guard.logs();
    let rules: Vec<Value> = guard.rules.iter().map(|r| {
        json!({
            "id": r.id, "enabled": r.enabled, "name": r.name, "process": r.process,
            "class": r.class_name, "title": r.title, "text": r.text, "action": r.action, "button": r.button,
        })
    }).collect();
    send_to_webview(app, window_label, json!({
        "type": "popupBlockerData",
        "activeRuleCount": active_rule_count,
        "blockedCount": logs.len(),
        "rules": rules,
        "logs": logs,
    }));
}
