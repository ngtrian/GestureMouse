# Yêu cầu Sản phẩm (Requirements)

> Mọi yêu cầu và mong muốn mới của chủ dự án được ghi nhận tại đây trước khi đưa vào kế hoạch triển khai.

## 1. Mục tiêu cốt lõi & Đối tượng sử dụng
* **Vấn đề cần giải quyết:** Chuyển đổi toàn bộ **GestureMouse** từ AutoHotkey v2 (chỉ chạy Windows) sang **Rust + Tauri v2** để đạt hiệu năng native, không phụ thuộc AHK runtime, và hỗ trợ đa nền tảng **Windows + macOS**.
* **Người dùng mục tiêu:** Người dùng máy tính Windows và macOS muốn thao tác nhanh bằng cử chỉ chuột, cuộn quán tính, quản lý cửa sổ và các tiện ích desktop tích hợp gọn trong khay hệ thống.

## 2. Yêu cầu chức năng (Functional)
* **[Đã chốt — Port toàn bộ tính năng bản AHK v2]:**
  * **Cử chỉ & Cuộn (`gm-core`):** Mouse Gestures (`L`, `LD`, `LU`, `R`, `RD`, `RU`) + Gesture Hint/OSD, Kinetic Scroll (kéo nội dung / kéo thanh cuộn), AutoScroll, `ToggleGesture`, `ExcludedApps`.
  * **Quản lý cửa sổ (`WindowManager`):** `MoveResize` (Alt/Win hoặc Option/Cmd + kéo), `AlwaysOnTop` (ghim + viền nổi), `MinimizeRestore` (LIFO stack), `AppWindowSwitcher` (`Alt+\`` / `Cmd+\`` cùng app), `PopupBlocker` (rule theo title/class/bundle, log & chọn nhanh).
  * **Âm thanh & Màn hình (`AudioController`, `DisplayController`):** `Volume`, `MicMute` (Toggle/Push-to-Talk + OSD + Badge), `AudioSwitcher`, `Brightness`, `ScreenOff`, `EyeCare` (nhắc nghỉ mắt + overlay làm dịu mắt).
  * **Hệ thống khóa (`LockManager`):** Khóa chuột/phím, Focus Lock, tự khóa khi rảnh (Idle), Toast/Countdown, mở khóa bằng mã hoặc xác thực hệ thống.
  * **MiniApps & Giao diện (`ui/`):** `Settings` WebView, `HotkeyPicker`, `MiniApp Dashboard`, `QuickNote` (sticky note + IPC), `QuickTranslate`, `QuickTextTransform`, Tray Menu động song ngữ VI/EN, `About` & kiểm tra cập nhật.
  * **Tiện ích hệ thống:** Single-instance, khởi chạy cùng hệ thống (`Autostart`), tự động chuyển đổi cấu hình từ bản AHK cũ (`.ini` → JSON) nếu có.

## 3. Yêu cầu phi chức năng (Non-Functional)
* **Hiệu năng:** Xem [docs/PRINCIPLES.md](PRINCIPLES.md) (hook `< 2ms`, mượt `60–120 fps`).
* **Bảo mật & Quyền riêng tư:** Dữ liệu ghi chú, cấu hình và mã mở khóa lưu cục bộ; trên macOS có luồng hướng dẫn cấp quyền **Accessibility** & **Input Monitoring** minh bạch.
* **Khả năng tương thích:** Windows 10/11 (x64) và macOS (Apple Silicon `aarch64` & Intel `x86_64`).
