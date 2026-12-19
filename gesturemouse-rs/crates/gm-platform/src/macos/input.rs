use crate::input::HookCallback;
use crate::{InputHook, InputInjector, PlatformError, PlatformResult};

#[link(name = "ApplicationServices", kind = "framework")]
extern "C" {
    fn AXIsProcessTrusted() -> bool;
}

/// Kiểm tra tiến trình trên macOS đã được cấp quyền Accessibility chưa.
pub fn is_accessibility_trusted() -> bool {
    unsafe { AXIsProcessTrusted() }
}

pub struct MacInputHook {
    _callback: HookCallback,
    running: bool,
}

impl MacInputHook {
    pub fn new(callback: HookCallback) -> Self {
        Self {
            _callback: callback,
            running: false,
        }
    }
}

impl InputHook for MacInputHook {
    fn start(&mut self) -> PlatformResult<()> {
        if !is_accessibility_trusted() {
            return Err(PlatformError::PermissionDenied(
                "Cần cấp quyền Accessibility trong System Settings > Privacy & Security > Accessibility".to_string(),
            ));
        }
        self.running = true;
        Ok(())
    }

    fn stop(&mut self) -> PlatformResult<()> {
        self.running = false;
        Ok(())
    }
}

#[derive(Debug, Default, Clone, Copy)]
pub struct MacInputInjector;

impl InputInjector for MacInputInjector {
    fn scroll_vertical(&self, _delta: i32) -> PlatformResult<()> {
        if !is_accessibility_trusted() {
            return Err(PlatformError::PermissionDenied(
                "macOS Accessibility chưa được cấp quyền".to_string(),
            ));
        }
        Err(PlatformError::Unsupported("macOS CGEvent scroll"))
    }

    fn send_key_combo(&self, _combo: &str) -> PlatformResult<()> {
        if !is_accessibility_trusted() {
            return Err(PlatformError::PermissionDenied(
                "macOS Accessibility chưa được cấp quyền".to_string(),
            ));
        }
        Err(PlatformError::Unsupported("macOS CGEvent keyboard"))
    }
}
