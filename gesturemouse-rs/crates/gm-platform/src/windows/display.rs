use std::sync::atomic::{AtomicU8, Ordering};
use std::thread;
use std::time::Duration;

use windows::Win32::Foundation::{LPARAM, WPARAM};
use windows::Win32::System::Power::{
    SetThreadExecutionState, ES_CONTINUOUS, ES_DISPLAY_REQUIRED, ES_SYSTEM_REQUIRED,
};
use windows::Win32::System::SystemInformation::GetTickCount64;
use windows::Win32::UI::Input::KeyboardAndMouse::{GetLastInputInfo, LASTINPUTINFO};
use windows::Win32::UI::WindowsAndMessaging::{
    SendMessageTimeoutW, HWND_BROADCAST, SC_MONITORPOWER, SMTO_ABORTIFHUNG, WM_SYSCOMMAND,
};

use crate::{DisplayController, PlatformResult, SystemPower};

static SOFTWARE_BRIGHTNESS: AtomicU8 = AtomicU8::new(100);

#[derive(Debug, Default, Clone, Copy)]
pub struct WinDisplayController;

impl DisplayController for WinDisplayController {
    fn get_brightness(&self) -> PlatformResult<u8> {
        // Fallback trạng thái phần mềm an toàn khi màn hình rời không hỗ trợ DDC/CI
        Ok(SOFTWARE_BRIGHTNESS.load(Ordering::Relaxed))
    }

    fn set_brightness(&self, percent: u8) -> PlatformResult<()> {
        SOFTWARE_BRIGHTNESS.store(percent.min(100), Ordering::Relaxed);
        Ok(())
    }

    fn turn_screen_off(&self) -> PlatformResult<()> {
        // Trễ 350ms trên luồng nền để tránh nhấc chuột/phím bật lại màn hình tức thì
        thread::Builder::new()
            .name("gm-screen-off".to_string())
            .spawn(|| {
                thread::sleep(Duration::from_millis(350));
                unsafe {
                    let _ = SendMessageTimeoutW(
                        HWND_BROADCAST,
                        WM_SYSCOMMAND,
                        WPARAM(SC_MONITORPOWER as usize),
                        LPARAM(2),
                        SMTO_ABORTIFHUNG,
                        1000,
                        None,
                    );
                }
            })
            .ok();
        Ok(())
    }
}

#[derive(Debug, Default, Clone, Copy)]
pub struct WinSystemPower;

impl SystemPower for WinSystemPower {
    fn idle_seconds(&self) -> PlatformResult<u64> {
        unsafe {
            let mut info = LASTINPUTINFO {
                cbSize: std::mem::size_of::<LASTINPUTINFO>() as u32,
                dwTime: 0,
            };
            if GetLastInputInfo(&mut info).as_bool() {
                let now_ms = GetTickCount64();
                let last_ms = info.dwTime as u64;
                let elapsed_ms = now_ms.wrapping_sub(last_ms);
                Ok((elapsed_ms / 1000).min(86_400 * 30))
            } else {
                Ok(0)
            }
        }
    }

    fn keep_awake(&self, enabled: bool) -> PlatformResult<()> {
        unsafe {
            if enabled {
                SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED);
            } else {
                SetThreadExecutionState(ES_CONTINUOUS);
            }
        }
        Ok(())
    }
}
