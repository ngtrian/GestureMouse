use std::sync::{
    atomic::{AtomicBool, AtomicU32, Ordering},
    Arc, Mutex, OnceLock,
};
use std::thread::{self, JoinHandle};

use windows::Win32::Foundation::{LPARAM, LRESULT, WPARAM};
use windows::Win32::System::Threading::GetCurrentThreadId;
use windows::Win32::UI::Input::KeyboardAndMouse::{
    SendInput, INPUT, INPUT_0, INPUT_KEYBOARD, INPUT_MOUSE, KEYBDINPUT, KEYEVENTF_KEYUP,
    MOUSEEVENTF_RIGHTDOWN, MOUSEEVENTF_RIGHTUP, MOUSEEVENTF_WHEEL, MOUSEINPUT, VIRTUAL_KEY,
    VK_CONTROL, VK_DELETE, VK_DOWN, VK_ESCAPE, VK_LCONTROL, VK_LEFT, VK_LMENU, VK_LSHIFT, VK_LWIN,
    VK_MENU, VK_NEXT, VK_PRIOR, VK_RCONTROL, VK_RETURN, VK_RIGHT, VK_RMENU, VK_RSHIFT, VK_RWIN,
    VK_SHIFT, VK_SPACE, VK_TAB, VK_UP,
};
use windows::Win32::UI::WindowsAndMessaging::{
    CallNextHookEx, DispatchMessageW, GetMessageW, PostThreadMessageW, SetWindowsHookExW,
    TranslateMessage, UnhookWindowsHookEx, HHOOK, KBDLLHOOKSTRUCT, LLMHF_INJECTED, MSG,
    MSLLHOOKSTRUCT, WH_KEYBOARD_LL, WH_MOUSE_LL, WM_KEYDOWN, WM_KEYUP, WM_LBUTTONDOWN,
    WM_LBUTTONUP, WM_MBUTTONDOWN, WM_MBUTTONUP, WM_MOUSEMOVE, WM_MOUSEWHEEL, WM_QUIT,
    WM_RBUTTONDOWN, WM_RBUTTONUP, WM_SYSKEYDOWN, WM_SYSKEYUP, WM_XBUTTONDOWN, WM_XBUTTONUP,
};

use crate::input::{
    parse_key_combo_tokens, HookCallback, HookDecision, InputEvent, Modifiers, MouseButtonKind,
    INJECTED_EXTRA_INFO,
};
use crate::{InputHook, InputInjector, PlatformError, PlatformResult};

static ACTIVE_CALLBACK: OnceLock<Mutex<Option<HookCallback>>> = OnceLock::new();
static CTRL_DOWN: AtomicBool = AtomicBool::new(false);
static ALT_DOWN: AtomicBool = AtomicBool::new(false);
static SHIFT_DOWN: AtomicBool = AtomicBool::new(false);
static META_DOWN: AtomicBool = AtomicBool::new(false);

pub fn current_modifiers() -> Modifiers {
    Modifiers {
        ctrl: CTRL_DOWN.load(Ordering::Relaxed),
        alt: ALT_DOWN.load(Ordering::Relaxed),
        shift: SHIFT_DOWN.load(Ordering::Relaxed),
        meta: META_DOWN.load(Ordering::Relaxed),
    }
}

fn update_modifier_state(vk: u32, down: bool) {
    let key = VIRTUAL_KEY(vk as u16);
    if matches!(key, VK_CONTROL | VK_LCONTROL | VK_RCONTROL) {
        CTRL_DOWN.store(down, Ordering::Relaxed);
    } else if matches!(key, VK_MENU | VK_LMENU | VK_RMENU) {
        ALT_DOWN.store(down, Ordering::Relaxed);
    } else if matches!(key, VK_SHIFT | VK_LSHIFT | VK_RSHIFT) {
        SHIFT_DOWN.store(down, Ordering::Relaxed);
    } else if matches!(key, VK_LWIN | VK_RWIN) {
        META_DOWN.store(down, Ordering::Relaxed);
    }
}

fn callback_slot() -> &'static Mutex<Option<HookCallback>> {
    ACTIVE_CALLBACK.get_or_init(|| Mutex::new(None))
}

fn dispatch_event(event: InputEvent) -> HookDecision {
    let cb = callback_slot()
        .lock()
        .ok()
        .and_then(|guard| guard.clone());
    match cb {
        Some(f) => f(event),
        None => HookDecision::Pass,
    }
}

unsafe extern "system" fn mouse_hook_proc(code: i32, wparam: WPARAM, lparam: LPARAM) -> LRESULT {
    if code >= 0 && lparam.0 != 0 {
        let info = &*(lparam.0 as *const MSLLHOOKSTRUCT);
        let is_self_injected =
            info.dwExtraInfo == INJECTED_EXTRA_INFO || (info.flags & LLMHF_INJECTED) != 0;
        if !is_self_injected {
            let msg = wparam.0 as u32;
            let event = match msg {
                WM_MOUSEMOVE => Some(InputEvent::MouseMove {
                    x: info.pt.x,
                    y: info.pt.y,
                }),
                WM_LBUTTONDOWN => Some(InputEvent::MouseButton {
                    button: MouseButtonKind::Left,
                    down: true,
                    x: info.pt.x,
                    y: info.pt.y,
                }),
                WM_LBUTTONUP => Some(InputEvent::MouseButton {
                    button: MouseButtonKind::Left,
                    down: false,
                    x: info.pt.x,
                    y: info.pt.y,
                }),
                WM_RBUTTONDOWN => Some(InputEvent::MouseButton {
                    button: MouseButtonKind::Right,
                    down: true,
                    x: info.pt.x,
                    y: info.pt.y,
                }),
                WM_RBUTTONUP => Some(InputEvent::MouseButton {
                    button: MouseButtonKind::Right,
                    down: false,
                    x: info.pt.x,
                    y: info.pt.y,
                }),
                WM_MBUTTONDOWN => Some(InputEvent::MouseButton {
                    button: MouseButtonKind::Middle,
                    down: true,
                    x: info.pt.x,
                    y: info.pt.y,
                }),
                WM_MBUTTONUP => Some(InputEvent::MouseButton {
                    button: MouseButtonKind::Middle,
                    down: false,
                    x: info.pt.x,
                    y: info.pt.y,
                }),
                WM_XBUTTONDOWN | WM_XBUTTONUP => {
                    let hi = ((info.mouseData >> 16) & 0xFFFF) as u16;
                    let button = if hi == 1 {
                        MouseButtonKind::X1
                    } else {
                        MouseButtonKind::X2
                    };
                    Some(InputEvent::MouseButton {
                        button,
                        down: msg == WM_XBUTTONDOWN,
                        x: info.pt.x,
                        y: info.pt.y,
                    })
                }
                WM_MOUSEWHEEL => {
                    let delta = ((info.mouseData >> 16) & 0xFFFF) as i16 as i32;
                    Some(InputEvent::MouseWheel {
                        delta,
                        x: info.pt.x,
                        y: info.pt.y,
                    })
                }
                _ => None,
            };

            if let Some(ev) = event {
                if dispatch_event(ev) == HookDecision::Consume {
                    return LRESULT(1);
                }
            }
        }
    }
    CallNextHookEx(None::<HHOOK>, code, wparam, lparam)
}

unsafe extern "system" fn keyboard_hook_proc(code: i32, wparam: WPARAM, lparam: LPARAM) -> LRESULT {
    if code >= 0 && lparam.0 != 0 {
        let info = &*(lparam.0 as *const KBDLLHOOKSTRUCT);
        if info.dwExtraInfo != INJECTED_EXTRA_INFO {
            let msg = wparam.0 as u32;
            let down = matches!(msg, WM_KEYDOWN | WM_SYSKEYDOWN);
            let up = matches!(msg, WM_KEYUP | WM_SYSKEYUP);
            if down || up {
                update_modifier_state(info.vkCode, down);
                let ev = InputEvent::Key {
                    vk: info.vkCode,
                    down,
                    modifiers: current_modifiers(),
                };
                if dispatch_event(ev) == HookDecision::Consume {
                    return LRESULT(1);
                }
            }
        }
    }
    CallNextHookEx(None::<HHOOK>, code, wparam, lparam)
}

pub struct WinInputHook {
    callback: HookCallback,
    thread_id: Arc<AtomicU32>,
    worker: Option<JoinHandle<()>>,
}

impl WinInputHook {
    pub fn new(callback: HookCallback) -> Self {
        Self {
            callback,
            thread_id: Arc::new(AtomicU32::new(0)),
            worker: None,
        }
    }
}

impl InputHook for WinInputHook {
    fn start(&mut self) -> PlatformResult<()> {
        if self.worker.is_some() {
            return Ok(());
        }
        if let Ok(mut guard) = callback_slot().lock() {
            *guard = Some(Arc::clone(&self.callback));
        }

        let tid_slot = Arc::clone(&self.thread_id);
        let handle = thread::Builder::new()
            .name("gm-win-input-hook".to_string())
            .spawn(move || unsafe {
                let tid = GetCurrentThreadId();
                tid_slot.store(tid, Ordering::Release);

                let mouse_hook = SetWindowsHookExW(WH_MOUSE_LL, Some(mouse_hook_proc), None, 0);
                let kb_hook = SetWindowsHookExW(WH_KEYBOARD_LL, Some(keyboard_hook_proc), None, 0);

                let mut msg = MSG::default();
                while GetMessageW(&mut msg, None, 0, 0).into() {
                    let _ = TranslateMessage(&msg);
                    DispatchMessageW(&msg);
                }

                if let Ok(h) = mouse_hook {
                    let _ = UnhookWindowsHookEx(h);
                }
                if let Ok(h) = kb_hook {
                    let _ = UnhookWindowsHookEx(h);
                }
            })
            .map_err(|e| PlatformError::OsError(format!("không tạo được luồng hook: {e}")))?;

        self.worker = Some(handle);
        Ok(())
    }

    fn stop(&mut self) -> PlatformResult<()> {
        let tid = self.thread_id.swap(0, Ordering::AcqRel);
        if tid != 0 {
            unsafe {
                let _ = PostThreadMessageW(tid, WM_QUIT, WPARAM(0), LPARAM(0));
            }
        }
        if let Some(worker) = self.worker.take() {
            let _ = worker.join();
        }
        if let Ok(mut guard) = callback_slot().lock() {
            *guard = None;
        }
        Ok(())
    }
}

impl Drop for WinInputHook {
    fn drop(&mut self) {
        let _ = self.stop();
    }
}

#[derive(Debug, Default, Clone, Copy)]
pub struct WinInputInjector;

impl WinInputInjector {
    pub fn click_right(&self) -> PlatformResult<()> {
        let inputs = [
            INPUT {
                r#type: INPUT_MOUSE,
                Anonymous: INPUT_0 {
                    mi: MOUSEINPUT {
                        dx: 0,
                        dy: 0,
                        mouseData: 0,
                        dwFlags: MOUSEEVENTF_RIGHTDOWN,
                        time: 0,
                        dwExtraInfo: INJECTED_EXTRA_INFO,
                    },
                },
            },
            INPUT {
                r#type: INPUT_MOUSE,
                Anonymous: INPUT_0 {
                    mi: MOUSEINPUT {
                        dx: 0,
                        dy: 0,
                        mouseData: 0,
                        dwFlags: MOUSEEVENTF_RIGHTUP,
                        time: 0,
                        dwExtraInfo: INJECTED_EXTRA_INFO,
                    },
                },
            },
        ];
        send_inputs(&inputs)
    }
}

impl InputInjector for WinInputInjector {
    fn scroll_vertical(&self, delta: i32) -> PlatformResult<()> {
        let inputs = [INPUT {
            r#type: INPUT_MOUSE,
            Anonymous: INPUT_0 {
                mi: MOUSEINPUT {
                    dx: 0,
                    dy: 0,
                    mouseData: delta as u32,
                    dwFlags: MOUSEEVENTF_WHEEL,
                    time: 0,
                    dwExtraInfo: INJECTED_EXTRA_INFO,
                },
            },
        }];
        send_inputs(&inputs)
    }

    fn send_key_combo(&self, combo: &str) -> PlatformResult<()> {
        let tokens = parse_key_combo_tokens(combo)
            .ok_or_else(|| PlatformError::OsError(format!("tổ hợp phím không hợp lệ: {combo}")))?;
        let main_vk = key_name_to_vk(&tokens.key).ok_or_else(|| {
            PlatformError::OsError(format!("không nhận diện được phím: {}", tokens.key))
        })?;

        let mut mods = Vec::with_capacity(4);
        if tokens.modifiers.ctrl {
            mods.push(VK_CONTROL);
        }
        if tokens.modifiers.alt {
            mods.push(VK_LMENU);
        }
        if tokens.modifiers.shift {
            mods.push(VK_SHIFT);
        }
        if tokens.modifiers.meta {
            mods.push(VK_LWIN);
        }

        let mut inputs = Vec::with_capacity(mods.len() * 2 + 2);
        for &vk in &mods {
            inputs.push(key_input(vk, false));
        }
        inputs.push(key_input(main_vk, false));
        inputs.push(key_input(main_vk, true));
        for &vk in mods.iter().rev() {
            inputs.push(key_input(vk, true));
        }
        send_inputs(&inputs)
    }
}

fn send_inputs(inputs: &[INPUT]) -> PlatformResult<()> {
    let sent = unsafe { SendInput(inputs, std::mem::size_of::<INPUT>() as i32) };
    if sent as usize != inputs.len() {
        return Err(PlatformError::OsError(format!(
            "SendInput chỉ gửi được {sent}/{} sự kiện",
            inputs.len()
        )));
    }
    Ok(())
}

fn key_input(vk: VIRTUAL_KEY, key_up: bool) -> INPUT {
    INPUT {
        r#type: INPUT_KEYBOARD,
        Anonymous: INPUT_0 {
            ki: KEYBDINPUT {
                wVk: vk,
                wScan: 0,
                dwFlags: if key_up {
                    KEYEVENTF_KEYUP
                } else {
                    Default::default()
                },
                time: 0,
                dwExtraInfo: INJECTED_EXTRA_INFO,
            },
        },
    }
}

fn key_name_to_vk(key: &str) -> Option<VIRTUAL_KEY> {
    let lower = key.to_ascii_lowercase();
    match lower.as_str() {
        "left" => Some(VK_LEFT),
        "right" => Some(VK_RIGHT),
        "up" => Some(VK_UP),
        "down" => Some(VK_DOWN),
        "tab" => Some(VK_TAB),
        "enter" | "return" => Some(VK_RETURN),
        "esc" | "escape" => Some(VK_ESCAPE),
        "space" => Some(VK_SPACE),
        "delete" | "del" => Some(VK_DELETE),
        "pageup" | "pgup" => Some(VK_PRIOR),
        "pagedown" | "pgdn" => Some(VK_NEXT),
        "[" => Some(VIRTUAL_KEY(0xDB)),
        "]" => Some(VIRTUAL_KEY(0xDD)),
        "`" => Some(VIRTUAL_KEY(0xC0)),
        _ if key.len() == 1 => {
            let b = key.as_bytes()[0].to_ascii_uppercase();
            if b.is_ascii_alphanumeric() {
                Some(VIRTUAL_KEY(b as u16))
            } else {
                None
            }
        }
        _ => None,
    }
}
