use std::ffi::c_void;
use std::path::Path;

use windows::core::PWSTR;
use windows::Win32::Foundation::{CloseHandle, HWND, LPARAM, RECT, WPARAM};
use windows::Win32::System::Threading::{
    OpenProcess, QueryFullProcessImageNameW, PROCESS_NAME_WIN32, PROCESS_QUERY_LIMITED_INFORMATION,
};
use windows::Win32::UI::WindowsAndMessaging::{
    EnumWindows, GetClassNameW, GetForegroundWindow, GetWindowLongPtrW, GetWindowRect,
    GetWindowTextW, GetWindowThreadProcessId, IsWindow, IsWindowVisible, IsZoomed,
    PostMessageW, SetForegroundWindow, SetLayeredWindowAttributes, SetWindowLongPtrW, SetWindowPos,
    ShowWindow, GWL_EXSTYLE, HWND_NOTOPMOST, HWND_TOPMOST, LWA_ALPHA, SWP_NOACTIVATE, SWP_NOMOVE,
    SWP_NOSIZE, SWP_NOZORDER, SW_HIDE, SW_MINIMIZE, SW_RESTORE, WM_CLOSE, WS_EX_LAYERED,
    WS_EX_TRANSPARENT,
};
use windows::core::BOOL;

use crate::{PlatformError, PlatformResult, WindowInfo, WindowManager, WindowRect};

#[derive(Debug, Default, Clone, Copy)]
pub struct WinWindowManager;

fn hwnd_from_id(id: u64) -> HWND {
    HWND(id as usize as *mut c_void)
}

fn id_from_hwnd(hwnd: HWND) -> u64 {
    hwnd.0 as usize as u64
}

unsafe fn read_window_text(hwnd: HWND) -> String {
    let mut buf = [0u16; 512];
    let len = GetWindowTextW(hwnd, &mut buf);
    if len <= 0 {
        String::new()
    } else {
        String::from_utf16_lossy(&buf[..len as usize])
    }
}

unsafe fn read_class_name(hwnd: HWND) -> String {
    let mut buf = [0u16; 256];
    let len = GetClassNameW(hwnd, &mut buf);
    if len <= 0 {
        String::new()
    } else {
        String::from_utf16_lossy(&buf[..len as usize])
    }
}

unsafe fn read_process_name(hwnd: HWND) -> String {
    let mut pid = 0u32;
    GetWindowThreadProcessId(hwnd, Some(&mut pid));
    if pid == 0 {
        return String::new();
    }
    let Ok(handle) = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid) else {
        return String::new();
    };
    let mut buf = [0u16; 512];
    let mut len = buf.len() as u32;
    let ok = QueryFullProcessImageNameW(
        handle,
        PROCESS_NAME_WIN32,
        PWSTR(buf.as_mut_ptr()),
        &mut len,
    )
    .is_ok();
    let _ = CloseHandle(handle);
    if !ok || len == 0 {
        return String::new();
    }
    let full = String::from_utf16_lossy(&buf[..len as usize]);
    Path::new(&full)
        .file_name()
        .and_then(|s| s.to_str())
        .unwrap_or(&full)
        .to_string()
}

unsafe extern "system" fn enum_windows_proc(hwnd: HWND, lparam: LPARAM) -> BOOL {
    if !IsWindowVisible(hwnd).as_bool() {
        return BOOL(1);
    }
    let list = &mut *(lparam.0 as *mut Vec<WindowInfo>);
    let mut rect = RECT::default();
    if GetWindowRect(hwnd, &mut rect).is_ok() {
        let title = read_window_text(hwnd);
        if !title.is_empty() {
            list.push(WindowInfo {
                id: id_from_hwnd(hwnd),
                title,
                process_name: read_process_name(hwnd),
                class_name: read_class_name(hwnd),
                rect: WindowRect {
                    x: rect.left,
                    y: rect.top,
                    width: rect.right - rect.left,
                    height: rect.bottom - rect.top,
                },
                is_maximized: IsZoomed(hwnd).as_bool(),
                is_fullscreen: false,
            });
        }
    }
    BOOL(1)
}

impl WindowManager for WinWindowManager {
    fn active_window_id(&self) -> PlatformResult<u64> {
        let hwnd = unsafe { GetForegroundWindow() };
        if hwnd.0.is_null() {
            Err(PlatformError::OsError("không có cửa sổ đang active".to_string()))
        } else {
            Ok(id_from_hwnd(hwnd))
        }
    }

    fn get_window_info(&self, window_id: u64) -> PlatformResult<WindowInfo> {
        let hwnd = hwnd_from_id(window_id);
        unsafe {
            if !IsWindow(Some(hwnd)).as_bool() {
                return Err(PlatformError::OsError("cửa sổ không còn tồn tại".to_string()));
            }
            let mut rect = RECT::default();
            GetWindowRect(hwnd, &mut rect)
                .map_err(|e| PlatformError::OsError(format!("GetWindowRect thất bại: {e}")))?;
            Ok(WindowInfo {
                id: window_id,
                title: read_window_text(hwnd),
                process_name: read_process_name(hwnd),
                class_name: read_class_name(hwnd),
                rect: WindowRect {
                    x: rect.left,
                    y: rect.top,
                    width: rect.right - rect.left,
                    height: rect.bottom - rect.top,
                },
                is_maximized: IsZoomed(hwnd).as_bool(),
                is_fullscreen: false,
            })
        }
    }

    fn list_windows(&self) -> PlatformResult<Vec<WindowInfo>> {
        let mut list: Vec<WindowInfo> = Vec::new();
        unsafe {
            let _ = EnumWindows(
                Some(enum_windows_proc),
                LPARAM((&mut list as *mut Vec<WindowInfo>) as isize),
            );
        }
        Ok(list)
    }

    fn set_window_rect(&self, window_id: u64, rect: WindowRect) -> PlatformResult<()> {
        unsafe {
            SetWindowPos(
                hwnd_from_id(window_id),
                None,
                rect.x,
                rect.y,
                rect.width.max(1),
                rect.height.max(1),
                SWP_NOZORDER | SWP_NOACTIVATE,
            )
            .map_err(|e| PlatformError::OsError(format!("SetWindowPos thất bại: {e}")))
        }
    }

    fn set_always_on_top(&self, window_id: u64, enabled: bool) -> PlatformResult<()> {
        let z = if enabled {
            HWND_TOPMOST
        } else {
            HWND_NOTOPMOST
        };
        unsafe {
            SetWindowPos(
                hwnd_from_id(window_id),
                Some(z),
                0,
                0,
                0,
                0,
                SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE,
            )
            .map_err(|e| PlatformError::OsError(format!("ghim AlwaysOnTop thất bại: {e}")))
        }
    }

    fn set_window_opacity(&self, window_id: u64, percent: u8) -> PlatformResult<()> {
        let hwnd = hwnd_from_id(window_id);
        let alpha = ((percent.clamp(10, 100) as f32 / 100.0) * 255.0).round() as u8;
        unsafe {
            let ex = GetWindowLongPtrW(hwnd, GWL_EXSTYLE);
            SetWindowLongPtrW(hwnd, GWL_EXSTYLE, ex | (WS_EX_LAYERED.0 as isize));
            SetLayeredWindowAttributes(hwnd, windows::Win32::Foundation::COLORREF(0), alpha, LWA_ALPHA)
                .map_err(|e| PlatformError::OsError(format!("chỉnh độ mờ thất bại: {e}")))
        }
    }

    fn set_click_through(&self, window_id: u64, enabled: bool) -> PlatformResult<()> {
        let hwnd = hwnd_from_id(window_id);
        unsafe {
            let mut ex = GetWindowLongPtrW(hwnd, GWL_EXSTYLE);
            let mask = (WS_EX_LAYERED.0 | WS_EX_TRANSPARENT.0) as isize;
            if enabled {
                ex |= mask;
            } else {
                ex &= !(WS_EX_TRANSPARENT.0 as isize);
            }
            SetWindowLongPtrW(hwnd, GWL_EXSTYLE, ex);
            Ok(())
        }
    }

    fn minimize_window(&self, window_id: u64) -> PlatformResult<()> {
        unsafe {
            let _ = ShowWindow(hwnd_from_id(window_id), SW_MINIMIZE);
        }
        Ok(())
    }

    fn restore_window(&self, window_id: u64) -> PlatformResult<()> {
        unsafe {
            let hwnd = hwnd_from_id(window_id);
            let _ = ShowWindow(hwnd, SW_RESTORE);
            let _ = SetForegroundWindow(hwnd);
        }
        Ok(())
    }

    fn focus_window(&self, window_id: u64) -> PlatformResult<()> {
        unsafe {
            let _ = SetForegroundWindow(hwnd_from_id(window_id));
        }
        Ok(())
    }

    fn close_window(&self, window_id: u64) -> PlatformResult<()> {
        unsafe {
            PostMessageW(Some(hwnd_from_id(window_id)), WM_CLOSE, WPARAM(0), LPARAM(0))
                .map_err(|e| PlatformError::OsError(format!("đóng cửa sổ thất bại: {e}")))
        }
    }

    fn hide_window(&self, window_id: u64) -> PlatformResult<()> {
        unsafe {
            let _ = ShowWindow(hwnd_from_id(window_id), SW_HIDE);
        }
        Ok(())
    }

    fn is_window_alive(&self, window_id: u64) -> bool {
        unsafe { IsWindow(Some(hwnd_from_id(window_id))).as_bool() }
    }
}
