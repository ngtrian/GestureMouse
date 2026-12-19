# Hợp đồng Giao tiếp Tauri IPC (`contracts/tauri_ipc.md`)

Cầu nối 2 chiều giữa giao diện HTML/CSS/JS trong `gesturemouse-rs/dist-ui/` (tái sử dụng nguyên vẹn từ `ui/`) và lõi Rust `src-tauri`.

## 1. Shim tương thích WebView2 (`gm-tauri-bridge.js`)
Trong môi trường Tauri v2, `gm-tauri-bridge.js` giả lập `window.chrome.webview`:
* `window.chrome.webview.postMessage(payload)` → gọi `window.__TAURI__.core.invoke("handle_webview_message", { windowLabel, payload })`.
* `window.chrome.webview.addEventListener("message", handler)` → lắng nghe Tauri Event `"host-message"` và truyền `{ data: event.payload }`.

## 2. Tauri Commands (`invoke`)
| Command | Tham số | Trả về | Ý nghĩa |
| :--- | :--- | :--- | :--- |
| `get_app_info` | — | `AppInfo` (`camelCase`) | Tên, phiên bản, repo, OS |
| `get_language` | — | `"vi" \| "en"` | Ngôn ngữ hiện tại |
| `set_language` | `{ lang }` | `()` | Đổi ngôn ngữ, lưu config & cập nhật Tray |
| `get_initial_state` | — | `serde_json::Value` | Toàn bộ state cho `settings.js::applyState` |
| `check_permissions` | — | `{ os, privilege, macAccessibilityTrusted }` | Trạng thái quyền Windows/macOS |
| `handle_webview_message` | `{ windowLabel, payload }` | `()` | Điều phối toàn bộ action từ `settings.js` & `miniapp-*.js` |

## 3. Tauri Events (`emit` / `listen`)
* `host-message`: Rust đẩy JSON (`init`, `excludedAppsData`, `popupBlockerData`, `hotkeyPreview`, `inlineHotkeyDone`, `noteList`, `translateResult`, `updateResult`) xuống WebView.
* `language-changed`: Đồng bộ ngôn ngữ mới cho mọi cửa sổ.
* `overlay-update`: Đẩy `OverlayPayload` (`gestureHint`, `osd`, `eyeCareTint`, `lockBanner`, `hide`) tới cửa sổ `overlay`.
* `open-quicknote`: Mở nhanh cửa sổ ghi chú từ Tray hoặc cờ CLI `--quicknote`.
