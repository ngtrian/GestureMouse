# Chặng M1: Khung nền tảng, Input Hook & Gesture/Scroll

* **Mục tiêu:** Dựng xong bộ khung Rust + Tauri v2 chạy được trên Windows (và biên dịch sạch cho macOS), có System Tray song ngữ VI/EN, `InputHook` bắt sự kiện chuột/phím toàn cục, thực hiện được Gesture cơ bản và Kinetic Scroll.
* **Tag mục tiêu:** `v2.0.0-alpha.1`

---

## Danh sách Lát cắt Dọc (Vertical Slices)

### Lát cắt 1.1: Khởi tạo Cargo Workspace + Tauri v2 + System Tray
* **Phạm vi:** `Cargo.toml`, `crates/gm-core`, `crates/gm-platform`, `crates/gm-overlay`, `src-tauri` (Tray + Single-Instance) + `cargo test`.
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Người dùng mở app lần 2 khi app đang chạy nền → `tauri-plugin-single-instance` focus cửa sổ hiện có (hoặc mở QuickNote nếu truyền cờ `--quicknote`).
  * *3 điểm dễ gãy nhất:* (1) Đường dẫn resource icon tray khác nhau giữa dev và bundle `.exe`/`.app`; (2) Xung đột tên crate/workspace với thư mục AHK cũ nếu đặt cùng repo; (3) Tray menu không cập nhật ngay khi đổi ngôn ngữ.
* **Checklist thực thi:**
  - [x] Chốt cấu trúc thư mục Rust song song an toàn với bản AHK v2 hiện tại
  - [x] Tạo Cargo Workspace + `src-tauri` với `tauri-plugin-single-instance` và Tray cơ bản
  - [x] Chạy `cargo test --workspace && cargo clippy --workspace -- -D warnings` xanh
  - [x] `git commit` với thông điệp rõ ràng

### Lát cắt 1.2: Hệ thống Config, Migration `.ini`, i18n (VI/EN) & ExcludedApps
* **Phạm vi:** `contracts/config_schema.md` + `gm-core::config`, `gm-core::i18n`, `gm-core::hotkey` + Unit Tests.
* **Checklist thực thi:**
  - [x] Chốt schema `config.json` trong `contracts/config_schema.md`
  - [x] Code load/save `config.json` + đọc fallback từ `GestureMouse.ini` cũ
  - [x] Code bảng ngôn ngữ VI/EN và matcher `ExcludedApps` + Unit Tests
  - [x] Chạy test/clippy xanh + `git commit`

### Lát cắt 1.3: Triển khai `InputHook` & `InputInjector` (Windows & macOS)
* **Phạm vi:** `gm-platform` (`InputHook`, `InputInjector` traits + Win32 `WH_MOUSE_LL`/`WH_KEYBOARD_LL` + macOS `CGEventTap`).
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* macOS chưa cấp quyền Accessibility → `CGEventTapCreate` trả về `NULL`, app phải phát hiện và báo trạng thái rõ ràng thay vì crash hoặc im lặng.
  * *3 điểm dễ gãy nhất:* (1) Block callback hook quá lâu khiến Windows tự gỡ `WH_MOUSE_LL`; (2) Gửi sự kiện chuột giả lập (`SendInput` / `CGEventPost`) bị chính hook của app bắt lại gây vòng lặp vô hạn (cần gắn tag/extraInfo để bỏ qua sự kiện tự sinh); (3) Cửa sổ quyền Admin trên Windows không nhận hook từ tiến trình quyền thường.
* **Checklist thực thi:**
  - [ ] Code `gm-platform/windows` (hook + `SendInput` có đánh dấu `dwExtraInfo`)
  - [ ] Code `gm-platform/macos` (`CGEventTap` + hàm kiểm tra `AXIsProcessTrusted`)
  - [ ] Test chạy thực tế bắt sự kiện chuột phải trên Windows + kiểm tra biên dịch macOS
  - [ ] `git commit`

### Lát cắt 1.4: Gesture Recognizer, Kinetic Scroll & AutoScroll
* **Phạm vi:** `gm-core::gesture`, `gm-core::scroll` + nối vào luồng `InputHook` + Unit Tests.
* **Checklist thực thi:**
  - [ ] Port máy trạng thái quỹ đạo chuột (`L`, `LD`, `LU`, `R`, `RD`, `RU`) từ `Main.ahk`
  - [ ] Port thuật toán Kinetic Scroll (fling velocity) & AutoScroll
  - [ ] Viết Unit Tests cho các quỹ đạo gesture và tính toán quán tính
  - [ ] Chạy toàn bộ test/clippy xanh + tự rà `git diff` + `git commit`

---

## Phiếu Kiểm thử Thủ công (Dành cho Chủ dự án cuối chặng M1)
1. **Chuẩn bị:** Chạy `cargo tauri dev` trên Windows (và macOS nếu có máy test).
2. **Thao tác chính:**
   - Kiểm tra icon xuất hiện ở System Tray, bấm đổi ngôn ngữ VI/EN thấy menu Tray đổi theo.
   - Giữ chuột phải vẽ cử chỉ (`L`, `R`, `LU`, `LD`...) và thử Kinetic Scroll trên trình duyệt/trình soạn thảo.
   - Thử mở một ứng dụng nằm trong `ExcludedApps` để xác nhận gesture tự tạm ngưng.
3. **Tình huống khó (Edge Case):** Mở app lần 2 khi app đang chạy; thử vẽ cử chỉ rất nhanh hoặc hủy cử chỉ giữa chừng.
4. **Kết quả đạt yêu cầu:** Không khựng chuột, không bị lặp sự kiện tự sinh, Tray phản hồi tức thì.
