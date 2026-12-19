# Lộ trình Sản phẩm (Roadmap)

## 1. Phiên bản đã phát hành — Nhánh AutoHotkey v2 (Windows) (✅)
| Phiên bản | Tag Git | Mô tả ngắn | Ngày chốt |
| :--- | :--- | :--- | :--- |
| `v1.0.0` – `v1.2.0` | `v1.2.0` | Bản AutoHotkey v2 + Settings WebView2, đầy đủ Gesture, Kinetic Scroll, Quản lý cửa sổ, LockManager, MiniApps | 2026-11-30 |

## 2. Kế hoạch viết lại — Nhánh Rust + Tauri v2 (Windows & macOS)
| Chặng | Mục tiêu chính | Trạng thái | File chi tiết |
| :--- | :--- | :---: | :--- |
| **M1** | Khung Cargo Workspace + Tauri v2, Tray/Config/i18n, InputHook (Win & Mac), Gesture & Kinetic Scroll | ✅ Hoàn thành | [M1-core-hook.md](milestones/M1-core-hook.md) |
| **M2** | `gm-overlay` (OSD/Hint/Border) & Quản lý cửa sổ (`MoveResize`, `AlwaysOnTop`, `MinimizeRestore`, `AppWindowSwitcher`, `PopupBlocker`) | ✅ Hoàn thành | [M2-overlay-window.md](milestones/M2-overlay-window.md) |
| **M3** | Âm thanh (`Volume`, `MicMute`, `AudioSwitcher`), Màn hình (`Brightness`, `ScreenOff`, `EyeCare`) & `LockManager` | ✅ Hoàn thành | [M3-audio-display-lock.md](milestones/M3-audio-display-lock.md) |
| **M4** | Chuyển bridge `ui/` (Settings, MiniApps, QuickNote, Translate), Migration `.ini`, Test & CI Build `.exe`/`.dmg` | ✅ Hoàn thành | [M4-ui-miniapps-release.md](milestones/M4-ui-miniapps-release.md) |

> **Phiên bản `v2.0.0` (nhánh `feat/rust-v2`, thư mục `gesturemouse-rs/`)** đã hoàn thành toàn bộ 4 chặng M1–M4 với `42/42` unit tests pass, `0` clippy warnings và pipeline CI/CD Windows & macOS tại `.github/workflows/rust-release.yml`.
