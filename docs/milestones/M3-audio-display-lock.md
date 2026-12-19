# Chặng M3: Âm thanh, Màn hình & Hệ thống Khóa

* **Mục tiêu:** Hoàn thiện nhóm điều khiển phần cứng/hệ thống (`Volume`, `MicMute`, `AudioSwitcher`, `Brightness`, `ScreenOff`, `EyeCare`) và hệ thống bảo vệ (`LockManager`) trên cả Windows và macOS.
* **Tag mục tiêu:** `v2.0.0-beta.1`

---

## Danh sách Lát cắt Dọc (Vertical Slices)

### Lát cắt 3.1: Port `Volume`, `MicMute` (Toggle/PTT + OSD + Badge) & `AudioSwitcher`
* **Phạm vi:** `gm-platform::AudioController` (Windows WASAPI COM / macOS CoreAudio) + `gm-overlay` (Volume OSD, Mic OSD & Floating Mic Badge).
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Người dùng rút tai nghe / đổi thiết bị âm thanh mặc định khi app đang chạy → lắng nghe sự kiện thay đổi thiết bị để tự cập nhật lại endpoint thay vì giữ con trỏ COM/AudioDeviceID cũ.
  * *3 điểm dễ gãy nhất:* (1) Rò rỉ hoặc lỗi COM Apartment (`CoInitializeEx`) trên luồng Rust khi gọi WASAPI; (2) Chế độ Push-to-Talk (PTT) bị kẹt trạng thái mở mic nếu cửa sổ khác cướp focus hoặc nhả phím ngoài phạm vi; (3) Cuộn chuột chỉnh âm lượng trên thanh Taskbar/Menu Bar bị xung đột với cuộn cửa sổ bên dưới.
* **Checklist thực thi:**
  - [ ] Triển khai `AudioController` trên Windows (WASAPI: master volume, mic mute, enumerate & switch audio output)
  - [ ] Triển khai `AudioController` trên macOS (CoreAudio)
  - [ ] Nối Volume gesture/taskbar scroll + MicMute (Toggle/PTT + âm báo + OSD + Badge) + AudioSwitcher
  - [ ] Chạy `cargo test --workspace && cargo clippy --workspace -- -D warnings` xanh + `git commit`

### Lát cắt 3.2: Port `Brightness`, `ScreenOff` & `EyeCare`
* **Phạm vi:** `gm-platform::DisplayController` & `SystemPower` (Win32 DDC-CI/WMI/Gamma/SC_MONITORPOWER & macOS DisplayServices/IOKit/pmset) + `gm-overlay` (EyeCare night tint & break reminder).
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Màn hình rời trên PC/Mac không hỗ trợ DDC/CI → fallback sang chỉnh độ sáng phần mềm (overlay dim) hoặc thông báo rõ thiết bị không hỗ trợ phần cứng.
  * *3 điểm dễ gãy nhất:* (1) Gửi lệnh `SC_MONITORPOWER` tắt màn hình khi người dùng vừa nhấc chuột khiến màn hình bật lại ngay lập tức (cần delay ngắn ~300–500ms); (2) Bộ lọc `EyeCare` (Gamma Ramp / Overlay) không khôi phục về mặc định khi thoát app hoặc Sleep/Wake; (3) Đọc/ghi độ sáng DDC/CI quá chậm gây block luồng UI (phải chạy async/background thread).
* **Checklist thực thi:**
  - [ ] Triển khai `DisplayController` trên Windows (WMI laptop + DDC/CI monitor + ScreenOff + Gamma/Overlay EyeCare)
  - [ ] Triển khai `DisplayController` trên macOS (`DisplayServices` / `IOKit` + `pmset displaysleepnow` + Overlay EyeCare)
  - [ ] Port bộ đếm nhắc nghỉ mắt `EyeCare` và khôi phục trạng thái khi Sleep/Wake
  - [ ] Chạy test/clippy xanh + `git commit`

### Lát cắt 3.3: Port `LockManager` (Khóa Phím/Chuột, Focus Lock, Idle & Mở khóa)
* **Phạm vi:** `gm-core::lock` + `gm-platform::InputHook` & `SystemPower` + `gm-overlay` (Lock Center, Countdown/Toast Banner, màn hình nhập mã mở khóa).
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Người dùng quên mã mở khóa hoặc hệ thống bị kẹt khi đang khóa toàn bộ chuột/phím → luôn giữ tổ hợp thoát khẩn cấp (`Ctrl+Alt+Del` trên Windows không thể và không được phép chặn; hỗ trợ xác thực hệ thống Windows Hello / Touch ID hoặc fallback an toàn).
  * *3 điểm dễ gãy nhất:* (1) Lỡ khóa luôn cả sự kiện bàn phím dùng để gõ mã mở khóa; (2) Idle timer đếm sai khi người dùng đang xem video toàn màn hình hoặc gọi video (cần tùy chọn kiểm tra media/execution state); (3) Ngăn tắt màn hình/Sleep khi khóa không giải phóng `SetThreadExecutionState` / `IOPMAssertion` lúc mở khóa.
* **Checklist thực thi:**
  - [ ] Port state machine `LockManager` (Full Lock, Focus Lock, Idle auto-lock, mã mở khóa băm an toàn) vào `gm-core::lock`
  - [ ] Nối `InputHook` chế độ chặn toàn bộ sự kiện trừ luồng nhập mã mở khóa
  - [ ] Xây dựng UI Overlay cho Lock Center, Countdown Toast & Unlock prompt
  - [ ] Viết Unit Tests cho Lock state machine & kiểm thử tay các kịch bản khóa/mở khóa + `git commit`

---

## Phiếu Kiểm thử Thủ công (Dành cho Chủ dự án cuối chặng M3)
1. **Chuẩn bị:** Chạy `cargo tauri dev`.
2. **Thao tác chính:**
   - Tăng/giảm âm lượng bằng gesture/cuộn trên Taskbar; thử tắt/bật mic (Toggle và Push-to-Talk) kiểm tra OSD và Badge nổi.
   - Thử chuyển đổi thiết bị âm thanh đầu ra (`AudioSwitcher`).
   - Chỉnh độ sáng màn hình, test nút tắt màn hình nhanh (`ScreenOff`) và bật bộ lọc/nhắc nghỉ mắt (`EyeCare`).
   - Bấm `Ctrl+Alt+L` mở Lock Center, thử khóa phím/chuột, Focus Lock, và nhập mã mở khóa.
3. **Tình huống khó (Edge Case):** Rút tai nghe khi đang mở app; để máy tự ngủ (Sleep) rồi đánh thức khi đang bật `EyeCare` để kiểm tra màu màn hình khôi phục đúng.
4. **Kết quả đạt yêu cầu:** Không kẹt khóa chuột/phím, không rò rỉ âm thanh/gamma khi tắt app.
