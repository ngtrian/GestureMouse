# Công nghệ & Thư viện (Tech Stack)

> Cập nhật tài liệu này mỗi khi thêm thư viện cốt lõi hoặc thay đổi cấu trúc nền tảng ở cuối chặng.

## 1. Thành phần chính
| Tầng | Công nghệ / Ngôn ngữ | Lý do chọn |
| :--- | :--- | :--- |
| **Giao diện (UI)** | HTML / CSS / Vanilla JS (tái sử dụng từ `ui/`) chạy trên **Tauri v2 WebView** | Tận dụng 100% giao diện WebView2 đã xây dựng; nhẹ, dùng WebView2 (Windows) & WKWebView (macOS) |
| **App Shell & Tray** | **Tauri v2** (`src-tauri`) | Quản lý đa cửa sổ, System Tray/Menu Bar, Single-Instance, IPC và đóng gói `.exe`/`.msi`/`.app`/`.dmg` |
| **Lõi xử lý (`gm-core`)** | **Rust** (Cargo Workspace) | Hiệu năng native, an toàn bộ nhớ, chia sẻ 100% logic giữa Windows và macOS |
| **Lớp hệ điều hành (`gm-platform`)** | Rust Platform Traits (`windows-rs` trên Windows; `objc2` / `core-graphics` / `coreaudio-rs` trên macOS) | Tách biệt API đặc thù OS qua trait chung |
| **Lưu trữ dữ liệu** | JSON / TOML (Config) + SQLite/JSON (`QuickNote`, `PopupBlocker` rules) | Nhẹ, cục bộ, hỗ trợ migration từ file `.ini` của bản AHK v2 |
| **Kiểm thử (Test)** | `cargo test --workspace` + `cargo clippy -- -D warnings` | Kiểm tra unit test cho `gm-core` và chất lượng code Rust |

## 2. Cấu trúc Cargo Workspace & Crates dự kiến
* `crates/gm-core`: Gesture state machine, Kinetic Scroll, AutoScroll, Hotkey parser, ExcludedApps, i18n (VI/EN), Config/Migration, QuickTextTransform, QuickTranslate, QuickNote store.
* `crates/gm-platform`: Định nghĩa các trait (`InputHook`, `InputInjector`, `WindowManager`, `AudioController`, `DisplayController`, `SystemPower`, `Autostart`) và triển khai riêng cho Windows & macOS.
* `crates/gm-overlay`: Cửa sổ overlay trong suốt không chiếm focus, click-through (Gesture Hint, OSD Âm lượng/Mic, Viền AlwaysOnTop, EyeCare filter, Lock Banner).
* `src-tauri`: Tauri v2 App Shell, Tray Menu, IPC Commands & Events.

## 3. Thư viện phụ trợ đáng chú ý
* `serde` / `serde_json`: Serialize/Deserialize cấu hình và dữ liệu IPC giữa Rust và WebView.
* `thiserror`: Định nghĩa kiểu lỗi rõ ràng cho `gm-core` và `gm-platform`.
* `sha2`: Băm SHA-256 kèm salt cho mã mở khóa `LockManager` (không lưu mật khẩu chữ rõ).
* `windows` (`v0.62`): Truy cập Win32 (`WH_MOUSE_LL`, `WH_KEYBOARD_LL`, `SendInput`, Window Manager, WASAPI COM, `SetThreadExecutionState`, Registry Autostart).
* `reqwest` (`v0.12`, `native-tls`, `json`, `blocking`): HTTP client cho `QuickTranslate` và kiểm tra cập nhật GitHub Releases.
* `tauri-plugin-single-instance`: Thay thế `WM_GM_IPC` thủ công để đảm bảo chạy 1 tiến trình duy nhất và mở nhanh `QuickNote` qua cờ `--quicknote`.
