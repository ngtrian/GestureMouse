#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum OverlayKind {
    GestureHint,
    Osd,
    AlwaysOnTopBorder,
    EyeCareTint,
    LockBanner,
}

pub trait OverlayController: Send + Sync {
    fn show(&self, kind: OverlayKind, text: &str);
    fn hide(&self, kind: OverlayKind);
    fn hide_all(&self);
}

#[derive(Debug, Default)]
pub struct NoopOverlay;

impl OverlayController for NoopOverlay {
    fn show(&self, _kind: OverlayKind, _text: &str) {}
    fn hide(&self, _kind: OverlayKind) {}
    fn hide_all(&self) {}
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn noop_overlay_accepts_all_lifecycle_calls() {
        let overlay = NoopOverlay;
        overlay.show(OverlayKind::GestureHint, "L");
        overlay.hide(OverlayKind::GestureHint);
        overlay.hide_all();
    }
}
