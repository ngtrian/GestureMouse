use gm_overlay::{OverlayKind, OverlayPayload};
use tauri::{AppHandle, Emitter, Manager, WebviewUrl, WebviewWindowBuilder};

pub const OVERLAY_LABEL: &str = "overlay";

/// Khởi tạo cửa sổ overlay trong suốt, không chiếm focus và click-through.
pub fn ensure_overlay_window(app: &AppHandle) -> tauri::Result<()> {
    if app.get_webview_window(OVERLAY_LABEL).is_some() {
        return Ok(());
    }
    let window = WebviewWindowBuilder::new(
        app,
        OVERLAY_LABEL,
        WebviewUrl::App("overlay.html".into()),
    )
    .title("GestureMouse Overlay")
    .decorations(false)
    .transparent(true)
    .always_on_top(true)
    .skip_taskbar(true)
    .focused(false)
    .resizable(false)
    .visible(false)
    .build()?;

    let _ = window.set_ignore_cursor_events(true);
    Ok(())
}

pub fn emit_overlay(app: &AppHandle, payload: &OverlayPayload) {
    let _ = app.emit_to(OVERLAY_LABEL, "overlay-update", payload);
}

pub fn hide_overlay(app: &AppHandle, target: OverlayKind) {
    emit_overlay(app, &OverlayPayload::Hide { target });
}
