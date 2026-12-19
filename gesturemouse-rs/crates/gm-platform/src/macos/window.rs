use crate::{PlatformError, PlatformResult, WindowInfo, WindowManager, WindowRect};

#[derive(Debug, Default, Clone, Copy)]
pub struct MacWindowManager;

impl WindowManager for MacWindowManager {
    fn active_window_id(&self) -> PlatformResult<u64> {
        Err(PlatformError::Unsupported("macOS AXUIElement active_window_id"))
    }

    fn get_window_info(&self, _window_id: u64) -> PlatformResult<WindowInfo> {
        Err(PlatformError::Unsupported("macOS AXUIElement get_window_info"))
    }

    fn list_windows(&self) -> PlatformResult<Vec<WindowInfo>> {
        Ok(Vec::new())
    }

    fn set_window_rect(&self, _window_id: u64, _rect: WindowRect) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS AXUIElement set_window_rect"))
    }

    fn set_always_on_top(&self, _window_id: u64, _enabled: bool) -> PlatformResult<()> {
        Err(PlatformError::Unsupported(
            "macOS không hỗ trợ ghim nổi cửa sổ ứng dụng ngoài qua API công khai",
        ))
    }

    fn set_window_opacity(&self, _window_id: u64, _percent: u8) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS window opacity"))
    }

    fn set_click_through(&self, _window_id: u64, _enabled: bool) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS window click-through"))
    }

    fn minimize_window(&self, _window_id: u64) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS minimize_window"))
    }

    fn restore_window(&self, _window_id: u64) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS restore_window"))
    }

    fn focus_window(&self, _window_id: u64) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS focus_window"))
    }

    fn close_window(&self, _window_id: u64) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS close_window"))
    }

    fn hide_window(&self, _window_id: u64) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS hide_window"))
    }

    fn is_window_alive(&self, _window_id: u64) -> bool {
        false
    }
}
