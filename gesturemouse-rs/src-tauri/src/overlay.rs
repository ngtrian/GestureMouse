use gm_overlay::{OverlayKind, OverlayPayload};
use tauri::{AppHandle, Emitter, Manager, PhysicalPosition, PhysicalSize, WebviewUrl, WebviewWindowBuilder};

pub const OVERLAY_LABEL: &str = "overlay";

/// Khởi tạo cửa sổ overlay trong suốt, không chiếm focus, click-through phủ màn hình chính.
pub fn ensure_overlay_window(app: &AppHandle) -> tauri::Result<()> {
    if let Some(win) = app.get_webview_window(OVERLAY_LABEL) {
        let _ = win.set_ignore_cursor_events(true);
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

    if let Ok(Some(monitor)) = window.primary_monitor() {
        let pos = monitor.position();
        let size = monitor.size();
        let _ = window.set_position(PhysicalPosition::new(pos.x, pos.y));
        let _ = window.set_size(PhysicalSize::new(size.width, size.height));
    }
    let _ = window.set_ignore_cursor_events(true);
    Ok(())
}

pub fn emit_overlay(app: &AppHandle, payload: &OverlayPayload) {
    if !matches!(payload, OverlayPayload::Hide { .. }) {
        if let Some(win) = app.get_webview_window(OVERLAY_LABEL) {
            if let Ok(Some(monitor)) = win.primary_monitor() {
                let pos = monitor.position();
                let size = monitor.size();
                let _ = win.set_position(PhysicalPosition::new(pos.x, pos.y));
                let _ = win.set_size(PhysicalSize::new(size.width, size.height));
            }
            let _ = win.set_ignore_cursor_events(true);
            let _ = win.show();
        }
    }
    let _ = app.emit_to(OVERLAY_LABEL, "overlay-update", payload);
}

pub fn hide_overlay(app: &AppHandle, target: OverlayKind) {
    emit_overlay(app, &OverlayPayload::Hide { target });
}
