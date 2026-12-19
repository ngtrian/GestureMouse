use std::collections::BTreeMap;

use serde::{Deserialize, Serialize};

pub const MIN_AOT_OPACITY: u8 = 20;
pub const MAX_AOT_OPACITY: u8 = 100;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PinnedWindow {
    pub id: u64,
    pub opacity: u8,
    pub click_through: bool,
}

/// Quản lý trạng thái các cửa sổ ghim Always On Top.
#[derive(Debug, Default, Clone)]
pub struct AlwaysOnTopManager {
    pinned: BTreeMap<u64, PinnedWindow>,
}

impl AlwaysOnTopManager {
    /// Trả về `true` nếu hệ điều hành hỗ trợ ghim nổi cửa sổ ứng dụng ngoài qua API công khai.
    pub fn supports_external_windows(os: &str) -> bool {
        os.eq_ignore_ascii_case("windows")
    }

    /// Bật/tắt ghim cho `window_id`; trả về `Some(PinnedWindow)` nếu vừa ghim, `None` nếu vừa bỏ ghim.
    pub fn toggle_pin(&mut self, window_id: u64, default_opacity: u8, auto_click_through: bool) -> Option<PinnedWindow> {
        if self.pinned.remove(&window_id).is_some() {
            return None;
        }
        let item = PinnedWindow {
            id: window_id,
            opacity: default_opacity.clamp(MIN_AOT_OPACITY, MAX_AOT_OPACITY),
            click_through: auto_click_through,
        };
        self.pinned.insert(window_id, item.clone());
        Some(item)
    }

    pub fn is_pinned(&self, window_id: u64) -> bool {
        self.pinned.contains_key(&window_id)
    }

    pub fn adjust_opacity(&mut self, window_id: u64, delta: i8) -> Option<u8> {
        let entry = self.pinned.get_mut(&window_id)?;
        let next = (entry.opacity as i16 + delta as i16)
            .clamp(MIN_AOT_OPACITY as i16, MAX_AOT_OPACITY as i16) as u8;
        entry.opacity = next;
        Some(next)
    }

    pub fn toggle_click_through(&mut self, window_id: u64) -> Option<bool> {
        let entry = self.pinned.get_mut(&window_id)?;
        entry.click_through = !entry.click_through;
        Some(entry.click_through)
    }

    pub fn unpin_all(&mut self) -> Vec<u64> {
        let ids: Vec<u64> = self.pinned.keys().copied().collect();
        self.pinned.clear();
        ids
    }

    pub fn prune_dead<F>(&mut self, mut is_alive: F) -> Vec<u64>
    where
        F: FnMut(u64) -> bool,
    {
        let dead: Vec<u64> = self
            .pinned
            .keys()
            .copied()
            .filter(|&id| !is_alive(id))
            .collect();
        for id in &dead {
            self.pinned.remove(id);
        }
        dead
    }

    pub fn pinned_count(&self) -> usize {
        self.pinned.len()
    }

    pub fn list(&self) -> Vec<PinnedWindow> {
        self.pinned.values().cloned().collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn manages_pin_opacity_click_through_and_dead_cleanup() {
        let mut mgr = AlwaysOnTopManager::default();
        assert!(AlwaysOnTopManager::supports_external_windows("windows"));
        assert!(!AlwaysOnTopManager::supports_external_windows("macos"));

        let p = mgr.toggle_pin(10, 90, false).unwrap();
        assert_eq!(p.opacity, 90);
        assert_eq!(mgr.pinned_count(), 1);
        assert_eq!(mgr.adjust_opacity(10, 20), Some(100));
        assert_eq!(mgr.adjust_opacity(10, -90), Some(MIN_AOT_OPACITY));
        assert_eq!(mgr.toggle_click_through(10), Some(true));

        mgr.toggle_pin(20, 100, false);
        let pruned = mgr.prune_dead(|id| id == 20);
        assert_eq!(pruned, vec![10]);
        assert_eq!(mgr.pinned_count(), 1);
        assert_eq!(mgr.unpin_all(), vec![20]);
        assert_eq!(mgr.pinned_count(), 0);
    }
}
