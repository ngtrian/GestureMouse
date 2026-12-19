mod engine;
mod ipc;
mod overlay;
mod tray;

use std::sync::{
    atomic::{AtomicBool, Ordering},
    Arc, Mutex,
};

use gm_core::{
    AlwaysOnTopManager, AppConfig, AppInfo, Language, LockManager, NoteStore, PopupBlockerEngine,
    ScrollStyle, TranslateCache,
};
use tauri::{AppHandle, Manager, State, WindowEvent};

pub struct AppState {
    pub language: Arc<Mutex<Language>>,
    pub gesture_enabled: Arc<AtomicBool>,
    pub config: Mutex<AppConfig>,
    pub aot: Mutex<AlwaysOnTopManager>,
    pub popup: Mutex<PopupBlockerEngine>,
    pub lock: Mutex<LockManager>,
    pub notes: Mutex<NoteStore>,
    pub translate_cache: Arc<Mutex<TranslateCache>>,
    pub engine: Mutex<Option<engine::InputEngine>>,
}

impl Default for AppState {
    fn default() -> Self {
        Self {
            language: Arc::new(Mutex::new(Language::default())),
            gesture_enabled: Arc::new(AtomicBool::new(true)),
            config: Mutex::new(AppConfig::default()),
            aot: Mutex::new(AlwaysOnTopManager::default()),
            popup: Mutex::new(PopupBlockerEngine::default()),
            lock: Mutex::new(LockManager::default()),
            notes: Mutex::new(NoteStore::default()),
            translate_cache: Arc::new(Mutex::new(TranslateCache::default())),
            engine: Mutex::new(None),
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
    ipc::set_app_language(&app, &state, lang);
    Ok(())
}

pub fn run() {
    tauri::Builder::default()
        .manage(AppState::default())
        .plugin(tauri_plugin_single_instance::init(|app, args, _cwd| {
            if args.iter().any(|arg| arg == "--quicknote") {
                let state = app.state::<AppState>();
                ipc::miniapp_actions::open_quicknote_window(app, &state, None);
            } else {
                tray::show_main_window(app);
            }
        }))
        .setup(|app| {
            let loaded = ipc::load_config_with_migration(app.handle());
            let loaded_notes = ipc::miniapp_actions::load_notes(app.handle());
            let scroll_style = ScrollStyle::from_u8(loaded.scroll_style);
            let gesture_on = loaded.gesture_enabled;
            let lang_val = loaded.language;

            {
                let state = app.state::<AppState>();
                *state.notes.lock().unwrap_or_else(|e| e.into_inner()) = loaded_notes;
                *state.language.lock().unwrap_or_else(|e| e.into_inner()) = lang_val;
                state.gesture_enabled.store(gesture_on, Ordering::Relaxed);
                {
                    let mut lock_guard = state.lock.lock().unwrap_or_else(|e| e.into_inner());
                    if !loaded.unlock_keyword_hash.is_empty() {
                        *lock_guard = LockManager::new(loaded.unlock_keyword_hash.clone(), 6);
                    }
                    lock_guard.lock_keyboard = loaded.lock_keyboard;
                    lock_guard.lock_mouse = loaded.lock_mouse;
                    lock_guard.idle_lock_enabled = loaded.idle_lock_enabled;
                    lock_guard.idle_lock_minutes = loaded.idle_lock_minutes;
                    lock_guard.prevent_sleep = loaded.prevent_sleep;
                    lock_guard.prevent_screen_off = loaded.prevent_screen_off;
                }
                *state.config.lock().unwrap_or_else(|e| e.into_inner()) = loaded;

                let enabled = Arc::clone(&state.gesture_enabled);
                let lang = Arc::clone(&state.language);
                let started =
                    engine::InputEngine::start(app.handle().clone(), lang, enabled, scroll_style);
                if let Ok(mut guard) = state.engine.lock() {
                    *guard = Some(started);
                };
            }

            tray::setup_tray(app.handle())?;
            let _ = overlay::ensure_overlay_window(app.handle());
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
            set_language,
            ipc::get_initial_state,
            ipc::check_permissions,
            ipc::handle_webview_message
        ])
        .run(tauri::generate_context!())
        .expect("error while running GestureMouse");
}
