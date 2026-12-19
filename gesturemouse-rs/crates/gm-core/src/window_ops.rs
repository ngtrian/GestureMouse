use std::collections::VecDeque;

use serde::{Deserialize, Serialize};

pub const MIN_WINDOW_WIDTH: i32 = 160;
pub const MIN_WINDOW_HEIGHT: i32 = 100;
pub const MOVE_RESIZE_THROTTLE_MS: u64 = 8;
pub const MINIMIZE_STACK_LIMIT: usize = 64;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Rect {
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ResizeZone {
    Move,
    TopLeft,
    Top,
    TopRight,
    Left,
    Right,
    BottomLeft,
    Bottom,
    BottomRight,
}

/// Xác định vùng kéo 3x3 trên cửa sổ cho thao tác Move & Resize.
pub fn detect_resize_zone(rect: Rect, cursor_x: i32, cursor_y: i32, is_move_button: bool) -> ResizeZone {
    if is_move_button {
        return ResizeZone::Move;
    }
    let rel_x = (cursor_x - rect.x).clamp(0, rect.width.max(1));
    let rel_y = (cursor_y - rect.y).clamp(0, rect.height.max(1));
    let third_w = (rect.width / 3).max(1);
    let third_h = (rect.height / 3).max(1);

    let col = if rel_x < third_w {
        0
    } else if rel_x > third_w * 2 {
        2
    } else {
        1
    };
    let row = if rel_y < third_h {
        0
    } else if rel_y > third_h * 2 {
        2
    } else {
        1
    };

    match (row, col) {
        (0, 0) => ResizeZone::TopLeft,
        (0, 1) => ResizeZone::Top,
        (0, 2) => ResizeZone::TopRight,
        (1, 0) => ResizeZone::Left,
        (1, 2) => ResizeZone::Right,
        (2, 0) => ResizeZone::BottomLeft,
        (2, 1) => ResizeZone::Bottom,
        (2, 2) => ResizeZone::BottomRight,
        _ => ResizeZone::Move,
    }
}

#[derive(Debug, Clone)]
pub struct MoveResizeSession {
    pub window_id: u64,
    pub zone: ResizeZone,
    start_rect: Rect,
    start_x: i32,
    start_y: i32,
    last_emit_ms: u64,
}

impl MoveResizeSession {
    pub fn begin(
        window_id: u64,
        rect: Rect,
        cursor: (i32, i32),
        is_move_button: bool,
        game_mode_enabled: bool,
        is_fullscreen_active: bool,
        now_ms: u64,
    ) -> Option<Self> {
        if game_mode_enabled && is_fullscreen_active {
            return None;
        }
        Some(Self {
            window_id,
            zone: detect_resize_zone(rect, cursor.0, cursor.1, is_move_button),
            start_rect: rect,
            start_x: cursor.0,
            start_y: cursor.1,
            last_emit_ms: now_ms,
        })
    }

    /// Tính toán `Rect` mới kèm throttle 8ms (~120Hz) để không làm nghẽn Win32/macOS AX.
    pub fn update(&mut self, cursor_x: i32, cursor_y: i32, now_ms: u64) -> Option<Rect> {
        if now_ms.saturating_sub(self.last_emit_ms) < MOVE_RESIZE_THROTTLE_MS {
            return None;
        }
        self.last_emit_ms = now_ms;
        let dx = cursor_x - self.start_x;
        let dy = cursor_y - self.start_y;
        Some(compute_rect(self.start_rect, self.zone, dx, dy))
    }
}

pub fn compute_rect(start: Rect, zone: ResizeZone, dx: i32, dy: i32) -> Rect {
    let mut x = start.x;
    let mut y = start.y;
    let mut w = start.width;
    let mut h = start.height;

    match zone {
        ResizeZone::Move => {
            x += dx;
            y += dy;
        }
        ResizeZone::Left | ResizeZone::TopLeft | ResizeZone::BottomLeft => {
            let max_dx = (w - MIN_WINDOW_WIDTH).max(0);
            let clamped = dx.min(max_dx);
            x += clamped;
            w -= clamped;
        }
        _ => {}
    }

    if matches!(
        zone,
        ResizeZone::Right | ResizeZone::TopRight | ResizeZone::BottomRight
    ) {
        w = (w + dx).max(MIN_WINDOW_WIDTH);
    }

    if matches!(
        zone,
        ResizeZone::Top | ResizeZone::TopLeft | ResizeZone::TopRight
    ) {
        let max_dy = (h - MIN_WINDOW_HEIGHT).max(0);
        let clamped = dy.min(max_dy);
        y += clamped;
        h -= clamped;
    }

    if matches!(
        zone,
        ResizeZone::Bottom | ResizeZone::BottomLeft | ResizeZone::BottomRight
    ) {
        h = (h + dy).max(MIN_WINDOW_HEIGHT);
    }

    Rect {
        x,
        y,
        width: w,
        height: h,
    }
}

/// Ngăn xếp LIFO theo dõi các cửa sổ đã thu nhỏ để phục hồi theo đúng thứ tự ngược lại.
#[derive(Debug, Default, Clone)]
pub struct MinimizeStack {
    stack: VecDeque<u64>,
}

impl MinimizeStack {
    pub fn push(&mut self, window_id: u64) {
        self.stack.retain(|&id| id != window_id);
        if self.stack.len() >= MINIMIZE_STACK_LIMIT {
            self.stack.pop_front();
        }
        self.stack.push_back(window_id);
    }

    /// Lấy cửa sổ gần nhất còn tồn tại (tự bỏ qua cửa sổ đã bị đóng).
    pub fn pop_alive<F>(&mut self, mut is_alive: F) -> Option<u64>
    where
        F: FnMut(u64) -> bool,
    {
        while let Some(id) = self.stack.pop_back() {
            if is_alive(id) {
                return Some(id);
            }
        }
        None
    }

    pub fn len(&self) -> usize {
        self.stack.len()
    }

    pub fn is_empty(&self) -> bool {
        self.stack.is_empty()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn computes_all_move_and_resize_zones_with_min_bounds() {
        let base = Rect {
            x: 100,
            y: 100,
            width: 300,
            height: 300,
        };
        assert_eq!(detect_resize_zone(base, 110, 110, false), ResizeZone::TopLeft);
        assert_eq!(detect_resize_zone(base, 250, 110, false), ResizeZone::Top);
        assert_eq!(detect_resize_zone(base, 390, 110, false), ResizeZone::TopRight);
        assert_eq!(detect_resize_zone(base, 110, 250, false), ResizeZone::Left);
        assert_eq!(detect_resize_zone(base, 250, 250, false), ResizeZone::Move);
        assert_eq!(detect_resize_zone(base, 390, 250, false), ResizeZone::Right);
        assert_eq!(detect_resize_zone(base, 110, 390, false), ResizeZone::BottomLeft);
        assert_eq!(detect_resize_zone(base, 250, 390, false), ResizeZone::Bottom);
        assert_eq!(detect_resize_zone(base, 390, 390, false), ResizeZone::BottomRight);

        let moved = compute_rect(base, ResizeZone::Move, 20, -10);
        assert_eq!(moved, Rect { x: 120, y: 90, width: 300, height: 300 });

        let shrunk = compute_rect(base, ResizeZone::TopLeft, 500, 500);
        assert_eq!(shrunk.width, MIN_WINDOW_WIDTH);
        assert_eq!(shrunk.height, MIN_WINDOW_HEIGHT);
        assert_eq!(shrunk.x, 100 + (300 - MIN_WINDOW_WIDTH));
        assert_eq!(shrunk.y, 100 + (300 - MIN_WINDOW_HEIGHT));
    }

    #[test]
    fn move_resize_session_respects_game_mode_and_throttle() {
        let base = Rect { x: 0, y: 0, width: 400, height: 300 };
        assert!(MoveResizeSession::begin(1, base, (50, 50), true, true, true, 0).is_none());

        let mut session =
            MoveResizeSession::begin(1, base, (50, 50), true, true, false, 100).unwrap();
        assert!(session.update(80, 90, 104).is_none());
        let next = session.update(80, 90, 110).expect("after throttle");
        assert_eq!(next.x, 30);
        assert_eq!(next.y, 40);
    }

    #[test]
    fn minimize_stack_is_lifo_and_skips_closed_windows() {
        let mut stack = MinimizeStack::default();
        stack.push(1);
        stack.push(2);
        stack.push(3);
        stack.push(1); // Đẩy lại lên đỉnh

        // Cửa sổ 1 còn sống, 3 đã đóng, 2 còn sống
        assert_eq!(stack.pop_alive(|id| id != 3), Some(1));
        assert_eq!(stack.pop_alive(|id| id != 3), Some(2));
        assert_eq!(stack.pop_alive(|_| true), None);
        assert!(stack.is_empty());
    }
}
