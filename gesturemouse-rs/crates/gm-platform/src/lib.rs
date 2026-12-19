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
    fn set_always_on_top(&self, window_id: u64, enabled: bool) -> PlatformResult<()>;
    fn minimize_window(&self, window_id: u64) -> PlatformResult<()>;
    fn restore_window(&self, window_id: u64) -> PlatformResult<()>;
}

pub trait AudioController: Send + Sync {
    fn get_volume(&self) -> PlatformResult<u8>;
    fn set_volume(&self, percent: u8) -> PlatformResult<()>;
    fn is_mic_muted(&self) -> PlatformResult<bool>;
    fn set_mic_muted(&self, muted: bool) -> PlatformResult<()>;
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
