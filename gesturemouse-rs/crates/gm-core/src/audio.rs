use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum MicMuteMode {
    #[default]
    Toggle,
    PushToTalk,
}

#[derive(Debug, Clone)]
pub struct MicMuteController {
    pub muted: bool,
    pub ptt_invert: bool,
    pub release_delay_ms: u32,
    ptt_pressed: bool,
    pending_release_at_ms: Option<u64>,
}

impl Default for MicMuteController {
    fn default() -> Self {
        Self::new(false, false, 200)
    }
}

impl MicMuteController {
    pub fn new(muted: bool, ptt_invert: bool, release_delay_ms: u32) -> Self {
        Self {
            muted,
            ptt_invert,
            release_delay_ms,
            ptt_pressed: false,
            pending_release_at_ms: None,
        }
    }

    pub fn toggle(&mut self) -> bool {
        self.pending_release_at_ms = None;
        self.muted = !self.muted;
        self.muted
    }

    /// Khi nhấn giữ phím PTT: nếu thường (`ptt_invert = false`) thì mở mic (`muted = false`).
    pub fn on_ptt_down(&mut self) -> bool {
        self.ptt_pressed = true;
        self.pending_release_at_ms = None;
        self.muted = self.ptt_invert;
        self.muted
    }

    /// Khi nhả phím PTT: lên lịch trả về trạng thái nghỉ sau `release_delay_ms`.
    pub fn on_ptt_up(&mut self, now_ms: u64) -> Option<bool> {
        if !self.ptt_pressed {
            return None;
        }
        self.ptt_pressed = false;
        if self.release_delay_ms == 0 {
            self.muted = !self.ptt_invert;
            return Some(self.muted);
        }
        self.pending_release_at_ms = Some(now_ms.saturating_add(self.release_delay_ms as u64));
        None
    }

    /// Gọi định kỳ để hoàn tất trễ nhả mic PTT; trả về `Some(muted)` nếu trạng thái vừa đổi.
    pub fn tick(&mut self, now_ms: u64) -> Option<bool> {
        if let Some(deadline) = self.pending_release_at_ms {
            if now_ms >= deadline {
                self.pending_release_at_ms = None;
                self.muted = !self.ptt_invert;
                return Some(self.muted);
            }
        }
        None
    }

    /// An toàn khi mất focus hoặc dừng hook: giải phóng PTT để tránh kẹt mic.
    pub fn force_release(&mut self) -> bool {
        self.ptt_pressed = false;
        self.pending_release_at_ms = None;
        self.muted = !self.ptt_invert;
        self.muted
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AudioDeviceEntry {
    pub id: String,
    pub name: String,
    pub is_default: bool,
}

/// Bộ xoay vòng thiết bị âm thanh đầu ra (`AudioSwitcher`).
pub struct AudioSwitcherController;

impl AudioSwitcherController {
    pub fn next_output_device<'a>(
        devices: &'a [AudioDeviceEntry],
        selected_ids_pipe: &str,
    ) -> Option<&'a AudioDeviceEntry> {
        if devices.is_empty() {
            return None;
        }
        let selected: Vec<&str> = selected_ids_pipe
            .split('|')
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .collect();

        let pool: Vec<&AudioDeviceEntry> = if selected.is_empty() {
            devices.iter().collect()
        } else {
            let filtered: Vec<&AudioDeviceEntry> = devices
                .iter()
                .filter(|d| selected.iter().any(|&id| id == d.id))
                .collect();
            if filtered.is_empty() {
                devices.iter().collect()
            } else {
                filtered
            }
        };

        if pool.len() == 1 {
            return Some(pool[0]);
        }

        let current_idx = pool.iter().position(|d| d.is_default).unwrap_or(pool.len() - 1);
        Some(pool[(current_idx + 1) % pool.len()])
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mic_toggle_and_ptt_with_release_delay() {
        let mut mic = MicMuteController::new(true, false, 200);
        assert!(!mic.toggle());
        assert!(mic.toggle());

        // PTT press opens mic
        assert!(!mic.on_ptt_down());
        assert!(mic.on_ptt_up(1000).is_none());
        assert!(mic.tick(1100).is_none());
        assert_eq!(mic.tick(1200), Some(true));

        // Inverted PTT mutes while held
        let mut inv = MicMuteController::new(false, true, 0);
        assert!(inv.on_ptt_down());
        assert_eq!(inv.on_ptt_up(100), Some(false));
        assert!(!inv.force_release());
    }

    #[test]
    fn audio_switcher_cycles_selected_or_all_devices() {
        let devices = vec![
            AudioDeviceEntry { id: "a".into(), name: "Speakers".into(), is_default: true },
            AudioDeviceEntry { id: "b".into(), name: "HDMI".into(), is_default: false },
            AudioDeviceEntry { id: "c".into(), name: "Headset".into(), is_default: false },
        ];
        assert_eq!(
            AudioSwitcherController::next_output_device(&devices, "").map(|d| d.id.as_str()),
            Some("b")
        );
        assert_eq!(
            AudioSwitcherController::next_output_device(&devices, "a|c").map(|d| d.id.as_str()),
            Some("c")
        );
        // Selected IDs disconnected -> fall back to active devices
        assert_eq!(
            AudioSwitcherController::next_output_device(&devices, "missing").map(|d| d.id.as_str()),
            Some("b")
        );
        assert!(AudioSwitcherController::next_output_device(&[], "").is_none());
    }
}
