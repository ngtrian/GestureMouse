use std::collections::{BTreeMap, VecDeque};

use serde::{Deserialize, Serialize};

use crate::hotkey::normalize_process_name;

pub const POPUP_LOG_LIMIT: usize = 200;

const SYSTEM_PROTECTED_CLASSES: &[&str] = &[
    "progman",
    "workerw",
    "shell_traywnd",
    "dv2controlhost",
    "taskmanagerwindow",
];

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum PopupAction {
    #[default]
    Close,
    Minimize,
    Hide,
    ClickButton,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct PopupRule {
    pub id: String,
    pub enabled: bool,
    pub name: String,
    pub process: String,
    pub class_name: String,
    pub title: String,
    pub text: String,
    pub action: PopupAction,
    pub button: String,
}

impl Default for PopupRule {
    fn default() -> Self {
        Self {
            id: String::new(),
            enabled: true,
            name: String::new(),
            process: String::new(),
            class_name: String::new(),
            title: String::new(),
            text: String::new(),
            action: PopupAction::Close,
            button: String::new(),
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PopupLogEntry {
    pub id: u64,
    pub timestamp_ms: u64,
    pub rule_name: String,
    pub process: String,
    pub class_name: String,
    pub title: String,
    pub action: PopupAction,
}

#[derive(Debug, Clone)]
pub struct CandidateWindow<'a> {
    pub process: &'a str,
    pub class_name: &'a str,
    pub title: &'a str,
    pub text: &'a str,
}

#[derive(Debug, Default, Clone)]
pub struct PopupBlockerEngine {
    pub rules: Vec<PopupRule>,
    logs: VecDeque<PopupLogEntry>,
    next_log_id: u64,
}

impl PopupBlockerEngine {
    pub fn new(rules: Vec<PopupRule>) -> Self {
        Self {
            rules,
            logs: VecDeque::new(),
            next_log_id: 1,
        }
    }

    pub fn is_protected_window(candidate: &CandidateWindow<'_>) -> bool {
        let cls = candidate.class_name.trim().to_ascii_lowercase();
        if SYSTEM_PROTECTED_CLASSES.contains(&cls.as_str()) {
            return true;
        }
        let proc_norm = normalize_process_name(candidate.process);
        proc_norm == "gesturemouse"
    }

    /// Tìm rule khớp đầu tiên; trả về `None` nếu cửa sổ thuộc whitelist hệ thống.
    pub fn evaluate(&mut self, candidate: &CandidateWindow<'_>, now_ms: u64) -> Option<PopupRule> {
        if Self::is_protected_window(candidate) {
            return None;
        }
        let matched = self
            .rules
            .iter()
            .find(|rule| rule.enabled && rule_matches(rule, candidate))
            .cloned();

        if let Some(ref rule) = matched {
            self.push_log(PopupLogEntry {
                id: self.next_log_id,
                timestamp_ms: now_ms,
                rule_name: rule.name.clone(),
                process: candidate.process.to_string(),
                class_name: candidate.class_name.to_string(),
                title: candidate.title.to_string(),
                action: rule.action,
            });
            self.next_log_id += 1;
        }
        matched
    }

    pub fn logs(&self) -> Vec<PopupLogEntry> {
        self.logs.iter().cloned().collect()
    }

    pub fn clear_logs(&mut self) {
        self.logs.clear();
    }

    fn push_log(&mut self, entry: PopupLogEntry) {
        if self.logs.len() >= POPUP_LOG_LIMIT {
            self.logs.pop_front();
        }
        self.logs.push_back(entry);
    }
}

fn rule_matches(rule: &PopupRule, candidate: &CandidateWindow<'_>) -> bool {
    let has_any_criteria = !rule.process.trim().is_empty()
        || !rule.class_name.trim().is_empty()
        || !rule.title.trim().is_empty()
        || !rule.text.trim().is_empty();
    if !has_any_criteria {
        return false;
    }

    if !rule.process.trim().is_empty()
        && normalize_process_name(&rule.process) != normalize_process_name(candidate.process)
    {
        return false;
    }
    if !contains_ci(candidate.class_name, &rule.class_name) {
        return false;
    }
    if !contains_ci(candidate.title, &rule.title) {
        return false;
    }
    if !contains_ci(candidate.text, &rule.text) {
        return false;
    }
    true
}

fn contains_ci(haystack: &str, needle: &str) -> bool {
    let n = needle.trim();
    if n.is_empty() {
        return true;
    }
    haystack.to_ascii_lowercase().contains(&n.to_ascii_lowercase())
}

/// Chuyển đổi định dạng `PopupRules.ini` cũ sang danh sách `PopupRule`.
pub fn import_rules_from_legacy_ini(ini_text: &str) -> Vec<PopupRule> {
    let text = ini_text.strip_prefix('\u{feff}').unwrap_or(ini_text);
    let mut sections: BTreeMap<String, BTreeMap<String, String>> = BTreeMap::new();
    let mut current_sec = String::new();

    for line in text.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with(';') {
            continue;
        }
        if let Some(sec) = trimmed.strip_prefix('[').and_then(|s| s.strip_suffix(']')) {
            current_sec = sec.trim().to_string();
            continue;
        }
        if !current_sec.is_empty() {
            if let Some((k, v)) = trimmed.split_once('=') {
                sections
                    .entry(current_sec.clone())
                    .or_default()
                    .insert(k.trim().to_ascii_lowercase(), v.trim().to_string());
            }
        }
    }

    let mut rules = Vec::new();
    for (sec, kv) in sections {
        if sec.eq_ignore_ascii_case("meta") {
            continue;
        }
        let action = match kv.get("action").map(|s| s.to_ascii_lowercase()).as_deref() {
            Some("minimize") => PopupAction::Minimize,
            Some("hide") => PopupAction::Hide,
            Some("clickbutton") | Some("click") => PopupAction::ClickButton,
            _ => PopupAction::Close,
        };
        rules.push(PopupRule {
            id: sec.clone(),
            enabled: kv.get("enabled").is_none_or(|v| v != "0" && !v.eq_ignore_ascii_case("false")),
            name: kv.get("name").cloned().unwrap_or(sec),
            process: kv.get("process").cloned().unwrap_or_default(),
            class_name: kv.get("class").cloned().unwrap_or_default(),
            title: kv.get("title").cloned().unwrap_or_default(),
            text: kv.get("text").cloned().unwrap_or_default(),
            action,
            button: kv.get("button").cloned().unwrap_or_default(),
        });
    }
    rules
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn matches_rules_protects_system_windows_and_records_logs() {
        let mut engine = PopupBlockerEngine::new(vec![PopupRule {
            id: "r1".into(),
            enabled: true,
            name: "Block Updater".into(),
            process: "updater.exe".into(),
            title: "Update".into(),
            action: PopupAction::Close,
            ..Default::default()
        }]);

        let system = CandidateWindow {
            process: "updater.exe",
            class_name: "Shell_TrayWnd",
            title: "Update",
            text: "",
        };
        assert!(engine.evaluate(&system, 10).is_none());

        let gm = CandidateWindow {
            process: "GestureMouse.exe",
            class_name: "Chrome_WidgetWin_1",
            title: "Update",
            text: "",
        };
        assert!(engine.evaluate(&gm, 11).is_none());

        let popup = CandidateWindow {
            process: "UPDATER.EXE",
            class_name: "#32770",
            title: "New Update Available",
            text: "",
        };
        let hit = engine.evaluate(&popup, 100).expect("should match popup");
        assert_eq!(hit.id, "r1");
        assert_eq!(engine.logs().len(), 1);
    }

    #[test]
    fn imports_legacy_popup_rules_ini() {
        let ini = "[Meta]\nCount=1\n[Rule1]\nEnabled=1\nName=Ad\nProcess=ad.exe\nClass=#32770\nTitle=Promo\nAction=Minimize\n";
        let rules = import_rules_from_legacy_ini(ini);
        assert_eq!(rules.len(), 1);
        assert_eq!(rules[0].name, "Ad");
        assert_eq!(rules[0].process, "ad.exe");
        assert_eq!(rules[0].action, PopupAction::Minimize);
    }
}
