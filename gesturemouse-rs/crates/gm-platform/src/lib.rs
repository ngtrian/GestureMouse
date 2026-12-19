pub mod input;

use thiserror::Error;

#[cfg(target_os = "windows")]
pub mod windows;

#[cfg(target_os = "macos")]
pub mod macos;

pub use input::{
    parse_key_combo_tokens, HookCallback, HookDecision, InputEvent, KeyComboTokens, Modifiers,
    MouseButtonKind, INJECTED_EXTRA_INFO,
};

#[derive(Debug, Error)]
pub enum PlatformError {
    #[error("chưa hỗ trợ trên nền tảng hiện tại: {0}")]
    Unsupported(&'static str),
    #[error("thiếu quyền hệ thống: {0}")]
    PermissionDenied(String),
    #[error("lỗi hệ điều hành: {0}")]
    OsError(String),
}

pub type PlatformResult<T> = Result<T, PlatformError>;

pub fn current_os() -> &'static str {
    if cfg!(target_os = "windows") {
        "windows"
    } else if cfg!(target_os = "macos") {
        "macos"
    } else {
        "other"
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct WindowRect {
    pub x: i32,
    pub y: i32,
    pub width: i32,
    pub height: i32,
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct WindowInfo {
    pub id: u64,
    pub title: String,
    pub process_name: String,
    pub class_name: String,
    pub rect: WindowRect,
    pub is_maximized: bool,
    pub is_fullscreen: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AudioDeviceInfo {
    pub id: String,
    pub name: String,
    pub is_default: bool,
}

pub trait InputHook: Send {
    fn start(&mut self) -> PlatformResult<()>;
    fn stop(&mut self) -> PlatformResult<()>;
}

pub trait InputInjector: Send + Sync {
    fn scroll_vertical(&self, delta: i32) -> PlatformResult<()>;
    fn send_key_combo(&self, combo: &str) -> PlatformResult<()>;
}

pub trait WindowManager: Send + Sync {
    fn active_window_id(&self) -> PlatformResult<u64>;
    fn get_window_info(&self, window_id: u64) -> PlatformResult<WindowInfo>;
    fn list_windows(&self) -> PlatformResult<Vec<WindowInfo>>;
    fn set_window_rect(&self, window_id: u64, rect: WindowRect) -> PlatformResult<()>;
    fn set_always_on_top(&self, window_id: u64, enabled: bool) -> PlatformResult<()>;
    fn set_window_opacity(&self, window_id: u64, percent: u8) -> PlatformResult<()>;
    fn set_click_through(&self, window_id: u64, enabled: bool) -> PlatformResult<()>;
    fn minimize_window(&self, window_id: u64) -> PlatformResult<()>;
    fn restore_window(&self, window_id: u64) -> PlatformResult<()>;
    fn focus_window(&self, window_id: u64) -> PlatformResult<()>;
    fn close_window(&self, window_id: u64) -> PlatformResult<()>;
    fn hide_window(&self, window_id: u64) -> PlatformResult<()>;
    fn is_window_alive(&self, window_id: u64) -> bool;
}

pub trait AudioController: Send + Sync {
    fn get_volume(&self) -> PlatformResult<u8>;
    fn set_volume(&self, percent: u8) -> PlatformResult<()>;
    fn step_volume(&self, delta_percent: i8) -> PlatformResult<u8> {
        let current = self.get_volume()? as i16;
        let next = (current + delta_percent as i16).clamp(0, 100) as u8;
        self.set_volume(next)?;
        Ok(next)
    }
    fn is_mic_muted(&self) -> PlatformResult<bool>;
    fn set_mic_muted(&self, muted: bool) -> PlatformResult<()>;
    fn list_output_devices(&self) -> PlatformResult<Vec<AudioDeviceInfo>>;
    fn list_input_devices(&self) -> PlatformResult<Vec<AudioDeviceInfo>>;
    fn set_default_output(&self, device_id: &str) -> PlatformResult<()>;
}

pub trait DisplayController: Send + Sync {
    fn get_brightness(&self) -> PlatformResult<u8>;
    fn set_brightness(&self, percent: u8) -> PlatformResult<()>;
    fn turn_screen_off(&self) -> PlatformResult<()>;
}

pub trait SystemPower: Send + Sync {
    fn idle_seconds(&self) -> PlatformResult<u64>;
    fn keep_awake(&self, enabled: bool) -> PlatformResult<()>;
}

pub trait Autostart: Send + Sync {
    fn is_enabled(&self) -> PlatformResult<bool>;
    fn set_enabled(&self, enabled: bool) -> PlatformResult<()>;
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn current_os_returns_non_empty_name() {
        let os = current_os();
        assert!(!os.is_empty());
        assert!(matches!(os, "windows" | "macos" | "other"));
    }

    #[test]
    fn platform_error_formats_in_vietnamese() {
        let err = PlatformError::PermissionDenied("Accessibility".to_string());
        assert!(err.to_string().contains("thiếu quyền hệ thống"));
    }
}
