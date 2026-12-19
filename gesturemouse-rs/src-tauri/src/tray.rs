use std::sync::atomic::Ordering;

use gm_core::{tray_labels, Language};
use tauri::{
    menu::{CheckMenuItem, Menu, MenuItem, PredefinedMenuItem},
    tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent},
    AppHandle, Manager,
};

use crate::AppState;

pub const TRAY_ID: &str = "main-tray";
const MENU_TOGGLE_GESTURE: &str = "toggle_gesture";
const MENU_OPEN_SETTINGS: &str = "open_settings";
const MENU_OPEN_QUICKNOTE: &str = "open_quicknote";
const MENU_OPEN_DASHBOARD: &str = "open_dashboard";
const MENU_SWITCH_LANG: &str = "switch_lang";
const MENU_QUIT: &str = "quit";

pub fn show_main_window(app: &AppHandle) {
    if let Some(window) = app.get_webview_window("main") {
        let _ = window.show();
        let _ = window.unminimize();
        let _ = window.set_focus();
    }
}

pub fn build_tray_menu(
    app: &AppHandle,
    lang: Language,
    gesture_enabled: bool,
) -> tauri::Result<Menu<tauri::Wry>> {
    let labels = tray_labels(lang);
    let toggle_item = CheckMenuItem::with_id(
        app,
        MENU_TOGGLE_GESTURE,
        labels.toggle_gesture,
        true,
        gesture_enabled,
        None::<&str>,
    )?;
    let sep_top = PredefinedMenuItem::separator(app)?;
    let settings_item = MenuItem::with_id(
        app,
        MENU_OPEN_SETTINGS,
        labels.open_settings,
        true,
        None::<&str>,
    )?;
    let quicknote_item = MenuItem::with_id(
        app,
        MENU_OPEN_QUICKNOTE,
        labels.open_quicknote,
        true,
        None::<&str>,
    )?;
    let dashboard_item = MenuItem::with_id(
        app,
        MENU_OPEN_DASHBOARD,
        labels.open_dashboard,
        true,
        None::<&str>,
    )?;
    let lang_item = MenuItem::with_id(
        app,
        MENU_SWITCH_LANG,
        labels.switch_language,
        true,
        None::<&str>,
    )?;
    let sep_bottom = PredefinedMenuItem::separator(app)?;
    let quit_item = MenuItem::with_id(app, MENU_QUIT, labels.quit, true, None::<&str>)?;

    Menu::with_items(
        app,
        &[
            &toggle_item,
            &sep_top,
            &settings_item,
            &quicknote_item,
            &dashboard_item,
            &lang_item,
            &sep_bottom,
            &quit_item,
        ],
    )
}

pub fn refresh_tray(app: &AppHandle, lang: Language, gesture_enabled: bool) -> tauri::Result<()> {
    if let Some(tray) = app.tray_by_id(TRAY_ID) {
        let menu = build_tray_menu(app, lang, gesture_enabled)?;
        tray.set_menu(Some(menu))?;
        tray.set_tooltip(Some(tray_labels(lang).tooltip))?;
    }
    Ok(())
}

pub fn setup_tray(app: &AppHandle) -> tauri::Result<()> {
    let state = app.state::<AppState>();
    let lang = *state.language.lock().unwrap_or_else(|e| e.into_inner());
    let gesture_enabled = state.gesture_enabled.load(Ordering::Relaxed);
    let menu = build_tray_menu(app, lang, gesture_enabled)?;

    let mut builder = TrayIconBuilder::with_id(TRAY_ID)
        .menu(&menu)
        .tooltip(tray_labels(lang).tooltip)
        .show_menu_on_left_click(false)
        .on_menu_event(|app, event| match event.id().as_ref() {
            MENU_TOGGLE_GESTURE => {
                let state = app.state::<AppState>();
                let prev = state.gesture_enabled.load(Ordering::Relaxed);
                let next = !prev;
                state.gesture_enabled.store(next, Ordering::Relaxed);
                let lang = *state.language.lock().unwrap_or_else(|e| e.into_inner());
                let _ = refresh_tray(app, lang, next);
            }
            MENU_OPEN_SETTINGS => show_main_window(app),
            MENU_OPEN_QUICKNOTE => {
                let state = app.state::<AppState>();
                crate::ipc::miniapp_actions::open_quicknote_window(app, &state, None);
            }
            MENU_OPEN_DASHBOARD => {
                crate::ipc::miniapp_actions::open_dashboard_window(app);
            }
            MENU_SWITCH_LANG => {
                let state = app.state::<AppState>();
                let next_lang = state
                    .language
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .toggle();
                crate::ipc::set_app_language(app, &state, next_lang);
            }
            MENU_QUIT => app.exit(0),
            _ => {}
        })
        .on_tray_icon_event(|tray, event| {
            if let TrayIconEvent::DoubleClick {
                button: MouseButton::Left,
                ..
            } = event
            {
                show_main_window(tray.app_handle());
            } else if let TrayIconEvent::Click {
                button: MouseButton::Left,
                button_state: MouseButtonState::Up,
                ..
            } = event
            {
                show_main_window(tray.app_handle());
            }
        });

    if let Some(icon) = app.default_window_icon() {
        builder = builder.icon(icon.clone());
    }

    builder.build(app)?;
    Ok(())
}
