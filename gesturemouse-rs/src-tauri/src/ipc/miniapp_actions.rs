use std::path::PathBuf;
use std::sync::Arc;
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use gm_core::{
    build_google_translate_url, parse_google_translate_payload, transform_text, NoteStore,
    StickyNote, TextTransformKind, TranslateRequest, APP_REPO, APP_VERSION,
};
use serde_json::{json, Value};
use tauri::{AppHandle, Manager, WebviewUrl, WebviewWindowBuilder};

use crate::ipc::send_to_webview;
use crate::AppState;

pub const DASHBOARD_LABEL: &str = "miniapp-dashboard";

pub fn notes_path(app: &AppHandle) -> PathBuf {
    app.path()
        .app_config_dir()
        .unwrap_or_else(|_| PathBuf::from("."))
        .join("notes.json")
}

pub fn load_notes(app: &AppHandle) -> NoteStore {
    NoteStore::load_or_default(&notes_path(app)).unwrap_or_default()
}

pub fn save_notes(app: &AppHandle, store: &NoteStore) {
    let _ = store.save_atomic(&notes_path(app));
}

pub fn sanitize_note_label(id: &str) -> String {
    let clean: String = id
        .chars()
        .map(|c| {
            if c.is_ascii_alphanumeric() || c == '-' || c == '_' {
                c
            } else {
                '-'
            }
        })
        .collect();
    if clean.starts_with("note-") {
        clean
    } else {
        format!("note-{clean}")
    }
}

pub fn open_dashboard_window(app: &AppHandle) {
    if let Some(win) = app.get_webview_window(DASHBOARD_LABEL) {
        let _ = win.show();
        let _ = win.unminimize();
        let _ = win.set_focus();
        return;
    }
    let _ = WebviewWindowBuilder::new(
        app,
        DASHBOARD_LABEL,
        WebviewUrl::App("miniapp-dashboard.html".into()),
    )
    .title("GestureMouse — MiniApp Dashboard")
    .inner_size(860.0, 600.0)
    .min_inner_size(640.0, 420.0)
    .build();
}

pub fn open_quicknote_window(app: &AppHandle, state: &AppState, note_id: Option<&str>) {
    let now_ms = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as u64)
        .unwrap_or(0);

    let note = {
        let mut store = state.notes.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(id) = note_id.filter(|s| !s.trim().is_empty()) {
            if let Some(existing) = store.list().iter().find(|n| n.id == id).cloned() {
                existing
            } else {
                let created = StickyNote {
                    id: id.to_string(),
                    title: "Quick Note".to_string(),
                    updated_at_ms: now_ms,
                    ..Default::default()
                };
                store.upsert(created.clone());
                save_notes(app, &store);
                created
            }
        } else {
            let created = StickyNote {
                id: format!("note-{now_ms}"),
                title: "Quick Note".to_string(),
                updated_at_ms: now_ms,
                ..Default::default()
            };
            store.upsert(created.clone());
            save_notes(app, &store);
            created
        }
    };

    let label = sanitize_note_label(&note.id);
    if let Some(win) = app.get_webview_window(&label) {
        let _ = win.set_always_on_top(note.pinned);
        let _ = win.show();
        let _ = win.set_focus();
        send_to_webview(app, &label, json!({ "type": "noteLoaded", "note": note }));
        return;
    }

    if let Ok(win) = WebviewWindowBuilder::new(
        app,
        &label,
        WebviewUrl::App("miniapp-dashboard.html".into()),
    )
    .title(&note.title)
    .inner_size(420.0, 480.0)
    .always_on_top(note.pinned)
    .build()
    {
        let _ = win.set_focus();
    }
    send_to_webview(app, &label, json!({ "type": "noteLoaded", "note": note }));
}

pub fn handle_miniapp_action(
    app: &AppHandle,
    state: &AppState,
    window_label: &str,
    payload: &Value,
) -> bool {
    let Some(action) = payload.get("action").and_then(Value::as_str) else {
        return false;
    };

    match action {
        "openDashboard" => {
            open_dashboard_window(app);
            true
        }
        "openStickyNote" | "newNote" => {
            let id = payload.get("id").and_then(Value::as_str);
            open_quicknote_window(app, state, id);
            send_notes_list(app, state, window_label, "");
            true
        }
        "listNotes" => {
            send_notes_list(app, state, window_label, "");
            true
        }
        "searchNotes" => {
            let q = payload
                .get("query")
                .or_else(|| payload.get("value"))
                .and_then(Value::as_str)
                .unwrap_or("");
            send_notes_list(app, state, window_label, q);
            true
        }
        "saveNote" => {
            if let Some(note_val) = payload.get("note") {
                if let Ok(mut note) = serde_json::from_value::<StickyNote>(note_val.clone()) {
                    note.updated_at_ms = SystemTime::now()
                        .duration_since(UNIX_EPOCH)
                        .map(|d| d.as_millis() as u64)
                        .unwrap_or(0);
                    let mut store = state.notes.lock().unwrap_or_else(|e| e.into_inner());
                    let pinned = note.pinned;
                    let label = sanitize_note_label(&note.id);
                    store.upsert(note);
                    save_notes(app, &store);
                    drop(store);
                    if let Some(win) = app.get_webview_window(&label) {
                        let _ = win.set_always_on_top(pinned);
                    }
                }
            }
            send_notes_list(app, state, window_label, "");
            true
        }
        "deleteNote" => {
            if let Some(id) = payload
                .get("id")
                .or_else(|| payload.get("value"))
                .and_then(Value::as_str)
            {
                let mut store = state.notes.lock().unwrap_or_else(|e| e.into_inner());
                store.delete(id);
                save_notes(app, &store);
            }
            send_notes_list(app, state, window_label, "");
            true
        }
        "transformText" => {
            let text = payload.get("text").and_then(Value::as_str).unwrap_or("");
            let kind_val = payload
                .get("kind")
                .cloned()
                .unwrap_or_else(|| json!("clean"));
            let kind = serde_json::from_value::<TextTransformKind>(kind_val)
                .unwrap_or(TextTransformKind::Clean);
            let result = transform_text(text, kind);
            send_to_webview(
                app,
                window_label,
                json!({ "type": "textTransformed", "text": result }),
            );
            true
        }
        "translateText" => {
            let req = TranslateRequest {
                text: payload
                    .get("text")
                    .and_then(Value::as_str)
                    .unwrap_or("")
                    .to_string(),
                source_lang: payload
                    .get("sourceLang")
                    .and_then(Value::as_str)
                    .unwrap_or("auto")
                    .to_string(),
                target_lang: payload
                    .get("targetLang")
                    .and_then(Value::as_str)
                    .unwrap_or("vi")
                    .to_string(),
            };
            if req.text.trim().is_empty() {
                send_to_webview(
                    app,
                    window_label,
                    json!({ "type": "translateResult", "error": "empty" }),
                );
                return true;
            }
            let cached = state
                .translate_cache
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .get(&req);
            if let Some(hit) = cached {
                send_to_webview(
                    app,
                    window_label,
                    json!({ "type": "translateResult", "result": hit }),
                );
                return true;
            }
            let app_clone = app.clone();
            let label = window_label.to_string();
            let cache_arc = Arc::clone(&state.translate_cache);
            thread::spawn(move || {
                let url = build_google_translate_url(&req);
                let client = match reqwest::blocking::Client::builder()
                    .timeout(Duration::from_secs(8))
                    .user_agent(format!("GestureMouse/{APP_VERSION}"))
                    .build()
                {
                    Ok(c) => c,
                    Err(e) => {
                        send_to_webview(
                            &app_clone,
                            &label,
                            json!({ "type": "translateResult", "error": e.to_string() }),
                        );
                        return;
                    }
                };
                match client.get(&url).send().and_then(|r| r.json::<Value>()) {
                    Ok(body) => {
                        if let Some(parsed) = parse_google_translate_payload(&body) {
                            cache_arc
                                .lock()
                                .unwrap_or_else(|e| e.into_inner())
                                .insert(&req, parsed.clone());
                            send_to_webview(
                                &app_clone,
                                &label,
                                json!({ "type": "translateResult", "result": parsed }),
                            );
                        } else {
                            send_to_webview(
                                &app_clone,
                                &label,
                                json!({ "type": "translateResult", "error": "invalid_response" }),
                            );
                        }
                    }
                    Err(e) => {
                        send_to_webview(
                            &app_clone,
                            &label,
                            json!({ "type": "translateResult", "error": e.to_string() }),
                        );
                    }
                }
            });
            true
        }
        "checkUpdates" => {
            let app_clone = app.clone();
            let label = window_label.to_string();
            thread::spawn(move || {
                let api_url = format!("https://api.github.com/repos/{APP_REPO}/releases/latest");
                let client = match reqwest::blocking::Client::builder()
                    .timeout(Duration::from_secs(8))
                    .user_agent(format!("GestureMouse/{APP_VERSION}"))
                    .build()
                {
                    Ok(c) => c,
                    Err(e) => {
                        send_to_webview(
                            &app_clone,
                            &label,
                            json!({ "type": "updateResult", "error": e.to_string() }),
                        );
                        return;
                    }
                };
                match client.get(&api_url).send().and_then(|r| r.json::<Value>()) {
                    Ok(body) => {
                        let tag = body
                            .get("tag_name")
                            .and_then(Value::as_str)
                            .unwrap_or("")
                            .trim_start_matches('v')
                            .to_string();
                        let has_update = !tag.is_empty() && tag != APP_VERSION;
                        send_to_webview(
                            &app_clone,
                            &label,
                            json!({
                                "type": "updateResult",
                                "currentVersion": APP_VERSION,
                                "latestVersion": tag,
                                "hasUpdate": has_update
                            }),
                        );
                    }
                    Err(e) => {
                        send_to_webview(
                            &app_clone,
                            &label,
                            json!({ "type": "updateResult", "error": e.to_string() }),
                        );
                    }
                }
            });
            true
        }
        _ => false,
    }
}

fn send_notes_list(app: &AppHandle, state: &AppState, window_label: &str, query: &str) {
    let store = state.notes.lock().unwrap_or_else(|e| e.into_inner());
    let items: Vec<StickyNote> = store.search(query).into_iter().cloned().collect();
    send_to_webview(app, window_label, json!({ "type": "notesData", "notes": items }));
}
