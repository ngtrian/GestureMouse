# Kế hoạch Triển khai Theo Chặng (Implementation Plan)

Mỗi chặng lớn được chia thành các **Lát cắt dọc (Vertical Slices)** nhỏ trong thư mục `docs/milestones/` để làm tới đâu chạy và kiểm thử được tới đó.

## Chặng 1: Khung nền tảng, Input Hook & Gesture/Scroll (`M1`)
*File chi tiết:* [docs/milestones/M1-core-hook.md](milestones/M1-core-hook.md)
- [x] Lát cắt 1.1: Khởi tạo Cargo Workspace (`gm-core`, `gm-platform`, `gm-overlay`, `src-tauri`) + Single-Instance + System Tray (`Menu.ahk` port)
- [x] Lát cắt 1.2: Hệ thống `Config` (JSON + migration `.ini`) & `i18n` (VI/EN) + Hotkey/ExcludedApps matcher trong `gm-core`
- [x] Lát cắt 1.3: Triển khai `InputHook` & `InputInjector` trên Windows (`WH_MOUSE_LL`/`WH_KEYBOARD_LL`) và macOS (`CGEventTap` + kiểm tra quyền Accessibility)
- [x] Lát cắt 1.4: Bộ nhận diện Gesture (`L`, `LD`, `LU`, `R`, `RD`, `RU`) + Kinetic Scroll + AutoScroll + Unit Test
- [x] Nghiệm thu & Chốt mốc `v2.0.0-alpha.1`

## Chặng 2: Overlay & Quản lý Cửa sổ (`M2`)
*File chi tiết:* [docs/milestones/M2-overlay-window.md](milestones/M2-overlay-window.md)
- [x] Lát cắt 2.1: Xây dựng `gm-overlay` (cửa sổ trong suốt không chiếm focus, click-through) cho Gesture Hint, OSD và Viền ghim
- [x] Lát cắt 2.2: Port `MoveResize` & `MinimizeRestore` (LIFO stack) trên `WindowManager` (Win32 & macOS AX)
- [ ] Lát cắt 2.3: Port `AppWindowSwitcher`, `AlwaysOnTop` và `PopupBlocker` (rule + log)
- [ ] Nghiệm thu & Chốt mốc `v2.0.0-alpha.2`

## Chặng 3: Âm thanh, Màn hình & Hệ thống Khóa (`M3`)
*File chi tiết:* [docs/milestones/M3-audio-display-lock.md](milestones/M3-audio-display-lock.md)
- [ ] Lát cắt 3.1: Port `Volume`, `MicMute` (Toggle/PTT + OSD + Badge), `AudioSwitcher` (WASAPI / CoreAudio)
- [ ] Lát cắt 3.2: Port `Brightness`, `ScreenOff`, `EyeCare`
- [ ] Lát cắt 3.3: Port `LockManager` (khóa chuột/phím, Focus Lock, Idle timer, mã mở khóa / xác thực hệ thống)
- [ ] Nghiệm thu & Chốt mốc `v2.0.0-beta.1`

## Chặng 4: Giao diện Settings, MiniApps & Đóng gói phát hành (`M4`)
*File chi tiết:* [docs/milestones/M4-ui-miniapps-release.md](milestones/M4-ui-miniapps-release.md)
- [ ] Lát cắt 4.1: Chốt hợp đồng IPC (`contracts/tauri_ipc.md`) & chuyển bridge `ui/` từ WebView2 sang Tauri v2 (`invoke`/`listen`)
- [ ] Lát cắt 4.2: Kết nối đầy đủ `Settings`, `HotkeyPicker`, `MiniApp Dashboard`, `QuickNote`, `QuickTranslate`, `QuickTextTransform`
- [ ] Lát cắt 4.3: Cấu hình GitHub Actions build song song Windows (`.exe`/`.msi`) & macOS Universal Binary (`.app`/`.dmg`) + kiểm thử hồi quy toàn app
- [ ] Nghiệm thu & Chốt mốc `v2.0.0`
