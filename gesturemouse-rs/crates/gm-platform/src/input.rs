use std::sync::Arc;

/// Dấu nhận diện gắn vào `dwExtraInfo` (Windows) hoặc `CGEventSourceUserData` (macOS)
/// để hook bỏ qua sự kiện do chính GestureMouse giả lập, tránh vòng lặp vô hạn.
pub const INJECTED_EXTRA_INFO: usize = 0x474D_5253;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum MouseButtonKind {
    Left,
    Right,
    Middle,
    X1,
    X2,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct Modifiers {
    pub ctrl: bool,
    pub alt: bool,
    pub shift: bool,
    pub meta: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum InputEvent {
    MouseMove { x: i32, y: i32 },
    MouseButton { button: MouseButtonKind, down: bool, x: i32, y: i32 },
    MouseWheel { delta: i32, x: i32, y: i32 },
    Key { vk: u32, down: bool, modifiers: Modifiers },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum HookDecision {
    Pass,
    Consume,
}

pub type HookCallback = Arc<dyn Fn(InputEvent) -> HookDecision + Send + Sync>;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct KeyComboTokens {
    pub modifiers: Modifiers,
    pub key: String,
}

/// Phân tách chuỗi tổ hợp phím dạng chuẩn (`Ctrl+Alt+Left`, `Cmd+W`, `Ctrl+Shift+Tab`)
/// thành modifiers và tên phím chính.
pub fn parse_key_combo_tokens(combo: &str) -> Option<KeyComboTokens> {
    let trimmed = combo.trim();
    if trimmed.is_empty() {
        return None;
    }
    let mut modifiers = Modifiers::default();
    let mut key = String::new();
    for part in trimmed.split('+').map(str::trim).filter(|p| !p.is_empty()) {
        match part.to_ascii_lowercase().as_str() {
            "ctrl" | "control" => modifiers.ctrl = true,
            "alt" | "option" | "opt" => modifiers.alt = true,
            "shift" => modifiers.shift = true,
            "win" | "meta" | "cmd" | "command" | "super" => modifiers.meta = true,
            _ => key = part.to_string(),
        }
    }
    if key.is_empty() {
        None
    } else {
        Some(KeyComboTokens { modifiers, key })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_key_combo_tokens() {
        let t = parse_key_combo_tokens("Ctrl+Shift+Tab").unwrap();
        assert!(t.modifiers.ctrl && t.modifiers.shift && !t.modifiers.alt && !t.modifiers.meta);
        assert_eq!(t.key, "Tab");

        let mac = parse_key_combo_tokens("Cmd+[").unwrap();
        assert!(mac.modifiers.meta);
        assert_eq!(mac.key, "[");

        assert!(parse_key_combo_tokens("Ctrl+").is_none());
        assert!(parse_key_combo_tokens("").is_none());
    }

    #[test]
    fn injected_marker_is_non_zero() {
        assert_ne!(INJECTED_EXTRA_INFO, 0);
    }
}
