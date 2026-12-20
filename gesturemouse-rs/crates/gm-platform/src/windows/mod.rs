pub mod audio;
pub mod display;
pub mod input;
pub mod window;

use std::ffi::c_void;
use std::path::Path;

use windows::core::{w, PCWSTR};
use windows::Win32::Foundation::{CloseHandle, HANDLE};
use windows::Win32::Security::{
    GetTokenInformation, TokenElevation, TokenUIAccess, TOKEN_ELEVATION, TOKEN_QUERY,
};
use windows::Win32::System::Registry::{
    RegCloseKey, RegDeleteValueW, RegOpenKeyExW, RegQueryValueExW, RegSetValueExW, HKEY,
    HKEY_CURRENT_USER, KEY_READ, KEY_WRITE, REG_SZ,
};
use windows::Win32::System::Threading::{GetCurrentProcess, OpenProcessToken};

use crate::{Autostart, PlatformError, PlatformResult};

pub use audio::WinAudioController;
pub use display::{WinDisplayController, WinSystemPower};
pub use input::{current_modifiers, WinInputHook, WinInputInjector};
pub use window::WinWindowManager;

const RUN_KEY_PATH: PCWSTR = w!("Software\\Microsoft\\Windows\\CurrentVersion\\Run");
const RUN_VALUE_NAME: PCWSTR = w!("GestureMouse");

/// Trả về trạng thái quyền hiện tại của tiến trình trên Windows (`"admin"`, `"uiaccess"`, hoặc `"standard"`).
pub fn privilege_level() -> &'static str {
    unsafe {
        let mut token = HANDLE::default();
        if OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &mut token).is_err() {
            return "standard";
        }
        let mut ret_len = 0u32;
        let mut elevation = TOKEN_ELEVATION::default();
        let is_admin = GetTokenInformation(
            token,
            TokenElevation,
            Some((&mut elevation as *mut TOKEN_ELEVATION).cast::<c_void>()),
            std::mem::size_of::<TOKEN_ELEVATION>() as u32,
            &mut ret_len,
        )
        .is_ok()
            && elevation.TokenIsElevated != 0;

        if is_admin {
            let _ = CloseHandle(token);
            return "admin";
        }

        let mut ui_access = 0u32;
        let has_uia = GetTokenInformation(
            token,
            TokenUIAccess,
            Some((&mut ui_access as *mut u32).cast::<c_void>()),
            std::mem::size_of::<u32>() as u32,
            &mut ret_len,
        )
        .is_ok()
            && ui_access != 0;

        let _ = CloseHandle(token);
        if has_uia {
            "uiaccess"
        } else {
            "standard"
        }
    }
}

pub struct WinAutostart {
    exe_path: String,
}

impl WinAutostart {
    pub fn for_current_exe() -> Self {
        let exe_path = std::env::current_exe()
            .ok()
            .map(|p| format!("\"{}\"", p.display()))
            .unwrap_or_default();
        Self { exe_path }
    }

    pub fn with_exe_path(path: &Path) -> Self {
        Self {
            exe_path: format!("\"{}\"", path.display()),
        }
    }
}

impl Autostart for WinAutostart {
    fn is_enabled(&self) -> PlatformResult<bool> {
        unsafe {
            let mut hkey = HKEY::default();
            if RegOpenKeyExW(HKEY_CURRENT_USER, RUN_KEY_PATH, Some(0), KEY_READ, &mut hkey)
                .is_err()
            {
                return Ok(false);
            }
            let mut size = 0u32;
            let status = RegQueryValueExW(hkey, RUN_VALUE_NAME, None, None, None, Some(&mut size));
            let _ = RegCloseKey(hkey);
            Ok(status.is_ok() && size > 0)
        }
    }

    fn set_enabled(&self, enabled: bool) -> PlatformResult<()> {
        unsafe {
            let mut hkey = HKEY::default();
            RegOpenKeyExW(HKEY_CURRENT_USER, RUN_KEY_PATH, Some(0), KEY_WRITE, &mut hkey)
                .ok()
                .map_err(|e| PlatformError::OsError(format!("mở Registry Run thất bại: {e}")))?;

            let res = if enabled {
                let wide: Vec<u16> = self
                    .exe_path
                    .encode_utf16()
                    .chain(std::iter::once(0))
                    .collect();
                let bytes = std::slice::from_raw_parts(wide.as_ptr().cast::<u8>(), wide.len() * 2);
                RegSetValueExW(hkey, RUN_VALUE_NAME, Some(0), REG_SZ, Some(bytes))
                    .ok()
                    .map_err(|e| PlatformError::OsError(format!("ghi Registry Run thất bại: {e}")))
            } else {
                let _ = RegDeleteValueW(hkey, RUN_VALUE_NAME);
                Ok(())
            };
            let _ = RegCloseKey(hkey);
            res
        }
    }
}
