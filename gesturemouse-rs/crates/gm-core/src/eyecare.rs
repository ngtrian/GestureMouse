use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum EyeCarePhase {
    #[default]
    Disabled,
    Working,
    OnBreak,
    Paused,
}

#[derive(Debug, Clone)]
pub struct EyeCareScheduler {
    pub enabled: bool,
    pub work_seconds: u64,
    pub break_seconds: u64,
    pub dim_screen: bool,
    pub phase: EyeCarePhase,
    pub remaining_seconds: u64,
}

impl Default for EyeCareScheduler {
    fn default() -> Self {
        Self::new(false, 20, 20, true)
    }
}

impl EyeCareScheduler {
    pub fn new(enabled: bool, work_minutes: u32, break_seconds: u32, dim_screen: bool) -> Self {
        let work_secs = (work_minutes.max(1) as u64) * 60;
        let break_secs = break_seconds.max(5) as u64;
        Self {
            enabled,
            work_seconds: work_secs,
            break_seconds: break_secs,
            dim_screen,
            phase: if enabled {
                EyeCarePhase::Working
            } else {
                EyeCarePhase::Disabled
            },
            remaining_seconds: if enabled { work_secs } else { 0 },
        }
    }

    pub fn configure(&mut self, enabled: bool, work_minutes: u32, break_seconds: u32, dim_screen: bool) {
        self.enabled = enabled;
        self.work_seconds = (work_minutes.max(1) as u64) * 60;
        self.break_seconds = break_seconds.max(5) as u64;
        self.dim_screen = dim_screen;
        if !enabled {
            self.phase = EyeCarePhase::Disabled;
            self.remaining_seconds = 0;
        } else if self.phase == EyeCarePhase::Disabled {
            self.phase = EyeCarePhase::Working;
            self.remaining_seconds = self.work_seconds;
        }
    }

    /// Tiến bộ đếm `elapsed_secs` giây; trả về `Some(new_phase)` khi chuyển pha.
    pub fn tick(&mut self, elapsed_secs: u64) -> Option<EyeCarePhase> {
        if !self.enabled || matches!(self.phase, EyeCarePhase::Disabled | EyeCarePhase::Paused) {
            return None;
        }
        if elapsed_secs < self.remaining_seconds {
            self.remaining_seconds -= elapsed_secs;
            return None;
        }
        match self.phase {
            EyeCarePhase::Working => {
                self.phase = EyeCarePhase::OnBreak;
                self.remaining_seconds = self.break_seconds;
                Some(EyeCarePhase::OnBreak)
            }
            EyeCarePhase::OnBreak => {
                self.phase = EyeCarePhase::Working;
                self.remaining_seconds = self.work_seconds;
                Some(EyeCarePhase::Working)
            }
            _ => None,
        }
    }

    pub fn skip_break(&mut self) {
        if self.enabled {
            self.phase = EyeCarePhase::Working;
            self.remaining_seconds = self.work_seconds;
        }
    }

    /// Khôi phục trạng thái sạch khi máy tỉnh dậy sau Sleep/Wake (không kẹt tint tối).
    pub fn on_system_wake(&mut self) {
        if self.enabled {
            self.phase = EyeCarePhase::Working;
            self.remaining_seconds = self.work_seconds;
        } else {
            self.phase = EyeCarePhase::Disabled;
            self.remaining_seconds = 0;
        }
    }

    /// Độ mờ overlay dịu mắt hiện tại (`0.0` khi không nghỉ hoặc tắt dim).
    pub fn tint_opacity(&self) -> f32 {
        if self.enabled && self.dim_screen && self.phase == EyeCarePhase::OnBreak {
            0.35
        } else {
            0.0
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn transitions_between_working_and_break_and_restores_on_wake() {
        let mut eye = EyeCareScheduler::new(true, 1, 10, true);
        assert_eq!(eye.phase, EyeCarePhase::Working);
        assert_eq!(eye.tint_opacity(), 0.0);

        assert!(eye.tick(30).is_none());
        assert_eq!(eye.remaining_seconds, 30);

        assert_eq!(eye.tick(30), Some(EyeCarePhase::OnBreak));
        assert_eq!(eye.tint_opacity(), 0.35);

        eye.on_system_wake();
        assert_eq!(eye.phase, EyeCarePhase::Working);
        assert_eq!(eye.tint_opacity(), 0.0);
        assert_eq!(eye.remaining_seconds, 60);

        assert_eq!(eye.tick(60), Some(EyeCarePhase::OnBreak));
        assert_eq!(eye.tick(10), Some(EyeCarePhase::Working));
    }

    #[test]
    fn disabled_scheduler_never_dims_or_transitions() {
        let mut eye = EyeCareScheduler::new(false, 20, 20, true);
        assert!(eye.tick(9999).is_none());
        assert_eq!(eye.tint_opacity(), 0.0);
    }
}
