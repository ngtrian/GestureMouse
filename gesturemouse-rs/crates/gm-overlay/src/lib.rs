use std::collections::HashMap;

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum OverlayKind {
    GestureHint,
    Osd,
    AlwaysOnTopBorder,
    EyeCareTint,
    LockBanner,
}

#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct OverlayRect {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
}

/// Chuyển đổi tọa độ physical pixel sang logical pixel theo `scale_factor` DPI của màn hình.
pub fn logical_rect_from_physical(rect: OverlayRect, scale_factor: f64) -> OverlayRect {
    let scale = if scale_factor.is_finite() && scale_factor > 0.0 {
        scale_factor
    } else {
        1.0
    };
    OverlayRect {
        x: rect.x / scale,
        y: rect.y / scale,
        width: (rect.width / scale).max(0.0),
        height: (rect.height / scale).max(0.0),
    }
}

#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "camelCase")]
pub enum OverlayPayload {
    GestureHint {
        code: String,
        label: String,
    },
    Osd {
        icon: String,
        title: String,
        value: String,
        percent: Option<u8>,
        duration_ms: u64,
    },
    AlwaysOnTopBorder {
        rect: OverlayRect,
        color_hex: String,
        visible: bool,
    },
    EyeCareTint {
        opacity: f32,
    },
    LockBanner {
        title: String,
        message: String,
        remaining_secs: Option<u64>,
    },
    Hide {
        target: OverlayKind,
    },
}

impl OverlayPayload {
    pub fn overlay_kind(&self) -> OverlayKind {
        match self {
            OverlayPayload::GestureHint { .. } => OverlayKind::GestureHint,
            OverlayPayload::Osd { .. } => OverlayKind::Osd,
            OverlayPayload::AlwaysOnTopBorder { .. } => OverlayKind::AlwaysOnTopBorder,
            OverlayPayload::EyeCareTint { .. } => OverlayKind::EyeCareTint,
            OverlayPayload::LockBanner { .. } => OverlayKind::LockBanner,
            OverlayPayload::Hide { target } => *target,
        }
    }
}

pub trait OverlayController: Send + Sync {
    fn emit_payload(&self, payload: OverlayPayload);
    fn hide(&self, kind: OverlayKind);
    fn hide_all(&self);
}

#[derive(Debug, Default)]
pub struct NoopOverlay;

impl OverlayController for NoopOverlay {
    fn emit_payload(&self, _payload: OverlayPayload) {}
    fn hide(&self, _kind: OverlayKind) {}
    fn hide_all(&self) {}
}

#[derive(Debug, Clone)]
struct ActiveEntry {
    payload: OverlayPayload,
    expires_at_ms: Option<u64>,
}

/// Bộ quản lý trạng thái các lớp overlay và thời gian tự ẩn (timeout).
#[derive(Debug, Default)]
pub struct OverlayState {
    entries: HashMap<OverlayKind, ActiveEntry>,
}

impl OverlayState {
    pub fn set(&mut self, payload: OverlayPayload, now_ms: u64) {
        if let OverlayPayload::Hide { target } = payload {
            self.entries.remove(&target);
            return;
        }
        let kind = payload.overlay_kind();
        let expires_at_ms = match &payload {
            OverlayPayload::Osd { duration_ms, .. } if *duration_ms > 0 => {
                Some(now_ms.saturating_add(*duration_ms))
            }
            _ => None,
        };
        self.entries.insert(
            kind,
            ActiveEntry {
                payload,
                expires_at_ms,
            },
        );
    }

    pub fn get(&self, kind: OverlayKind) -> Option<&OverlayPayload> {
        self.entries.get(&kind).map(|entry| &entry.payload)
    }

    pub fn hide(&mut self, kind: OverlayKind) {
        self.entries.remove(&kind);
    }

    pub fn hide_all(&mut self) {
        self.entries.clear();
    }

    /// Trả về danh sách các overlay đã hết hạn tính tới `now_ms` và tự gỡ khỏi state.
    pub fn expire_due(&mut self, now_ms: u64) -> Vec<OverlayKind> {
        let expired: Vec<OverlayKind> = self
            .entries
            .iter()
            .filter_map(|(k, v)| match v.expires_at_ms {
                Some(deadline) if now_ms >= deadline => Some(*k),
                _ => None,
            })
            .collect();
        for kind in &expired {
            self.entries.remove(kind);
        }
        expired
    }

    pub fn active_count(&self) -> usize {
        self.entries.len()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn noop_overlay_accepts_all_lifecycle_calls() {
        let overlay = NoopOverlay;
        overlay.emit_payload(OverlayPayload::GestureHint {
            code: "L".to_string(),
            label: "Quay lại".to_string(),
        });
        overlay.hide(OverlayKind::GestureHint);
        overlay.hide_all();
    }

    #[test]
    fn converts_physical_rect_to_logical_dpi() {
        let physical = OverlayRect {
            x: 300.0,
            y: 150.0,
            width: 1200.0,
            height: 900.0,
        };
        let logical = logical_rect_from_physical(physical, 1.5);
        assert_eq!(logical.x, 200.0);
        assert_eq!(logical.y, 100.0);
        assert_eq!(logical.width, 800.0);
        assert_eq!(logical.height, 600.0);

        let safe = logical_rect_from_physical(physical, 0.0);
        assert_eq!(safe.width, 1200.0);
    }

    #[test]
    fn overlay_state_expires_osd_on_deadline() {
        let mut state = OverlayState::default();
        state.set(
            OverlayPayload::Osd {
                icon: "vol".to_string(),
                title: "Âm lượng".to_string(),
                value: "75%".to_string(),
                percent: Some(75),
                duration_ms: 1500,
            },
            1000,
        );
        state.set(
            OverlayPayload::LockBanner {
                title: "Locked".to_string(),
                message: "Type unlock".to_string(),
                remaining_secs: Some(60),
            },
            1000,
        );
        assert_eq!(state.active_count(), 2);
        assert!(state.expire_due(2000).is_empty());

        let expired = state.expire_due(2500);
        assert_eq!(expired, vec![OverlayKind::Osd]);
        assert_eq!(state.active_count(), 1);
        assert!(state.get(OverlayKind::LockBanner).is_some());
    }
}
