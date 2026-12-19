mod tray;

use std::sync::{
    atomic::{AtomicBool, Ordering},
    Mutex,
};

use gm_core::{AppInfo, Language};
use tauri::{AppHandle, Emitter, State, WindowEvent};

pub struct AppState {
    pub language: Mutex<Language>,
    pub gesture_enabled: AtomicBool,
}

impl Default for AppState {
    fn default() -> Self {
        Self {
            language: Mutex::new(Language::default()),
            gesture_enabled: AtomicBool::new(true),
        }
    }
}

#[tauri::command]
fn get_app_info() -> AppInfo {
    AppInfo::current(gm_platform::current_os())
}

#[tauri::command]
fn get_language(state: State<'_, AppState>) -> Language {
    *state.language.lock().unwrap_or_else(|e| e.into_inner())
}

#[tauri::command]
fn set_language(app: AppHandle, state: State<'_, AppState>, lang: Language) -> Result<(), String> {
    {
        let mut guard = state.language.lock().unwrap_or_else(|e| e.into_inner());
        *guard = lang;
    }
    let gesture_enabled = state.gesture_enabled.load(Ordering::Relaxed);
    tray::refresh_tray(&app, lang, gesture_enabled).map_err(|e| e.to_string())?;
    let _ = app.emit("language-changed", lang);
    Ok(())
}

pub fn run() {
    tauri::Builder::default()
        .manage(AppState::default())
        .plugin(tauri_plugin_single_instance::init(|app, args, _cwd| {
            if args.iter().any(|arg| arg == "--quicknote") {
                let _ = app.emit("open-quicknote", ());
            } else {
                tray::show_main_window(app);
            }
        }))
        .setup(|app| {
            tray::setup_tray(app.handle())?;
            Ok(())
        })
        .on_window_event(|window, event| {
            if window.label() == "main" {
                if let WindowEvent::CloseRequested { api, .. } = event {
                    api.prevent_close();
                    let _ = window.hide();
                }
            }
        })
        .invoke_handler(tauri::generate_handler![
            get_app_info,
            get_language,
            set_language
        ])
        .run(tauri::generate_context!())
        .expect("error while running GestureMouse");
}
