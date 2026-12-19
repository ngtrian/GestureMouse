# Ghi chú Kiến trúc & Bài học Kỹ thuật (Architecture Notes)

## 1. Kiến trúc tổng thể & Ranh giới 3 lớp
* **Lớp Giao diện (UI — `ui/` + `gm-overlay`):** HTML/CSS/JS chạy trong Tauri WebView (`settings`, `miniapp-dashboard`, `note-editor`) và cửa sổ overlay trong suốt (`gm-overlay`). Chỉ hiển thị và nhận thao tác người dùng.
* **Lớp Điều phối (`src-tauri`):** Quản lý vòng đời cửa sổ, System Tray/Menu Bar, Single-Instance IPC và điều phối lệnh giữa WebView (`invoke` / `listen`) với các luồng xử lý nền.
* **Lớp Lõi & Hệ điều hành (`gm-core` + `gm-platform`):** `gm-core` chứa toàn bộ logic thuần Rust dùng chung; `gm-platform` trừu tượng hóa Win32/WASAPI (Windows) và Cocoa/CoreGraphics/CoreAudio/AXUIElement (macOS) qua các Rust `trait`.

## 2. Ánh xạ module từ AutoHotkey v2 sang Rust
| Module AHK hiện tại | Đích trong kiến trúc mới | Ghi chú triển khai |
| :--- | :--- | :--- |
| `Main.ahk` (Gesture & Kinetic Scroll) | `gm-core::gesture` + `gm-core::scroll` | Luồng hook riêng độ ưu tiên cao, giao tiếp qua `crossbeam-channel` |
| `AutoScroll.ahk` | `gm-core::scroll` + `gm-platform` | Timer chính xác hỗ trợ cuộn mượt 60–120Hz |
| `MoveResize.ahk`, `MinimizeRestore.ahk`, `AppWindowSwitcher.ahk` | `gm-core` + `WindowManager` | Win32 HWND APIs / macOS `AXUIElement` & `CGWindowList` |
| `AlwaysOnTop.ahk`, `PopupBlocker.ahk` | `WindowManager` + `gm-overlay` | `SetWinEventHook` (Win) / `AXObserver` (Mac) + viền overlay |
| `Volume.ahk`, `MicMute.ahk`, `AudioSwitcher.ahk` | `AudioController` + `gm-overlay` | WASAPI COM (Win) / CoreAudio (Mac) + OSD & Badge |
| `Brightness.ahk`, `ScreenOff.ahk`, `EyeCare.ahk` | `DisplayController` + `gm-overlay` | DDC-CI/WMI (Win) / DisplayServices/IOKit (Mac) |
| `LockManager.ahk` | `gm-core::lock` + `InputHook` + `gm-overlay` | Khóa phím/chuột, Focus Lock, Idle timer |
| `QuickNote.ahk`, `QuickTranslate.ahk`, `QuickTextTransform.ahk`, `MiniApp.ahk` | `src-tauri` + `gm-core` + `ui/` | Đa cửa sổ Tauri WebView nhẹ |
| `Menu.ahk`, `Settings.ahk`, `Language.ahk`, `HotkeyPicker.ahk`, `WorkerIPC.ahk` | `src-tauri::tray` + `ui/settings.*` | Tray động VI/EN + Tauri Events + `tauri-plugin-single-instance` |

## 3. Các quyết định công nghệ quan trọng (ADR)
| Ngày | Vấn đề | Phương án đã chọn | Lý do & Đánh đổi |
| :--- | :--- | :--- | :--- |
| 2026-12-20 | Chọn UI framework cross-platform | **Tauri v2** | Tái sử dụng 100% HTML/CSS/JS trong `ui/`, nhẹ hơn Electron, build sẵn `.exe`/`.dmg`. Đánh đổi: phụ thuộc WebView2/WKWebView thay vì thuần Rust UI. |
| 2026-12-20 | Tách biệt code Windows & macOS | **Platform Traits (`gm-platform`)** | Giữ `gm-core` sạch 100% cross-platform, dễ unit test. |
| 2026-12-20 | Giao tiếp WebView ↔ Core | **Tauri Commands & Events** | Thay thế hoàn toàn `PostWebMessageAsJson` và `WorkerIPC.ahk`, loại bỏ lỗi escape backtick của AHK. |

---

## 4. Lưu ý kỹ thuật chi tiết theo từng mảng
* **Input Hook & Quyền macOS:**
  * Windows: `WH_MOUSE_LL` và `WH_KEYBOARD_LL` phải chạy trên thread có message pump và xử lý cực nhanh để tránh Windows tự gỡ hook.
  * macOS: `CGEventTapCreate` yêu cầu quyền **Accessibility** và **Input Monitoring**; cần có màn hình kiểm tra & hướng dẫn cấp quyền ngay lần đầu mở app.
* **Giới hạn `AlwaysOnTop` trên macOS:**
  * Windows hỗ trợ `HWND_TOPMOST` cho mọi cửa sổ; macOS không cho phép app bên thứ 3 ép cửa sổ ứng dụng ngoài nổi trên tất cả qua API công khai. Trên macOS chỉ hỗ trợ ghim trực tiếp các cửa sổ của GestureMouse (`QuickNote`) và ghi chú rõ giới hạn này trong UI.
* **Brightness trên macOS:**
  * Màn hình tích hợp dùng `DisplayServices`; màn hình rời trên Apple Silicon (M1–M4) cần qua IOKit/DDC.
* **Giao diện / Trải nghiệm (UI/UX):**
  * Đã tái sử dụng bộ HTML/CSS/JS gốc trong `gesturemouse-rs/dist-ui/` kèm shim `gm-tauri-bridge.js` ánh xạ `window.chrome.webview` sang Tauri v2 (`invoke("handle_webview_message")` / `listen("host-message")`) với `withGlobalTauri: true`.
* **Bảo mật & Concurrency:**
  * `LockManager` chỉ lưu `unlockKeywordHash` (SHA-256 + salt ứng dụng), luôn cho qua `Ctrl+Alt+Del` và giải phóng `keep_awake` ngay khi mở khóa.
  * Các tác vụ HTTP (`QuickTranslate`, `checkUpdates`) chạy trên luồng nền riêng với timeout 8 giây, không giữ `MutexGuard` trong lúc chờ mạng.
  * Toàn bộ 38 file `.rs` đều giữ dưới ngưỡng đèn vàng `800` dòng (lớn nhất `463` dòng).
