use serde::{Deserialize, Serialize};

use crate::hotkey::normalize_process_name;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct WindowSummary {
    pub id: u64,
    pub process_name: String,
    pub title: String,
}

/// Xoay vòng qua các cửa sổ cùng tiến trình/ứng dụng (`forward = true`: tiến, `false`: lùi).
pub fn cycle_app_windows(
    windows: &[WindowSummary],
    active_id: u64,
    forward: bool,
) -> Option<u64> {
    let active = windows.iter().find(|w| w.id == active_id)?;
    let target_proc = normalize_process_name(&active.process_name);
    if target_proc.is_empty() {
        return None;
    }

    let same_app: Vec<u64> = windows
        .iter()
        .filter(|w| normalize_process_name(&w.process_name) == target_proc)
        .map(|w| w.id)
        .collect();

    if same_app.len() <= 1 {
        return None;
    }

    let idx = same_app.iter().position(|&id| id == active_id)?;
    let next_idx = if forward {
        (idx + 1) % same_app.len()
    } else if idx == 0 {
        same_app.len() - 1
    } else {
        idx - 1
    };
    Some(same_app[next_idx])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cycles_forward_and_backward_within_same_process() {
        let windows = vec![
            WindowSummary { id: 1, process_name: "chrome.exe".into(), title: "Tab 1".into() },
            WindowSummary { id: 2, process_name: "notepad.exe".into(), title: "Note".into() },
            WindowSummary { id: 3, process_name: "Chrome.EXE".into(), title: "Tab 2".into() },
            WindowSummary { id: 4, process_name: "chrome".into(), title: "Tab 3".into() },
        ];

        assert_eq!(cycle_app_windows(&windows, 1, true), Some(3));
        assert_eq!(cycle_app_windows(&windows, 4, true), Some(1));
        assert_eq!(cycle_app_windows(&windows, 1, false), Some(4));
        assert_eq!(cycle_app_windows(&windows, 2, true), None);
        assert_eq!(cycle_app_windows(&windows, 99, true), None);
    }
}
