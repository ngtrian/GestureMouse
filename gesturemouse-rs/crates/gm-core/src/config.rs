use std::{
    fs,
    io,
    path::{Path, PathBuf},
};

use serde::{Deserialize, Serialize};
use thiserror::Error;

use crate::hotkey::parse_hotkey;
use crate::i18n::Language;

#[derive(Debug, Error)]
pub enum ConfigError {
    #[error("lỗi đọc/ghi cấu hình: {0}")]
    Io(#[from] io::Error),
    #[error("lỗi JSON cấu hình: {0}")]
    Json(#[from] serde_json::Error),
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct AppConfig {
    // Chung
    pub language: Language,
    pub theme: String,
    pub auto_start: bool,

    // Cử chỉ & Cuộn
    pub gesture_enabled: bool,
    pub scroll_style: u8,
    pub excluded_apps: Vec<String>,

    // Move & Resize
    pub mr_enabled: bool,
    pub mr_modifier: String,
    pub mr_game_mode: bool,
    pub mr_osd: bool,
    pub mr_excluded_apps: Vec<String>,

    // Always On Top
    pub aot_enabled: bool,
    pub aot_border: bool,
    pub aot_hotkey: String,
    pub aot_opacity: u8,
    pub aot_auto_click_through: bool,
    pub aot_click_through_hotkey: String,
    pub aot_opacity_up_hotkey: String,
    pub aot_opacity_down_hotkey: String,

    // Minimize & Restore
    pub win_min_enabled: bool,
    pub win_min_track_manual: bool,
    pub win_min_hotkey: String,
    pub win_rest_hotkey: String,

    // App Window Switcher
    pub aws_enabled: bool,
    pub aws_preview: bool,
    pub aws_fwd_hotkey: String,
    pub aws_back_hotkey: String,

    // Mic Mute
    pub mic_enabled: bool,
    pub mic_device_val: String,
    pub mic_toggle_hotkey: String,
    pub mic_ptt_hotkey: String,
    pub mic_ptt_invert: bool,
    pub mic_release_delay: u32,
    pub mic_osd_enabled: bool,
    pub mic_osd_duration: u32,
    pub mic_badge_enabled: bool,
    pub mic_beep_enabled: bool,

    // Audio Switcher
    pub audio_switch_enabled: bool,
    pub audio_switch_hotkey: String,
    pub audio_switch_selected_ids: String,

    // Screen Off & Popup Blocker
    pub screen_off_enabled: bool,
    pub screen_off_hotkey: String,
    pub popup_enabled: bool,
    pub popup_pick_hotkey: String,

    // MiniApps
    pub quick_text_enabled: bool,
    pub quick_text_hotkey: String,
    pub quick_text_buttons: String,
    pub sticky_note_hotkey: String,
    pub quick_translate_hotkey: String,

    // EyeCare
    pub eye_care_enabled: bool,
    pub eye_care_work_minutes: u32,
    pub eye_care_break_seconds: u32,
    pub eye_care_dim_screen: bool,

    // Hotkeys chung
    pub all_hotkeys_enabled: bool,
    pub paste_plain_enabled: bool,
    pub sys_mute_enabled: bool,
    pub brightness_hotkey_enabled: bool,
    pub volume_control_enabled: bool,

    // Lock Manager (chỉ lưu hash SHA-256, không lưu mật khẩu chữ rõ)
    pub lock_center_hotkey: String,
    pub lock_keyboard: bool,
    pub lock_mouse: bool,
    pub unlock_keyword_hash: String,
    pub always_show_lock_toast: bool,
    pub idle_lock_enabled: bool,
    pub idle_lock_minutes: u32,
    pub show_desktop_on_idle_lock: bool,
    pub prevent_sleep: bool,
    pub prevent_screen_off: bool,
    pub windows_logon_only: bool,
    pub allow_space: bool,
    pub allow_media: bool,
    pub allow_nav: bool,
    pub allow_mouse_move: bool,
    pub allow_mouse_wheel: bool,
}

impl Default for AppConfig {
    fn default() -> Self {
        Self {
            language: Language::Vi,
            theme: "system".to_string(),
            auto_start: false,

            gesture_enabled: true,
            scroll_style: 1,
            excluded_apps: Vec::new(),

            mr_enabled: true,
            mr_modifier: "alt".to_string(),
            mr_game_mode: true,
            mr_osd: true,
            mr_excluded_apps: Vec::new(),

            aot_enabled: true,
            aot_border: true,
            aot_hotkey: "Ctrl+Shift+Space".to_string(),
            aot_opacity: 100,
            aot_auto_click_through: false,
            aot_click_through_hotkey: String::new(),
            aot_opacity_up_hotkey: String::new(),
            aot_opacity_down_hotkey: String::new(),

            win_min_enabled: true,
            win_min_track_manual: true,
            win_min_hotkey: "Alt+M".to_string(),
            win_rest_hotkey: "Alt+Shift+M".to_string(),

            aws_enabled: true,
            aws_preview: true,
            aws_fwd_hotkey: "Alt+`".to_string(),
            aws_back_hotkey: "Alt+Shift+`".to_string(),

            mic_enabled: true,
            mic_device_val: "__DEFAULT__".to_string(),
            mic_toggle_hotkey: "Ctrl+Shift+M".to_string(),
            mic_ptt_hotkey: String::new(),
            mic_ptt_invert: false,
            mic_release_delay: 200,
            mic_osd_enabled: true,
            mic_osd_duration: 1500,
            mic_badge_enabled: false,
            mic_beep_enabled: true,

            audio_switch_enabled: true,
            audio_switch_hotkey: "Ctrl+Alt+A".to_string(),
            audio_switch_selected_ids: String::new(),

            screen_off_enabled: true,
            screen_off_hotkey: "Ctrl+Alt+S".to_string(),
            popup_enabled: true,
            popup_pick_hotkey: "Ctrl+Alt+P".to_string(),

            quick_text_enabled: true,
            quick_text_hotkey: "Ctrl+Alt+T".to_string(),
            quick_text_buttons:
                "upper,lower,title,sentence,noaccent,clean,search,translate,note,context"
                    .to_string(),
            sticky_note_hotkey: "Ctrl+Alt+N".to_string(),
            quick_translate_hotkey: "Ctrl+Alt+D".to_string(),

            eye_care_enabled: false,
            eye_care_work_minutes: 20,
            eye_care_break_seconds: 20,
            eye_care_dim_screen: true,

            all_hotkeys_enabled: true,
            paste_plain_enabled: true,
            sys_mute_enabled: true,
            brightness_hotkey_enabled: true,
            volume_control_enabled: true,

            lock_center_hotkey: "Ctrl+Alt+L".to_string(),
            lock_keyboard: true,
            lock_mouse: true,
            unlock_keyword_hash: String::new(),
            always_show_lock_toast: true,
            idle_lock_enabled: false,
            idle_lock_minutes: 5,
            show_desktop_on_idle_lock: false,
            prevent_sleep: false,
            prevent_screen_off: false,
            windows_logon_only: false,
            allow_space: false,
            allow_media: true,
            allow_nav: false,
            allow_mouse_move: true,
            allow_mouse_wheel: false,
        }
    }
}

pub struct ConfigStore;

impl ConfigStore {
    pub fn load_or_default(path: &Path) -> Result<AppConfig, ConfigError> {
        if !path.exists() {
            return Ok(AppConfig::default());
        }
        let raw = fs::read_to_string(path)?;
        let stripped = raw.strip_prefix('\u{feff}').unwrap_or(&raw);
        let cfg: AppConfig = serde_json::from_str(stripped)?;
        Ok(cfg)
    }

    /// Ghi cấu hình nguyên tử qua file tạm `.tmp` rồi rename sang đích.
    pub fn save_atomic(path: &Path, config: &AppConfig) -> Result<(), ConfigError> {
        if let Some(parent) = path.parent() {
            if !parent.as_os_str().is_empty() {
                fs::create_dir_all(parent)?;
            }
        }
        let tmp_path = temp_path(path);
        let json = serde_json::to_string_pretty(config)?;
        fs::write(&tmp_path, json)?;
        if path.exists() {
            let _ = fs::remove_file(path);
        }
        fs::rename(&tmp_path, path)?;
        Ok(())
    }

    /// Chuyển đổi cấu hình từ file `GestureMouse.ini` cũ sang `config.json` và tạo `.bak`.
    pub fn migrate_ini_file_with_backup(
        ini_path: &Path,
        json_path: &Path,
    ) -> Result<Option<AppConfig>, ConfigError> {
        if json_path.exists() || !ini_path.exists() {
            return Ok(None);
        }
        let content = fs::read_to_string(ini_path)?;
        let mut backup = ini_path.to_path_buf();
        let bak_ext = match ini_path.extension().and_then(|e| e.to_str()) {
            Some(ext) if !ext.is_empty() => format!("{ext}.bak"),
            _ => "bak".to_string(),
        };
        backup.set_extension(bak_ext);
        fs::copy(ini_path, &backup)?;

        let cfg = migrate_from_ini(&content);
        Self::save_atomic(json_path, &cfg)?;
        Ok(Some(cfg))
    }
}

fn temp_path(target: &Path) -> PathBuf {
    let mut tmp = target.as_os_str().to_os_string();
    tmp.push(".tmp");
    PathBuf::from(tmp)
}

fn parse_bool(val: &str, default: bool) -> bool {
    match val.trim().to_ascii_lowercase().as_str() {
        "1" | "true" | "yes" | "on" => true,
        "0" | "false" | "no" | "off" => false,
        _ => default,
    }
}

fn parse_csv_list(val: &str) -> Vec<String> {
    val.split(['|', ',', ';'])
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(ToString::to_string)
        .collect()
}

fn normalize_migrated_hotkey(val: &str) -> String {
    parse_hotkey(val)
        .map(|h| h.format_display())
        .unwrap_or_else(|| val.trim().to_string())
}

/// Đọc văn bản INI cũ (hỗ trợ cả UTF-8 BOM) và ánh xạ sang `AppConfig`.
pub fn migrate_from_ini(ini_text: &str) -> AppConfig {
    let mut cfg = AppConfig::default();
    let text = ini_text.strip_prefix('\u{feff}').unwrap_or(ini_text);

    for line in text.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty()
            || trimmed.starts_with(';')
            || trimmed.starts_with('#')
            || trimmed.starts_with('[')
        {
            continue;
        }
        let Some((k, v)) = trimmed.split_once('=') else {
            continue;
        };
        let key = k.trim().to_ascii_lowercase();
        let val = v.trim();
        match key.as_str() {
            "language" => {
                if val.eq_ignore_ascii_case("en") {
                    cfg.language = Language::En;
                } else if val.eq_ignore_ascii_case("vi") {
                    cfg.language = Language::Vi;
                }
            }
            "scrollstyle" => {
                if let Ok(n) = val.parse::<u8>() {
                    cfg.scroll_style = if n == 2 { 2 } else { 1 };
                }
            }
            "gestureenabled" => cfg.gesture_enabled = parse_bool(val, cfg.gesture_enabled),
            "excludedapps" => cfg.excluded_apps = parse_csv_list(val),
            "aotenabled" => cfg.aot_enabled = parse_bool(val, cfg.aot_enabled),
            "aothotkey" => cfg.aot_hotkey = normalize_migrated_hotkey(val),
            "aotborder" => cfg.aot_border = parse_bool(val, cfg.aot_border),
            "aotdefaultopacity" | "aotopacity" => {
                if let Ok(n) = val.parse::<u8>() {
                    cfg.aot_opacity = n.clamp(20, 100);
                }
            }
            "appwinswitchenabled" => cfg.aws_enabled = parse_bool(val, cfg.aws_enabled),
            "appwinswitchhotkey" => cfg.aws_fwd_hotkey = normalize_migrated_hotkey(val),
            "appwinswitchbackhotkey" => cfg.aws_back_hotkey = normalize_migrated_hotkey(val),
            "appwinswitchshowpreview" => cfg.aws_preview = parse_bool(val, cfg.aws_preview),
            "audioswitchenabled" => cfg.audio_switch_enabled = parse_bool(val, true),
            "audioswitchhotkey" => cfg.audio_switch_hotkey = normalize_migrated_hotkey(val),
            "audioswitchselectedids" => cfg.audio_switch_selected_ids = val.to_string(),
            "eyecareenabled" => cfg.eye_care_enabled = parse_bool(val, cfg.eye_care_enabled),
            "eyecareworkminutes" => {
                if let Ok(n) = val.parse::<u32>() {
                    cfg.eye_care_work_minutes = n.max(1);
                }
            }
            "eyecarebreakseconds" => {
                if let Ok(n) = val.parse::<u32>() {
                    cfg.eye_care_break_seconds = n.max(5);
                }
            }
            "eyecaredimscreen" => cfg.eye_care_dim_screen = parse_bool(val, true),
            "allhotkeysenabled" => cfg.all_hotkeys_enabled = parse_bool(val, true),
            "pasteplainenabled" => cfg.paste_plain_enabled = parse_bool(val, true),
            "sysmuteenabled" => cfg.sys_mute_enabled = parse_bool(val, true),
            "brightnesshotkeyenabled" => cfg.brightness_hotkey_enabled = parse_bool(val, true),
            "volumecontrolenabled" => cfg.volume_control_enabled = parse_bool(val, true),
            "lockcenterhotkey" => cfg.lock_center_hotkey = normalize_migrated_hotkey(val),
            "lockkeyboard" => cfg.lock_keyboard = parse_bool(val, true),
            "mouselockenabled" | "lockmouseclick" => cfg.lock_mouse = parse_bool(val, true),
            "autolockidleenabled" => cfg.idle_lock_enabled = parse_bool(val, false),
            "autolockidleminutes" | "autolockminutes" => {
                if let Ok(n) = val.parse::<u32>() {
                    cfg.idle_lock_minutes = n.max(1);
                }
            }
            "showdesktoponidlelock" => cfg.show_desktop_on_idle_lock = parse_bool(val, false),
            "preventscreenoff" => cfg.prevent_screen_off = parse_bool(val, false),
            "preventsleep" => cfg.prevent_sleep = parse_bool(val, false),
            "windowslogononly" => cfg.windows_logon_only = parse_bool(val, false),
            "alwaysshowlocktoast" => cfg.always_show_lock_toast = parse_bool(val, true),
            "allowspace" => cfg.allow_space = parse_bool(val, false),
            "allowmedia" => cfg.allow_media = parse_bool(val, true),
            "allownav" => cfg.allow_nav = parse_bool(val, false),
            "allowmousemove" => cfg.allow_mouse_move = parse_bool(val, true),
            "allowmousewheel" => cfg.allow_mouse_wheel = parse_bool(val, false),
            _ => {}
        }
    }
    cfg
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    fn unique_temp_dir(label: &str) -> PathBuf {
        let nanos = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        std::env::temp_dir().join(format!("gm_test_{label}_tiếng việt_{nanos}"))
    }

    #[test]
    fn config_round_trips_and_supports_partial_legacy_json() {
        let partial = r#"{ "language": "en", "scrollStyle": 2 }"#;
        let cfg: AppConfig = serde_json::from_str(partial).unwrap();
        assert_eq!(cfg.language, Language::En);
        assert_eq!(cfg.scroll_style, 2);
        assert!(cfg.gesture_enabled);
        assert_eq!(cfg.lock_center_hotkey, "Ctrl+Alt+L");

        let json = serde_json::to_string(&cfg).unwrap();
        let restored: AppConfig = serde_json::from_str(&json).unwrap();
        assert_eq!(restored, cfg);
    }

    #[test]
    fn atomic_save_works_with_vietnamese_and_spaced_paths() {
        let dir = unique_temp_dir("save");
        let path = dir.join("config.json");
        let cfg = AppConfig {
            language: Language::En,
            excluded_apps: vec!["notepad.exe".to_string()],
            ..Default::default()
        };

        ConfigStore::save_atomic(&path, &cfg).unwrap();
        let loaded = ConfigStore::load_or_default(&path).unwrap();
        assert_eq!(loaded, cfg);

        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn migrates_legacy_ini_and_creates_backup() {
        let dir = unique_temp_dir("migrate");
        fs::create_dir_all(&dir).unwrap();
        let ini_path = dir.join("GestureMouse.ini");
        let json_path = dir.join("config.json");
        let ini = "\u{feff}[General]\nLanguage=en\nScrollStyle=2\nExcludedApps=photoshop.exe|game.exe\nLockCenterHotkey=^!l\nEyeCareEnabled=1\nEyeCareWorkMinutes=30\n";
        fs::write(&ini_path, ini).unwrap();

        let migrated = ConfigStore::migrate_ini_file_with_backup(&ini_path, &json_path)
            .unwrap()
            .expect("should migrate");
        assert_eq!(migrated.language, Language::En);
        assert_eq!(migrated.scroll_style, 2);
        assert_eq!(migrated.excluded_apps, vec!["photoshop.exe", "game.exe"]);
        assert_eq!(migrated.lock_center_hotkey, "Ctrl+Alt+L");
        assert!(migrated.eye_care_enabled);
        assert_eq!(migrated.eye_care_work_minutes, 30);
        assert!(dir.join("GestureMouse.ini.bak").exists());
        assert!(json_path.exists());

        // Chạy lần 2 không ghi đè config.json đã có
        let second = ConfigStore::migrate_ini_file_with_backup(&ini_path, &json_path).unwrap();
        assert!(second.is_none());

        let _ = fs::remove_dir_all(&dir);
    }
}
