pub mod miniapp_actions;
pub mod settings_actions;

use std::path::PathBuf;
use std::sync::atomic::Ordering;

use gm_core::{ui_strings, AppConfig, ConfigStore, Language, APP_VERSION};
use gm_platform::{current_os, AudioController};
use serde::Serialize;
use serde_json::{json, Value};
use tauri::{AppHandle, Emitter, Manager, State};

use crate::AppState;

const APP_RELEASE_DATE: &str = "20/12/2026";

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PermissionStatus {
    pub os: &'static str,
    pub privilege: &'static str,
    pub mac_accessibility_trusted: bool,
}

pub fn config_path(app: &AppHandle) -> PathBuf {
    app.path()
        .app_config_dir()
        .unwrap_or_else(|_| PathBuf::from("."))
        .join("config.json")
}

pub fn legacy_ini_path(app: &AppHandle) -> PathBuf {
    app.path()
        .app_config_dir()
        .unwrap_or_else(|_| PathBuf::from("."))
        .join("GestureMouse.ini")
}

pub fn load_config_with_migration(app: &AppHandle) -> AppConfig {
    let cfg_path = config_path(app);
    let ini_path = legacy_ini_path(app);
    if !cfg_path.exists() && ini_path.exists() {
        if let Ok(Some(migrated)) = ConfigStore::migrate_ini_file_with_backup(&ini_path, &cfg_path)
        {
            return migrated;
        }
    }
    ConfigStore::load_or_default(&cfg_path).unwrap_or_default()
}

pub fn save_config(app: &AppHandle, config: &AppConfig) {
    let path = config_path(app);
    let _ = ConfigStore::save_atomic(&path, config);
}

pub fn current_permissions() -> PermissionStatus {
    #[cfg(target_os = "windows")]
    {
        PermissionStatus {
            os: current_os(),
            privilege: gm_platform::windows::privilege_level(),
            mac_accessibility_trusted: true,
        }
    }
    #[cfg(target_os = "macos")]
    {
        let trusted = gm_platform::macos::is_accessibility_trusted();
        PermissionStatus {
            os: current_os(),
            privilege: if trusted { "trusted" } else { "restricted" },
            mac_accessibility_trusted: trusted,
        }
    }
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    {
        PermissionStatus {
            os: current_os(),
            privilege: "standard",
            mac_accessibility_trusted: true,
        }
    }
}

pub fn list_mic_devices_json() -> Value {
    #[cfg(target_os = "windows")]
    let list = gm_platform::windows::WinAudioController
        .list_input_devices()
        .unwrap_or_default();
    #[cfg(target_os = "macos")]
    let list = gm_platform::macos::MacAudioController
        .list_input_devices()
        .unwrap_or_default();
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    let list: Vec<gm_platform::AudioDeviceInfo> = Vec::new();

    json!(list
        .into_iter()
        .map(|d| json!({ "id": d.id, "name": d.name, "isDefault": d.is_default }))
        .collect::<Vec<_>>())
}

pub fn list_playback_devices_json() -> Value {
    #[cfg(target_os = "windows")]
    let list = gm_platform::windows::WinAudioController
        .list_output_devices()
        .unwrap_or_default();
    #[cfg(target_os = "macos")]
    let list = gm_platform::macos::MacAudioController
        .list_output_devices()
        .unwrap_or_default();
    #[cfg(not(any(target_os = "windows", target_os = "macos")))]
    let list: Vec<gm_platform::AudioDeviceInfo> = Vec::new();

    json!(list
        .into_iter()
        .map(|d| json!({ "id": d.id, "name": d.name, "isDefault": d.is_default }))
        .collect::<Vec<_>>())
}

fn normalize_mr_modifier(raw: &str) -> &'static str {
    if raw.eq_ignore_ascii_case("win") || raw.eq_ignore_ascii_case("meta") {
        "Win"
    } else {
        "Alt"
    }
}

/// Dựng payload `init` đúng cấu trúc `{ type: "init", lang, theme, strings, state }` mà `settings.js::applyState` yêu cầu.
pub fn format_init_payload(
    cfg: &AppConfig,
    lang: Language,
    gesture_enabled: bool,
    aot_pinned_count: usize,
    perm: &PermissionStatus,
    mic_devices: Value,
    playback_devices: Value,
) -> Value {
    let mut state_val = serde_json::to_value(cfg).unwrap_or_else(|_| json!({}));
    if let Value::Object(ref mut map) = state_val {
        map.insert("gestureEnabled".to_string(), json!(gesture_enabled));
        map.insert(
            "mrModifier".to_string(),
            json!(normalize_mr_modifier(&cfg.mr_modifier)),
        );
        map.insert("appVersion".to_string(), json!(APP_VERSION));
        map.insert("appReleaseDate".to_string(), json!(APP_RELEASE_DATE));
        map.insert("os".to_string(), json!(perm.os));
        map.insert("privilege".to_string(), json!(perm.privilege));
        map.insert(
            "macAccessibilityTrusted".to_string(),
            json!(perm.mac_accessibility_trusted),
        );
        map.insert("aotPinnedCount".to_string(), json!(aot_pinned_count));
        map.insert("micDevices".to_string(), mic_devices);
        map.insert("playbackDevices".to_string(), playback_devices);
    }

    json!({
        "type": "init",
        "lang": lang,
        "theme": cfg.theme,
        "strings": ui_strings(lang),
        "state": state_val,
    })
}

pub fn build_init_payload(state: &AppState) -> Value {
    let cfg = state.config.lock().unwrap_or_else(|e| e.into_inner()).clone();
    let lang = *state.language.lock().unwrap_or_else(|e| e.into_inner());
    let gesture_enabled = state.gesture_enabled.load(Ordering::Relaxed);
    let aot_pinned_count = state
        .aot
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .pinned_count();
    let perm = current_permissions();
    format_init_payload(
        &cfg,
        lang,
        gesture_enabled,
        aot_pinned_count,
        &perm,
        list_mic_devices_json(),
        list_playback_devices_json(),
    )
}

pub fn send_to_webview(app: &AppHandle, window_label: &str, payload: Value) {
    let _ = app.emit_to(window_label, "host-message", payload);
}

#[tauri::command]
pub fn get_initial_state(state: State<'_, AppState>) -> Value {
    build_init_payload(&state)
}

#[tauri::command]
pub fn check_permissions() -> PermissionStatus {
    current_permissions()
}

#[tauri::command]
pub fn handle_webview_message(
    app: AppHandle,
    state: State<'_, AppState>,
    window_label: String,
    payload: Value,
) -> Result<(), String> {
    settings_actions::dispatch_action(&app, &state, &window_label, &payload);
    Ok(())
}

pub fn set_app_language(app: &AppHandle, state: &AppState, lang: Language) {
    {
        let mut lang_guard = state.language.lock().unwrap_or_else(|e| e.into_inner());
        *lang_guard = lang;
    }
    let cfg_snapshot = {
        let mut cfg = state.config.lock().unwrap_or_else(|e| e.into_inner());
        cfg.language = lang;
        cfg.clone()
    };
    save_config(app, &cfg_snapshot);
    let gesture_enabled = state.gesture_enabled.load(Ordering::Relaxed);
    let _ = crate::tray::refresh_tray(app, lang, gesture_enabled);
    let _ = app.emit("language-changed", lang);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn init_payload_nests_config_under_state_key() {
        let cfg = AppConfig::default();
        let perm = PermissionStatus {
            os: "windows",
            privilege: "standard",
            mac_accessibility_trusted: true,
        };
        let payload = format_init_payload(&cfg, Language::Vi, true, 2, &perm, json!([]), json!([]));
        assert_eq!(payload["type"], "init");
        assert_eq!(payload["lang"], "vi");
        assert_eq!(payload["state"]["gestureEnabled"], true);
        assert_eq!(payload["state"]["mrEnabled"], true);
        assert_eq!(payload["state"]["mrModifier"], "Alt");
        assert_eq!(payload["state"]["aotPinnedCount"], 2);
        assert!(payload["strings"].is_object());
    }
}
