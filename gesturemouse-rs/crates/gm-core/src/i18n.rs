use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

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

    pub fn code(self) -> &'static str {
        match self {
            Language::Vi => "vi",
            Language::En => "en",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TrayLabels {
    pub tooltip: &'static str,
    pub toggle_gesture: &'static str,
    pub open_settings: &'static str,
    pub open_quicknote: &'static str,
    pub open_dashboard: &'static str,
    pub lock_center: &'static str,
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
            open_dashboard: "Bảng điều khiển MiniApp",
            lock_center: "Trung tâm khóa (Ctrl+Alt+L)",
            switch_language: "Chuyển sang English",
            quit: "Thoát",
        },
        Language::En => TrayLabels {
            tooltip: "GestureMouse — Mouse gesture utility",
            toggle_gesture: "Enable mouse gestures",
            open_settings: "Settings",
            open_quicknote: "Quick Note",
            open_dashboard: "MiniApp Dashboard",
            lock_center: "Lock Center (Ctrl+Alt+L)",
            switch_language: "Switch to Tiếng Việt",
            quit: "Quit",
        },
    }
}

pub fn ui_strings(lang: Language) -> BTreeMap<String, String> {
    let pairs: &[(&str, &str)] = match lang {
        Language::Vi => &[
            ("Tray_Enabled", "Đang bật"),
            ("Tray_Disabled", "Đang tắt"),
            ("Tray_Settings", "Thiết lập..."),
            ("Tray_Language", "Ngôn ngữ"),
            ("Tray_Exit", "Thoát"),
            ("Set_Title", "Cài đặt"),
            ("Set_HeaderGeneral", "Cài đặt chung"),
            ("Set_SubGeneral", "Ngôn ngữ, giao diện và khởi động cùng hệ thống"),
            ("Set_HeaderScrollGesture", "Cử chỉ & Cuộn"),
            ("Set_SubScrollGesture", "Tùy chỉnh hành vi cuộn quán tính và cử chỉ chuột"),
            ("Set_HeaderShortcuts", "Phím tắt & Tiện ích"),
            ("Set_SubShortcuts", "Âm thanh, độ sáng, MiniApps và tiện ích nhanh"),
            ("Set_HeaderLock", "Khóa & Bảo mật"),
            ("Set_SubLock", "Khóa bàn phím/chuột, Focus Lock và tự khóa khi rảnh"),
            ("Set_HeaderAbout", "Giới thiệu"),
            ("Set_SubAbout", "Phiên bản, phím tắt tổng hợp và kiểm tra cập nhật"),
            ("Set_GroupMoveResize", "Move & Resize Windows"),
            ("Set_HeaderSub", "Tùy chỉnh thao tác cửa sổ, ghim và chặn popup"),
            ("Set_AutoStart", "Khởi chạy cùng hệ thống"),
            ("Set_Language", "Ngôn ngữ hiển thị:"),
            ("Set_ExcludedAppsBtn", "Ứng dụng loại trừ..."),
            ("Set_PrivAdmin", "Quyền Quản trị (Administrator)"),
            ("Set_PrivUIA", "Đặc quyền UIAccess (Tích hợp hệ thống)"),
            ("Set_PrivStandard", "Quyền Tiêu chuẩn (Standard User)"),
            ("Set_PrivMacTrusted", "Đã cấp quyền Accessibility (macOS)"),
            ("Set_PrivMacMissing", "Chưa cấp quyền Accessibility (macOS)"),
            ("Set_PrivMacHelp", "Mở Cài đặt Hệ thống > Quyền riêng tư & Bảo mật > Trợ năng để cho phép GestureMouse điều khiển cử chỉ chuột và cửa sổ."),
            ("AOT_UnpinAllBtn", "Bỏ ghim tất cả"),
            ("AOT_MacLimitNote", "Lưu ý macOS: chỉ hỗ trợ ghim nổi trực tiếp các cửa sổ nội bộ của GestureMouse (như QuickNote)."),
            ("Mic_DevAll", "Tất cả micro đang hoạt động"),
            ("Mic_DevDefault", "Mặc định hệ thống"),
            ("Hk_ConflictWarn", "⚠ Trùng phím tắt với: "),
            ("LC_BtnCancel", "Hủy"),
            ("Hint_Back", "Quay lại"),
            ("Hint_Forward", "Tiến tới"),
            ("Hint_PrevTab", "Tab trước"),
            ("Hint_NextTab", "Tab tiếp theo"),
            ("Hint_CloseTab", "Đóng tab"),
            ("Hint_Refresh", "Làm mới"),
            ("Update_Latest", "Bạn đang dùng phiên bản mới nhất."),
            ("Update_Failed", "Không thể kiểm tra cập nhật. Vui lòng kiểm tra kết nối mạng."),
        ],
        Language::En => &[
            ("Tray_Enabled", "Enabled"),
            ("Tray_Disabled", "Disabled"),
            ("Tray_Settings", "Settings..."),
            ("Tray_Language", "Language"),
            ("Tray_Exit", "Quit"),
            ("Set_Title", "Settings"),
            ("Set_HeaderGeneral", "General"),
            ("Set_SubGeneral", "Language, theme, and startup preferences"),
            ("Set_HeaderScrollGesture", "Gestures & Scroll"),
            ("Set_SubScrollGesture", "Configure kinetic scrolling and mouse gestures"),
            ("Set_HeaderShortcuts", "Shortcuts & Utilities"),
            ("Set_SubShortcuts", "Audio, brightness, MiniApps, and quick tools"),
            ("Set_HeaderLock", "Lock & Security"),
            ("Set_SubLock", "Keyboard/mouse lock, Focus Lock, and idle auto-lock"),
            ("Set_HeaderAbout", "About"),
            ("Set_SubAbout", "Version info, shortcuts overview, and update check"),
            ("Set_GroupMoveResize", "Move & Resize Windows"),
            ("Set_HeaderSub", "Customize window dragging, pinning, and popup blocking"),
            ("Set_AutoStart", "Launch at startup"),
            ("Set_Language", "Display language:"),
            ("Set_ExcludedAppsBtn", "Excluded apps..."),
            ("Set_PrivAdmin", "Administrator Privileges"),
            ("Set_PrivUIA", "UIAccess Privileges (System Integrated)"),
            ("Set_PrivStandard", "Standard User"),
            ("Set_PrivMacTrusted", "Accessibility Permission Granted (macOS)"),
            ("Set_PrivMacMissing", "Accessibility Permission Missing (macOS)"),
            ("Set_PrivMacHelp", "Open System Settings > Privacy & Security > Accessibility to allow GestureMouse to control gestures and windows."),
            ("AOT_UnpinAllBtn", "Unpin All"),
            ("AOT_MacLimitNote", "macOS note: floating pin applies directly to GestureMouse's own windows (such as QuickNote)."),
            ("Mic_DevAll", "All active microphones"),
            ("Mic_DevDefault", "System Default"),
            ("Hk_ConflictWarn", "⚠ Conflicts with: "),
            ("LC_BtnCancel", "Cancel"),
            ("Hint_Back", "Back"),
            ("Hint_Forward", "Forward"),
            ("Hint_PrevTab", "Previous Tab"),
            ("Hint_NextTab", "Next Tab"),
            ("Hint_CloseTab", "Close Tab"),
            ("Hint_Refresh", "Refresh"),
            ("Update_Latest", "You are using the latest version."),
            ("Update_Failed", "Could not check for updates. Please check your network connection."),
        ],
    };
    pairs
        .iter()
        .map(|(k, v)| ((*k).to_string(), (*v).to_string()))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn language_toggle_switches_between_vi_and_en() {
        assert_eq!(Language::default(), Language::Vi);
        assert_eq!(Language::Vi.toggle(), Language::En);
        assert_eq!(Language::En.toggle(), Language::Vi);
        assert_eq!(Language::Vi.code(), "vi");
        assert_eq!(Language::En.code(), "en");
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
    fn ui_strings_have_matching_keys_between_vi_and_en() {
        let vi = ui_strings(Language::Vi);
        let en = ui_strings(Language::En);
        assert_eq!(vi.len(), en.len());
        for key in vi.keys() {
            assert!(en.contains_key(key), "missing key in EN: {key}");
        }
    }

    #[test]
    fn language_serializes_lowercase() {
        assert_eq!(serde_json::to_string(&Language::Vi).unwrap(), "\"vi\"");
        assert_eq!(serde_json::to_string(&Language::En).unwrap(), "\"en\"");
    }
}
