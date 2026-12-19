use crate::hotkey::normalize_process_name;
use crate::scroll::{FlingState, KineticScrollState, ScrollStyle};

pub const MIN_MOVE_THRESHOLD: f64 = 10.0;
pub const DIAGONAL_ANGLE_MIN_DEG: f64 = 30.0;
pub const DIAGONAL_ANGLE_MAX_DEG: f64 = 65.0;
pub const CLICK_RELEASE_MAX_PX: f64 = 6.0;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DirectionMode {
    None,
    Horizontal,
    Diagonal,
    Vertical,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum GestureAction {
    Back,
    Forward,
    PrevTab,
    NextTab,
    CloseTab,
    Refresh,
}

impl GestureAction {
    pub fn hint_key(self) -> &'static str {
        match self {
            GestureAction::Back => "Hint_Back",
            GestureAction::Forward => "Hint_Forward",
            GestureAction::PrevTab => "Hint_PrevTab",
            GestureAction::NextTab => "Hint_NextTab",
            GestureAction::CloseTab => "Hint_CloseTab",
            GestureAction::Refresh => "Hint_Refresh",
        }
    }

    pub fn code(self) -> &'static str {
        match self {
            GestureAction::Back => "L",
            GestureAction::Forward => "R",
            GestureAction::PrevTab => "LU",
            GestureAction::NextTab => "LD",
            GestureAction::CloseTab => "RU",
            GestureAction::Refresh => "RD",
        }
    }
}

/// Rút gọn các ký tự hướng lặp liên tiếp, ví dụ `"LLUUR"` -> `"LUR"`.
pub fn clean_gesture(raw: &str) -> String {
    let mut cleaned = String::with_capacity(raw.len());
    let mut last: Option<char> = None;
    for ch in raw.chars() {
        if last != Some(ch) {
            cleaned.push(ch);
            last = Some(ch);
        }
    }
    cleaned
}

pub fn map_gesture_action(path: &str) -> Option<GestureAction> {
    match clean_gesture(path).as_str() {
        "L" => Some(GestureAction::Back),
        "R" => Some(GestureAction::Forward),
        "LU" => Some(GestureAction::PrevTab),
        "LD" => Some(GestureAction::NextTab),
        "RU" => Some(GestureAction::CloseTab),
        "RD" => Some(GestureAction::Refresh),
        _ => None,
    }
}

/// Ánh xạ hành động cử chỉ sang tổ hợp phím tương ứng theo hệ điều hành.
pub fn action_to_key_combo(action: GestureAction, os: &str) -> &'static str {
    if os.eq_ignore_ascii_case("macos") {
        match action {
            GestureAction::Back => "Cmd+[",
            GestureAction::Forward => "Cmd+]",
            GestureAction::PrevTab => "Ctrl+Shift+Tab",
            GestureAction::NextTab => "Ctrl+Tab",
            GestureAction::CloseTab => "Cmd+W",
            GestureAction::Refresh => "Cmd+R",
        }
    } else {
        match action {
            GestureAction::Back => "Alt+Left",
            GestureAction::Forward => "Alt+Right",
            GestureAction::PrevTab => "Ctrl+Shift+Tab",
            GestureAction::NextTab => "Ctrl+Tab",
            GestureAction::CloseTab => "Ctrl+W",
            GestureAction::Refresh => "Ctrl+R",
        }
    }
}

/// Kiểm tra cửa sổ có hỗ trợ vẽ cử chỉ điều hướng (trình duyệt & File Explorer / Finder).
pub fn is_draw_gesture_supported_process(process_name: &str) -> bool {
    let norm = normalize_process_name(process_name);
    matches!(
        norm.as_str(),
        "explorer"
            | "finder"
            | "chrome"
            | "google chrome"
            | "msedge"
            | "microsoft edge"
            | "firefox"
            | "coccoc"
            | "brave"
            | "brave browser"
            | "opera"
            | "vivaldi"
            | "arc"
            | "zen"
            | "waterfox"
            | "safari"
    )
}

#[derive(Debug, Clone, PartialEq)]
pub enum MoveUpdate {
    None,
    HintChanged { path: String, action: Option<GestureAction> },
    ScrollSteps(i32),
}

#[derive(Debug, Clone, PartialEq)]
pub enum GestureOutcome {
    None,
    Execute(GestureAction),
    PassRightClick,
    StartFling(FlingState),
    Braked,
}

#[derive(Debug, Clone)]
pub struct GestureTracker {
    active: bool,
    direction: DirectionMode,
    gesture_drawn: bool,
    supports_draw: bool,
    start_x: i32,
    start_y: i32,
    last_x: i32,
    last_y: i32,
    path: String,
    scroll_triggered: bool,
    was_braking_fling: bool,
    total_abs_dy: f64,
    scroll_state: KineticScrollState,
}

impl Default for GestureTracker {
    fn default() -> Self {
        Self::new(ScrollStyle::DragContent)
    }
}

impl GestureTracker {
    pub fn new(style: ScrollStyle) -> Self {
        Self {
            active: false,
            direction: DirectionMode::None,
            gesture_drawn: false,
            supports_draw: false,
            start_x: 0,
            start_y: 0,
            last_x: 0,
            last_y: 0,
            path: String::new(),
            scroll_triggered: false,
            was_braking_fling: false,
            total_abs_dy: 0.0,
            scroll_state: KineticScrollState::new(style),
        }
    }

    pub fn set_scroll_style(&mut self, style: ScrollStyle) {
        self.scroll_state.set_style(style);
    }

    pub fn is_active(&self) -> bool {
        self.active
    }

    pub fn on_right_down(
        &mut self,
        x: i32,
        y: i32,
        supports_draw: bool,
        was_braking_fling: bool,
    ) {
        self.active = true;
        self.direction = DirectionMode::None;
        self.gesture_drawn = false;
        self.supports_draw = supports_draw;
        self.start_x = x;
        self.start_y = y;
        self.last_x = x;
        self.last_y = y;
        self.path.clear();
        self.scroll_triggered = false;
        self.was_braking_fling = was_braking_fling;
        self.total_abs_dy = 0.0;
        self.scroll_state.reset();
    }

    pub fn on_move(&mut self, x: i32, y: i32, now_ms: u64) -> MoveUpdate {
        if !self.active {
            return MoveUpdate::None;
        }
        let dx = (x - self.last_x) as f64;
        let dy = (y - self.last_y) as f64;
        let distance = (dx * dx + dy * dy).sqrt();
        if distance <= MIN_MOVE_THRESHOLD {
            return MoveUpdate::None;
        }

        if self.direction == DirectionMode::None {
            if !self.supports_draw {
                self.direction = DirectionMode::Vertical;
            } else {
                let denom = if dx.abs() < 0.0001 { 0.0001 } else { dx };
                let angle_deg = (dy / denom).atan().abs().to_degrees();
                self.direction = if (DIAGONAL_ANGLE_MIN_DEG..=DIAGONAL_ANGLE_MAX_DEG)
                    .contains(&angle_deg)
                {
                    DirectionMode::Diagonal
                } else if angle_deg < DIAGONAL_ANGLE_MIN_DEG {
                    DirectionMode::Horizontal
                } else {
                    DirectionMode::Vertical
                };
            }
        }

        self.last_x = x;
        self.last_y = y;

        match self.direction {
            DirectionMode::Horizontal if !self.scroll_triggered => {
                self.gesture_drawn = true;
                let token = if dx.abs() > dy.abs() {
                    if dx > 0.0 {
                        "R"
                    } else {
                        "L"
                    }
                } else if dy > 0.0 {
                    "D"
                } else {
                    "U"
                };
                self.append_direction(token)
            }
            DirectionMode::Diagonal if !self.scroll_triggered => {
                self.gesture_drawn = true;
                let token = match (dx > 0.0, dy < 0.0) {
                    (true, true) => "2h",
                    (true, false) => "4h",
                    (false, true) => "10h",
                    (false, false) => "8h",
                };
                self.append_direction(token)
            }
            DirectionMode::Vertical | DirectionMode::None => {
                if dy != 0.0 {
                    self.total_abs_dy += dy.abs();
                    let steps = self.scroll_state.push_vertical_move(y, dy, now_ms);
                    if steps != 0 {
                        return MoveUpdate::ScrollSteps(steps);
                    }
                }
                MoveUpdate::None
            }
            _ => MoveUpdate::None,
        }
    }

    pub fn on_right_up(&mut self, end_x: i32, end_y: i32, now_ms: u64) -> GestureOutcome {
        if !self.active {
            return GestureOutcome::None;
        }
        self.active = false;
        let dx = (end_x - self.start_x) as f64;
        let dy = (end_y - self.start_y) as f64;
        let release_dist = (dx * dx + dy * dy).sqrt();

        let outcome = if self.gesture_drawn
            && matches!(
                self.direction,
                DirectionMode::Horizontal | DirectionMode::Diagonal
            ) {
            match map_gesture_action(&self.path) {
                Some(action) => GestureOutcome::Execute(action),
                None => GestureOutcome::None,
            }
        } else if self.was_braking_fling
            && !self.gesture_drawn
            && self.direction != DirectionMode::Vertical
            && self.total_abs_dy < CLICK_RELEASE_MAX_PX
            && release_dist < CLICK_RELEASE_MAX_PX
        {
            GestureOutcome::Braked
        } else if !self.scroll_triggered
            && !self.gesture_drawn
            && self.direction != DirectionMode::Vertical
            && self.total_abs_dy < CLICK_RELEASE_MAX_PX
            && release_dist < CLICK_RELEASE_MAX_PX
        {
            GestureOutcome::PassRightClick
        } else if self.direction == DirectionMode::Vertical
            || (!self.gesture_drawn && self.total_abs_dy > 15.0)
        {
            match self
                .scroll_state
                .try_start_fling(now_ms, self.total_abs_dy, end_x, end_y)
            {
                Some(fling) => GestureOutcome::StartFling(fling),
                None => GestureOutcome::None,
            }
        } else {
            GestureOutcome::None
        };

        self.direction = DirectionMode::None;
        self.gesture_drawn = false;
        self.path.clear();
        self.scroll_triggered = false;
        self.was_braking_fling = false;
        self.total_abs_dy = 0.0;
        outcome
    }

    fn append_direction(&mut self, token: &str) -> MoveUpdate {
        let old = clean_gesture(&self.path);
        if !self.path.ends_with(token) {
            self.path.push_str(token);
        }
        let cleaned = clean_gesture(&self.path);
        self.path = cleaned.clone();
        if cleaned != old {
            MoveUpdate::HintChanged {
                action: map_gesture_action(&cleaned),
                path: cleaned,
            }
        } else {
            MoveUpdate::None
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cleans_and_maps_all_six_navigation_gestures() {
        assert_eq!(clean_gesture("LLLUUUR"), "LUR");
        assert_eq!(map_gesture_action("LL"), Some(GestureAction::Back));
        assert_eq!(map_gesture_action("R"), Some(GestureAction::Forward));
        assert_eq!(map_gesture_action("LU"), Some(GestureAction::PrevTab));
        assert_eq!(map_gesture_action("LD"), Some(GestureAction::NextTab));
        assert_eq!(map_gesture_action("RU"), Some(GestureAction::CloseTab));
        assert_eq!(map_gesture_action("RD"), Some(GestureAction::Refresh));
        assert_eq!(map_gesture_action("LRU"), None);
    }

    #[test]
    fn maps_actions_to_os_specific_key_combos() {
        assert_eq!(action_to_key_combo(GestureAction::Back, "windows"), "Alt+Left");
        assert_eq!(action_to_key_combo(GestureAction::Back, "macos"), "Cmd+[");
        assert_eq!(action_to_key_combo(GestureAction::CloseTab, "windows"), "Ctrl+W");
        assert_eq!(action_to_key_combo(GestureAction::CloseTab, "macos"), "Cmd+W");
    }

    #[test]
    fn tracks_horizontal_then_up_gesture_and_short_right_click() {
        let mut tracker = GestureTracker::new(ScrollStyle::DragContent);

        // Short right click passes through
        tracker.on_right_down(100, 100, true, false);
        assert_eq!(
            tracker.on_right_up(102, 101, 50),
            GestureOutcome::PassRightClick
        );

        // Braking click consumes without opening context menu
        tracker.on_right_down(100, 100, true, true);
        assert_eq!(tracker.on_right_up(101, 100, 60), GestureOutcome::Braked);

        // Draw Right then Up => CloseTab
        tracker.on_right_down(100, 100, true, false);
        let u1 = tracker.on_move(140, 100, 10);
        assert_eq!(
            u1,
            MoveUpdate::HintChanged {
                path: "R".to_string(),
                action: Some(GestureAction::Forward),
            }
        );
        let u2 = tracker.on_move(140, 60, 20);
        assert_eq!(
            u2,
            MoveUpdate::HintChanged {
                path: "RU".to_string(),
                action: Some(GestureAction::CloseTab),
            }
        );
        assert_eq!(
            tracker.on_right_up(140, 60, 30),
            GestureOutcome::Execute(GestureAction::CloseTab)
        );
    }

    #[test]
    fn non_draw_window_forces_vertical_scroll_mode() {
        let mut tracker = GestureTracker::new(ScrollStyle::DragContent);
        tracker.on_right_down(200, 200, false, false);
        // Moving diagonally/vertically produces scroll steps instead of gesture hint
        let update = tracker.on_move(215, 160, 16);
        assert!(matches!(update, MoveUpdate::ScrollSteps(_)));
        assert!(!is_draw_gesture_supported_process("notepad.exe"));
        assert!(is_draw_gesture_supported_process("chrome.exe"));
        assert!(is_draw_gesture_supported_process("Safari"));
    }
}
