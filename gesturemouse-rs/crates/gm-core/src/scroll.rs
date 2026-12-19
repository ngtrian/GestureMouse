use std::collections::VecDeque;

use serde::{Deserialize, Serialize};

pub const PIXELS_PER_SCROLL_STEP: f64 = 22.0;
pub const MAX_SCROLL_STEPS_PER_TICK: i32 = 6;
pub const MOUSE_STOP_THRESHOLD_PX: f64 = 5.0;
pub const FLING_MIN_VELOCITY: f64 = 120.0;
pub const FLING_MAX_VELOCITY: f64 = 25_000.0;
pub const FLING_STOP_VELOCITY: f64 = 25.0;
pub const FLING_MAX_IDLE_SECS: f64 = 0.15;
pub const FLING_FRICTION_PER_SEC: f64 = 2.8;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
pub enum ScrollStyle {
    /// Kéo nội dung giống màn hình cảm ứng (mặc định = 1).
    #[default]
    DragContent = 1,
    /// Kéo thanh cuộn truyền thống (= 2).
    DragScrollbar = 2,
}

impl ScrollStyle {
    pub fn from_u8(val: u8) -> Self {
        if val == 2 {
            ScrollStyle::DragScrollbar
        } else {
            ScrollStyle::DragContent
        }
    }
}

#[derive(Debug, Clone)]
pub struct KineticScrollState {
    style: ScrollStyle,
    accumulator_y: f64,
    velocity_y: f64,
    last_move_ms: u64,
    samples: VecDeque<(i32, u64)>,
}

impl Default for KineticScrollState {
    fn default() -> Self {
        Self::new(ScrollStyle::DragContent)
    }
}

impl KineticScrollState {
    pub fn new(style: ScrollStyle) -> Self {
        Self {
            style,
            accumulator_y: 0.0,
            velocity_y: 0.0,
            last_move_ms: 0,
            samples: VecDeque::with_capacity(5),
        }
    }

    pub fn set_style(&mut self, style: ScrollStyle) {
        self.style = style;
    }

    pub fn reset(&mut self) {
        self.accumulator_y = 0.0;
        self.velocity_y = 0.0;
        self.last_move_ms = 0;
        self.samples.clear();
    }

    /// Ghi nhận chuyển động dọc và trả về số nấc cuộn (dương = cuộn lên / WheelUp, âm = cuộn xuống / WheelDown).
    pub fn push_vertical_move(&mut self, y: i32, dy: f64, now_ms: u64) -> i32 {
        if self.samples.len() >= 5 {
            self.samples.pop_front();
        }
        self.samples.push_back((y, now_ms));
        self.last_move_ms = now_ms;

        if self.samples.len() >= 2 {
            let first = self.samples.front().copied().unwrap();
            let last = self.samples.back().copied().unwrap();
            let dt_secs = (last.1.saturating_sub(first.1)) as f64 / 1000.0;
            if dt_secs > 0.0 {
                self.velocity_y = (last.0 - first.0) as f64 / dt_secs;
            }
        }

        self.accumulator_y += dy;
        let abs_acc = self.accumulator_y.abs();
        if abs_acc < PIXELS_PER_SCROLL_STEP {
            return 0;
        }

        let steps = ((abs_acc / PIXELS_PER_SCROLL_STEP).floor() as i32)
            .min(MAX_SCROLL_STEPS_PER_TICK);
        let acc_sign = if self.accumulator_y > 0.0 { 1.0 } else { -1.0 };
        self.accumulator_y -= acc_sign * (steps as f64) * PIXELS_PER_SCROLL_STEP;

        // DragContent: kéo lên (dy < 0) => WheelDown (âm); DragScrollbar: kéo lên => WheelUp (dương)
        let dir = match self.style {
            ScrollStyle::DragContent => {
                if acc_sign < 0.0 {
                    -1
                } else {
                    1
                }
            }
            ScrollStyle::DragScrollbar => {
                if acc_sign < 0.0 {
                    1
                } else {
                    -1
                }
            }
        };
        dir * steps
    }

    pub fn try_start_fling(
        &self,
        now_ms: u64,
        total_abs_dy: f64,
        mouse_x: i32,
        mouse_y: i32,
    ) -> Option<FlingState> {
        let idle_secs = now_ms.saturating_sub(self.last_move_ms) as f64 / 1000.0;
        if idle_secs <= FLING_MAX_IDLE_SECS
            && self.velocity_y.abs() >= FLING_MIN_VELOCITY
            && total_abs_dy >= 15.0
        {
            let multiplier = 1.1 + (self.velocity_y.abs() / 1000.0);
            let initial_velocity =
                (self.velocity_y * multiplier).clamp(-FLING_MAX_VELOCITY, FLING_MAX_VELOCITY);
            Some(FlingState::new(
                initial_velocity,
                self.style,
                mouse_x,
                mouse_y,
            ))
        } else {
            None
        }
    }
}

#[derive(Debug, Clone, PartialEq)]
pub struct FlingState {
    pub velocity_y: f64,
    pub style: ScrollStyle,
    pub start_x: i32,
    pub start_y: i32,
    accumulator_y: f64,
    pub active: bool,
}

impl FlingState {
    pub fn new(velocity_y: f64, style: ScrollStyle, start_x: i32, start_y: i32) -> Self {
        Self {
            velocity_y,
            style,
            start_x,
            start_y,
            accumulator_y: 0.0,
            active: true,
        }
    }

    /// Tiến một frame quán tính. Trả về số nấc cuộn (0 nếu chưa đủ 1 bước hoặc đã dừng).
    pub fn step(&mut self, dt_secs: f64, current_x: i32, current_y: i32) -> i32 {
        if !self.active || dt_secs <= 0.0 {
            return 0;
        }
        let dx = (current_x - self.start_x) as f64;
        let dy = (current_y - self.start_y) as f64;
        if (dx * dx + dy * dy).sqrt() > MOUSE_STOP_THRESHOLD_PX {
            self.active = false;
            return 0;
        }

        let delta_px = self.velocity_y * dt_secs;
        self.accumulator_y += delta_px;
        let decay = (-FLING_FRICTION_PER_SEC * dt_secs).exp();
        self.velocity_y *= decay;

        if self.velocity_y.abs() < FLING_STOP_VELOCITY {
            self.active = false;
        }

        let abs_acc = self.accumulator_y.abs();
        if abs_acc < PIXELS_PER_SCROLL_STEP {
            return 0;
        }
        let steps = ((abs_acc / PIXELS_PER_SCROLL_STEP).floor() as i32)
            .min(MAX_SCROLL_STEPS_PER_TICK);
        let acc_sign = if self.accumulator_y > 0.0 { 1.0 } else { -1.0 };
        self.accumulator_y -= acc_sign * (steps as f64) * PIXELS_PER_SCROLL_STEP;

        let dir = match self.style {
            ScrollStyle::DragContent => {
                if acc_sign < 0.0 {
                    -1
                } else {
                    1
                }
            }
            ScrollStyle::DragScrollbar => {
                if acc_sign < 0.0 {
                    1
                } else {
                    -1
                }
            }
        };
        dir * steps
    }
}

/// AutoScroll dựa trên khoảng cách con trỏ tới điểm neo ban đầu (hỗ trợ 60–120Hz).
#[derive(Debug, Clone, Default)]
pub struct AutoScrollState {
    pub active: bool,
    pub anchor_y: i32,
    pub deadzone_px: i32,
    accumulator_y: f64,
}

impl AutoScrollState {
    pub fn start(&mut self, anchor_y: i32) {
        self.active = true;
        self.anchor_y = anchor_y;
        self.deadzone_px = 18;
        self.accumulator_y = 0.0;
    }

    pub fn stop(&mut self) {
        self.active = false;
        self.accumulator_y = 0.0;
    }

    pub fn step(&mut self, current_y: i32, dt_secs: f64) -> i32 {
        if !self.active || dt_secs <= 0.0 {
            return 0;
        }
        let offset = current_y - self.anchor_y;
        if offset.abs() <= self.deadzone_px {
            return 0;
        }
        let speed_px_per_sec = (offset.abs() - self.deadzone_px) as f64 * 12.0;
        let sign = if offset > 0 { -1.0 } else { 1.0 }; // kéo xuống -> cuộn xuống (âm)
        self.accumulator_y += sign * speed_px_per_sec * dt_secs;
        let steps = (self.accumulator_y / PIXELS_PER_SCROLL_STEP).trunc() as i32;
        self.accumulator_y -= (steps as f64) * PIXELS_PER_SCROLL_STEP;
        steps.clamp(-MAX_SCROLL_STEPS_PER_TICK, MAX_SCROLL_STEPS_PER_TICK)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn drag_content_and_scrollbar_scroll_opposite_directions() {
        let mut content = KineticScrollState::new(ScrollStyle::DragContent);
        let mut bar = KineticScrollState::new(ScrollStyle::DragScrollbar);

        assert_eq!(content.push_vertical_move(100, -44.0, 10), -2);
        assert_eq!(bar.push_vertical_move(100, -44.0, 10), 2);
    }

    #[test]
    fn fling_starts_decays_and_brakes_on_mouse_move() {
        let mut scroll = KineticScrollState::new(ScrollStyle::DragContent);
        scroll.push_vertical_move(500, -20.0, 0);
        scroll.push_vertical_move(440, -60.0, 50);

        let mut fling = scroll
            .try_start_fling(80, 80.0, 100, 440)
            .expect("should launch fling");
        assert!(fling.velocity_y < 0.0);

        let steps = fling.step(0.05, 100, 440);
        assert!(steps < 0);
        assert!(fling.active);

        // Moving mouse beyond threshold stops fling immediately
        let stopped = fling.step(0.016, 120, 440);
        assert_eq!(stopped, 0);
        assert!(!fling.active);
    }

    #[test]
    fn autoscroll_respects_deadzone_and_scales_with_offset() {
        let mut auto = AutoScrollState::default();
        auto.start(500);
        assert_eq!(auto.step(510, 0.016), 0);
        let steps = auto.step(650, 0.05);
        assert!(steps < 0);
        auto.stop();
        assert!(!auto.active);
    }
}
