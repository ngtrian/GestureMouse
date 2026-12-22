# Kế hoạch Triển khai Theo Chặng (AutoHotkey v2 + WebView2)

> **Lưu ý:** Kế hoạch chuyển đổi sang Rust + Tauri v2 ([PLAN_RUST.md](../PLAN_RUST.md) và các file `docs/milestones/M*.md`) đã được **tạm dừng**; dự án tiếp tục phát triển và bảo trì trên nền tảng **AutoHotkey v2 + WebView2** (xem thêm [PLAN_V2.md](../PLAN_V2.md)).

## Các giai đoạn đã hoàn thành
- [x] **Giai đoạn A:** Khung lõi `Main.ahk`, `Language.ahk`, `Menu.ahk` và Settings WebView2 nền
- [x] **Giai đoạn B:** Tiện ích cửa sổ (`AlwaysOnTop`, `MoveResize`, `MinimizeRestore`)
- [x] **Giai đoạn C:** Tiện ích nâng cao (`AppWindowSwitcher`, `MicMute`, `ScreenOff`, `PopupBlocker`)
- [x] **Giai đoạn D:** Hệ thống Khóa (`LockManager`)

## Giai đoạn hiện tại: Hoàn thiện, Mở rộng MiniApp/QuickNote & Ổn định hệ thống
- [x] Kiến trúc Multi-Process Worker UI (`WorkerIPC.ahk`) + Settings/QuickNote/MiniApp WebView2
- [x] Bộ kiểm thử tự động JS cho trình soạn thảo QuickNote (`npm test` — `tests/*.test.mjs`)
- [ ] **Chặng M5:** Quick Note — Ổn định & Tách module ([M5-quicknote-stability.md](milestones/M5-quicknote-stability.md))
- [ ] **Chặng M6:** Quick Note — Nâng cấp Trải nghiệm UX ([M6-quicknote-ux.md](milestones/M6-quicknote-ux.md))
- [ ] Rà soát & sửa lỗi vận hành dài hạn (lỗi `Could not close the previous instance` khi reload/resume từ Sleep)
- [ ] Kiểm thử hồi quy toàn app (song ngữ VI/EN, đa màn hình DPI cao, Sleep/Wake, UIAccess)
- [ ] Đóng gói & Phát hành bản cập nhật mới khi chốt mốc
