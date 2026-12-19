pub mod aot;
pub mod audio;
pub mod config;
pub mod eyecare;
pub mod gesture;
pub mod hotkey;
pub mod i18n;
pub mod lock;
pub mod notes;
pub mod popup_blocker;
pub mod scroll;
pub mod text;
pub mod translate;
pub mod window_ops;
pub mod window_switcher;

use serde::{Deserialize, Serialize};

pub use aot::{AlwaysOnTopManager, PinnedWindow};
pub use audio::{AudioDeviceEntry, AudioSwitcherController, MicMuteController, MicMuteMode};
pub use config::{migrate_from_ini, AppConfig, ConfigError, ConfigStore};
pub use eyecare::{EyeCarePhase, EyeCareScheduler};
pub use gesture::{
    action_to_key_combo, clean_gesture, is_draw_gesture_supported_process, map_gesture_action,
    DirectionMode, GestureAction, GestureOutcome, GestureTracker, MoveUpdate,
};
pub use hotkey::{
    find_hotkey_conflicts, is_process_excluded, normalize_process_name, parse_hotkey, Hotkey,
};
pub use i18n::{tray_labels, ui_strings, Language, TrayLabels};
pub use lock::{
    hash_unlock_keyword, LockDecision, LockManager, LockMode, LockWhitelist, DEFAULT_UNLOCK_KEYWORD,
};
pub use notes::{NoteStore, NoteStoreError, StickyNote};
pub use popup_blocker::{
    import_rules_from_legacy_ini, CandidateWindow, PopupAction, PopupBlockerEngine, PopupLogEntry,
    PopupRule,
};
pub use scroll::{AutoScrollState, FlingState, KineticScrollState, ScrollStyle};
pub use text::{remove_vietnamese_accents, transform_text, TextTransformKind};
pub use translate::{
    build_google_translate_url, parse_google_translate_payload, TranslateCache, TranslateRequest,
    TranslateResponse,
};
pub use window_ops::{
    compute_rect, detect_resize_zone, MinimizeStack, MoveResizeSession, Rect, ResizeZone,
};
pub use window_switcher::{cycle_app_windows, WindowSummary};

pub const APP_NAME: &str = "GestureMouse";
pub const APP_VERSION: &str = env!("CARGO_PKG_VERSION");
pub const APP_REPO: &str = "ngtrian/GestureMouse";

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AppInfo {
    pub name: String,
    pub version: String,
    pub repo: String,
    pub os: String,
}

impl AppInfo {
    pub fn current(os: impl Into<String>) -> Self {
        Self {
            name: APP_NAME.to_string(),
            version: APP_VERSION.to_string(),
            repo: APP_REPO.to_string(),
            os: os.into(),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn app_info_serializes_as_camel_case_json() {
        let info = AppInfo::current("windows");
        let json = serde_json::to_value(&info).expect("serialize AppInfo");
        assert_eq!(json["name"], "GestureMouse");
        assert_eq!(json["version"], APP_VERSION);
        assert_eq!(json["repo"], "ngtrian/GestureMouse");
        assert_eq!(json["os"], "windows");

        let restored: AppInfo = serde_json::from_value(json).expect("deserialize AppInfo");
        assert_eq!(restored, info);
    }
}
