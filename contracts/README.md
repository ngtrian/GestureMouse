# Hợp đồng Giao tiếp (Contracts-First)

Thư mục này là **nguồn chân lý duy nhất** cho mọi giao tiếp dữ liệu trong **GestureMouse (Rust + Tauri v2)**. Trước khi code `gm-core`/`src-tauri` hay sửa `ui/`, cần chốt hợp đồng tại đây.

## 1. Quy ước chung
* **Đặt tên trường:** Dùng `camelCase` cho toàn bộ JSON trao đổi qua Tauri IPC (`#[serde(rename_all = "camelCase")]` ở Rust để khớp tự nhiên với JavaScript trong `ui/`).
* **Tương thích ngược:** Khi nâng cấp cấu hình (`config.json`), chỉ **thêm trường tùy chọn mới** (`#[serde(default)]`), không tự ý đổi tên hoặc xóa trường cũ; hỗ trợ đọc chuyển đổi từ `GestureMouse.ini` (AHK v2) sang `config.json`.

## 2. Cấu trúc tài liệu hợp đồng dự kiến
* `contracts/config_schema.md`: Schema của `config.json` (Gesture, Scroll, Hotkeys, ExcludedApps, MoveResize, AlwaysOnTop, MinimizeRestore, Audio/MicMute, Brightness/EyeCare, LockManager, i18n).
* `contracts/tauri_ipc.md`: Danh sách Tauri Commands (`invoke`) và Events (`listen`/`emit`) giữa `src-tauri` và các cửa sổ `ui/` (`settings`, `miniapp-dashboard`, `note-editor`, `overlay`).
* `contracts/notes_rules_schema.md`: Schema lưu trữ `QuickNote` và danh sách Rule của `PopupBlocker`.
