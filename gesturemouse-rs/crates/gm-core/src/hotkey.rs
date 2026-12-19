use std::collections::HashMap;

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Hotkey {
    pub ctrl: bool,
    pub alt: bool,
    pub shift: bool,
    pub meta: bool,
    pub key: String,
}

impl Hotkey {
    pub fn is_empty(&self) -> bool {
        self.key.trim().is_empty()
    }

    /// Định dạng chuỗi hiển thị chuẩn hóa, ví dụ: `Ctrl+Alt+L`.
    pub fn format_display(&self) -> String {
        if self.is_empty() {
            return String::new();
        }
        let mut parts = Vec::with_capacity(5);
        if self.ctrl {
            parts.push("Ctrl".to_string());
        }
        if self.alt {
            parts.push("Alt".to_string());
        }
        if self.shift {
            parts.push("Shift".to_string());
        }
        if self.meta {
            parts.push("Meta".to_string());
        }
        parts.push(self.key.clone());
        parts.join("+")
    }

    /// Khóa chuẩn hóa để so sánh trùng phím tắt (không phân biệt hoa thường).
    pub fn normalized_key(&self) -> String {
        self.format_display().to_ascii_lowercase()
    }
}

/// Phân tích chuỗi phím tắt theo cả cú pháp chuẩn (`Ctrl+Alt+L`, `Cmd+W`)
/// và cú pháp AutoHotkey v2 (`^!l`, `^+v`, `#s`).
pub fn parse_hotkey(raw: &str) -> Option<Hotkey> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return None;
    }

    let mut hk = Hotkey::default();
    let looks_like_ahk_prefix = trimmed.starts_with(['^', '!', '#', '~', '$', '*'])
        || trimmed.contains('{')
        || (trimmed.starts_with('+') && trimmed.len() >= 2);
    let is_plus_separated = trimmed.contains('+') && !looks_like_ahk_prefix;

    if is_plus_separated {
        for part in trimmed.split('+').map(str::trim).filter(|s| !s.is_empty()) {
            match part.to_ascii_lowercase().as_str() {
                "ctrl" | "control" => hk.ctrl = true,
                "alt" | "option" | "opt" => hk.alt = true,
                "shift" => hk.shift = true,
                "win" | "meta" | "cmd" | "command" | "super" => hk.meta = true,
                _ => hk.key = normalize_key_name(part),
            }
        }
    } else {
        let mut chars = trimmed.chars().peekable();
        while let Some(&ch) = chars.peek() {
            match ch {
                '^' => {
                    hk.ctrl = true;
                    chars.next();
                }
                '!' => {
                    hk.alt = true;
                    chars.next();
                }
                '+' => {
                    hk.shift = true;
                    chars.next();
                }
                '#' => {
                    hk.meta = true;
                    chars.next();
                }
                '~' | '$' | '*' => {
                    chars.next();
                }
                _ => break,
            }
        }
        let rest: String = chars.collect();
        let rest = rest.trim().trim_matches(|c| c == '{' || c == '}');
        if !rest.is_empty() {
            hk.key = normalize_key_name(rest);
        }
    }

    if hk.is_empty() {
        None
    } else {
        Some(hk)
    }
}

fn normalize_key_name(raw: &str) -> String {
    let lower = raw.to_ascii_lowercase();
    match lower.as_str() {
        "esc" | "escape" => "Escape".to_string(),
        "ret" | "enter" | "return" => "Enter".to_string(),
        "spc" | "space" => "Space".to_string(),
        "tab" => "Tab".to_string(),
        "bs" | "backspace" => "Backspace".to_string(),
        "del" | "delete" => "Delete".to_string(),
        "left" | "arrowleft" => "Left".to_string(),
        "right" | "arrowright" => "Right".to_string(),
        "up" | "arrowup" => "Up".to_string(),
        "down" | "arrowdown" => "Down".to_string(),
        "pgup" | "pageup" => "PageUp".to_string(),
        "pgdn" | "pagedown" => "PageDown".to_string(),
        "`" | "sc029" | "backquote" => "`".to_string(),
        _ if raw.len() == 1 => raw.to_ascii_uppercase(),
        _ if lower.starts_with('f')
            && lower.len() <= 3
            && lower[1..].chars().all(|c| c.is_ascii_digit()) =>
        {
            lower.to_ascii_uppercase()
        }
        _ => raw.to_string(),
    }
}

/// Tìm các cặp phím tắt bị trùng nhau trong danh sách `(label, raw_hotkey)`.
pub fn find_hotkey_conflicts(entries: &[(String, String)]) -> Vec<(String, String, String)> {
    let mut seen: HashMap<String, String> = HashMap::new();
    let mut conflicts = Vec::new();
    for (label, raw) in entries {
        if let Some(hk) = parse_hotkey(raw) {
            let norm = hk.normalized_key();
            if let Some(existing_label) = seen.get(&norm) {
                conflicts.push((existing_label.clone(), label.clone(), hk.format_display()));
            } else {
                seen.insert(norm, label.clone());
            }
        }
    }
    conflicts
}

/// Chuẩn hóa tên tiến trình để so khớp `ExcludedApps` đa nền tảng.
pub fn normalize_process_name(name: &str) -> String {
    let trimmed = name.trim().to_ascii_lowercase();
    let base = trimmed
        .rsplit(['\\', '/'])
        .next()
        .unwrap_or(trimmed.as_str());
    base.strip_suffix(".exe").unwrap_or(base).to_string()
}

/// Kiểm tra một tiến trình có nằm trong danh sách loại trừ hay không.
pub fn is_process_excluded(process_name: &str, excluded: &[String]) -> bool {
    let target = normalize_process_name(process_name);
    if target.is_empty() {
        return false;
    }
    excluded
        .iter()
        .any(|item| normalize_process_name(item) == target)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_standard_and_ahk_hotkeys() {
        let std_hk = parse_hotkey("Ctrl+Alt+L").unwrap();
        assert!(std_hk.ctrl && std_hk.alt && !std_hk.shift && !std_hk.meta);
        assert_eq!(std_hk.key, "L");
        assert_eq!(std_hk.format_display(), "Ctrl+Alt+L");

        let ahk_hk = parse_hotkey("^!l").unwrap();
        assert_eq!(ahk_hk, std_hk);

        let mac_hk = parse_hotkey("Cmd+Shift+Space").unwrap();
        assert!(mac_hk.meta && mac_hk.shift);
        assert_eq!(mac_hk.format_display(), "Shift+Meta+Space");

        let ahk_braced = parse_hotkey("^+!{Tab}").unwrap();
        assert_eq!(ahk_braced.format_display(), "Ctrl+Alt+Shift+Tab");

        assert!(parse_hotkey("").is_none());
        assert!(parse_hotkey("   ").is_none());
    }

    #[test]
    fn detects_hotkey_conflicts_across_formats() {
        let entries = vec![
            ("Lock Center".to_string(), "Ctrl+Alt+L".to_string()),
            ("Other".to_string(), "^!l".to_string()),
            ("Quick Note".to_string(), "Ctrl+Alt+N".to_string()),
            ("Unset".to_string(), "".to_string()),
        ];
        let conflicts = find_hotkey_conflicts(&entries);
        assert_eq!(conflicts.len(), 1);
        assert_eq!(conflicts[0].0, "Lock Center");
        assert_eq!(conflicts[0].1, "Other");
        assert_eq!(conflicts[0].2, "Ctrl+Alt+L");
    }

    #[test]
    fn excluded_apps_matcher_ignores_case_path_and_exe_suffix() {
        let excluded = vec!["photoshop.exe".to_string(), "Valorant".to_string()];
        assert!(is_process_excluded("Photoshop.EXE", &excluded));
        assert!(is_process_excluded(
            r"C:\Program Files\Adobe\Photoshop.exe",
            &excluded
        ));
        assert!(is_process_excluded("valorant", &excluded));
        assert!(!is_process_excluded("chrome.exe", &excluded));
        assert!(!is_process_excluded("", &excluded));
    }
}
