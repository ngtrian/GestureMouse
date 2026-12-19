# Chặng M2: Overlay & Quản lý Cửa sổ

* **Mục tiêu:** Xây dựng hệ thống cửa sổ nổi trong suốt (`gm-overlay`) và hoàn thiện toàn bộ bộ công cụ thao tác cửa sổ (`MoveResize`, `MinimizeRestore`, `AppWindowSwitcher`, `AlwaysOnTop`, `PopupBlocker`) hoạt động mượt trên Windows và macOS (tuân thủ giới hạn API từng OS).
* **Tag mục tiêu:** `v2.0.0-alpha.2`

---

## Danh sách Lát cắt Dọc (Vertical Slices)

### Lát cắt 2.1: Xây dựng `gm-overlay` (Transparent, Click-through, Non-focus)
* **Phạm vi:** `crates/gm-overlay` (Tauri overlay window hoặc native layered window Win32/NSWindow) + giao diện hiển thị Gesture Hint, OSD và Viền bo góc.
* **UI Spec:**
  * *(a) Vị trí đặt thành phần:* Gesture Hint xuất hiện tại góc dưới-giữa hoặc gần con trỏ; Viền `AlwaysOnTop` ôm sát bounding box của cửa sổ mục tiêu.
  * *(b) Các trạng thái:* Ẩn (mặc định, 0 CPU) / Đang hiển thị (fade-in mượt, tự ẩn sau timeout) / Vô hiệu hóa khi trong `ExcludedApps`.
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Màn hình phụ có scale DPI khác nhau (ví dụ 100% và 150%) → tọa độ overlay phải chuyển đổi đúng từ physical pixel sang logical pixel.
  * *3 điểm dễ gãy nhất:* (1) Cửa sổ overlay vô tình cướp focus của cửa sổ người dùng đang gõ; (2) Overlay chặn click chuột (`WS_EX_TRANSPARENT` / `ignoresMouseEvents = true` bị thiếu); (3) Viền `AlwaysOnTop` bị lệch khi cửa sổ mục tiêu kéo sang màn hình có DPI khác.
* **Checklist thực thi:**
  - [x] Triển khai `gm-overlay` hỗ trợ non-focus & click-through trên cả Windows và macOS
  - [x] Tích hợp Gesture Hint OSD khi vẽ cử chỉ từ M1
  - [x] Chạy `cargo test --workspace && cargo clippy --workspace -- -D warnings` xanh
  - [x] `git commit`

### Lát cắt 2.2: Port `MoveResize` & `MinimizeRestore` (LIFO Stack)
* **Phạm vi:** `gm-platform::WindowManager` (Win32 `SetWindowPos`/`ShowWindow` & macOS `AXUIElement`) + `gm-core` (state kéo/resize, Game Mode, LIFO stack).
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Cửa sổ đang phóng to (Maximized) khi dùng `MoveResize` → tự động Restore trước khi kéo hoặc bỏ qua tùy cấu hình; Game Mode bật → tắt `MoveResize` trong app toàn màn hình.
  * *3 điểm dễ gãy nhất:* (1) Kéo cửa sổ liên tục ở 120Hz gọi `AXUIElementSetAttributeValue` quá dày gây lag trên macOS (cần throttle/coalesce theo frame); (2) Cửa sổ bị thu nhỏ rồi đóng mất trước khi bấm Restore (cần kiểm tra cửa sổ còn tồn tại trước khi pop LIFO stack); (3) Cửa sổ hệ thống hoặc quyền Admin từ chối thao tác resize.
* **Checklist thực thi:**
  - [x] Triển khai `get_foreground_window`, `move_resize_window`, `minimize_window`, `restore_window` trong `gm-platform`
  - [x] Port logic chia vùng resize 3x3 và Game Mode + LIFO stack vào `gm-core`
  - [x] Viết Unit Tests cho LIFO stack & tính toán hình chữ nhật resize + kiểm thử tay trên Windows
  - [x] `git commit`

### Lát cắt 2.3: Port `AppWindowSwitcher`, `AlwaysOnTop` & `PopupBlocker`
* **Phạm vi:** `gm-platform::WindowManager` (`SetWinEventHook` Win32 / `AXObserver` macOS) + `gm-core::rules` (PopupBlocker rules & log) + `contracts/notes_rules_schema.md`.
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Trên macOS, `AlwaysOnTop` chỉ ghim được cửa sổ nội bộ GestureMouse (do giới hạn API công khai) → hiển thị thông báo rõ trong UI thay vì báo thành công giả.
  * *3 điểm dễ gãy nhất:* (1) `PopupBlocker` khớp nhầm hộp thoại hệ thống hoặc hộp thoại Save/Open quan trọng (cần whitelist mặc định); (2) `AppWindowSwitcher` bị kẹt trạng thái giữ phím `Alt`/`Cmd` khi người dùng chuyển app khác giữa chừng; (3) Viền `AlwaysOnTop` không tự ẩn khi cửa sổ được ghim bị thu nhỏ hoặc đóng.
* **Checklist thực thi:**
  - [x] Chốt schema rule `PopupBlocker` trong `contracts/notes_rules_schema.md`
  - [x] Port `AppWindowSwitcher` (chuyển cửa sổ cùng process/bundle ID)
  - [x] Port `AlwaysOnTop` (ghim + theo dõi di chuyển/thu nhỏ để cập nhật viền overlay)
  - [x] Port `PopupBlocker` (theo dõi cửa sổ mới tạo, khớp rule, ghi log) + Unit Tests
  - [x] Chạy test/clippy xanh + tự rà `git diff` + `git commit`

---

## Phiếu Kiểm thử Thủ công (Dành cho Chủ dự án cuối chặng M2)
1. **Chuẩn bị:** Chạy `cargo tauri dev`.
2. **Thao tác chính:**
   - Vẽ gesture thấy Gesture Hint OSD hiện mượt, không làm mất focus ô đang nhập liệu.
   - Giữ `Alt`/`Win` + kéo chuột trái để di chuyển cửa sổ, kéo chuột phải để resize ở các góc.
   - Bấm phím tắt `AlwaysOnTop` thấy viền bo góc bám sát cửa sổ khi kéo đi; thu nhỏ nhiều cửa sổ rồi bấm phím Restore thấy mở lại đúng thứ tự ngược lại (LIFO).
   - Bấm `Alt+\`` chuyển qua lại giữa các cửa sổ cùng ứng dụng; thử tạo rule `PopupBlocker` chặn một cửa sổ thử nghiệm.
3. **Tình huống khó (Edge Case):** Kéo cửa sổ qua lại giữa 2 màn hình khác độ phân giải/DPI; đóng một cửa sổ đang ghim `AlwaysOnTop` để kiểm tra viền overlay tự biến mất.
4. **Kết quả đạt yêu cầu:** Overlay không chặn click, không giật lag khi kéo cửa sổ.
