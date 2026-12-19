use serde::{Deserialize, Serialize};

pub const APP_NAME: &str = "GestureMouse";
pub const APP_VERSION: &str = env!("CARGO_PKG_VERSION");
pub const APP_REPO: &str = "ngtrian/GestureMouse";

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Language {
    #[default]
    Vi,
    En,
}

impl Language {
    pub fn toggle(self) -> Self {
        match self {
            Language::Vi => Language::En,
            Language::En => Language::Vi,
        }
    }
}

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

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TrayLabels {
    pub tooltip: &'static str,
    pub toggle_gesture: &'static str,
    pub open_settings: &'static str,
    pub open_quicknote: &'static str,
    pub switch_language: &'static str,
    pub quit: &'static str,
}

pub fn tray_labels(lang: Language) -> TrayLabels {
    match lang {
        Language::Vi => TrayLabels {
            tooltip: "GestureMouse — Hỗ trợ cử chỉ chuột",
            toggle_gesture: "Bật cử chỉ chuột",
            open_settings: "Cài đặt",
            open_quicknote: "Ghi chú nhanh",
            switch_language: "Chuyển sang English",
            quit: "Thoát",
        },
        Language::En => TrayLabels {
            tooltip: "GestureMouse — Mouse gesture utility",
            toggle_gesture: "Enable mouse gestures",
            open_settings: "Settings",
            open_quicknote: "Quick Note",
            switch_language: "Switch to Tiếng Việt",
            quit: "Quit",
        },
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn language_toggle_switches_between_vi_and_en() {
        assert_eq!(Language::default(), Language::Vi);
        assert_eq!(Language::Vi.toggle(), Language::En);
        assert_eq!(Language::En.toggle(), Language::Vi);
    }

    #[test]
    fn tray_labels_return_localized_strings() {
        let vi = tray_labels(Language::Vi);
        let en = tray_labels(Language::En);
        assert_eq!(vi.open_settings, "Cài đặt");
        assert_eq!(en.open_settings, "Settings");
        assert_eq!(vi.quit, "Thoát");
        assert_eq!(en.quit, "Quit");
    }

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

    #[test]
    fn language_serializes_lowercase() {
        assert_eq!(serde_json::to_string(&Language::Vi).unwrap(), "\"vi\"");
        assert_eq!(serde_json::to_string(&Language::En).unwrap(), "\"en\"");
    }
}
