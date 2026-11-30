# 🚀 GestureMouse v1.2.0 - Nâng cấp AutoHotkey v2, Giao diện WebView2 & Bộ công cụ cửa sổ

> **Tiện ích Cử chỉ Chuột, Cuộn Siêu Tốc, Quản lý Cửa sổ & Khóa Thiết bị Cho Windows**

---

### 🌟 Điểm mới trong phiên bản v1.2.0 (What's New)

* **⚡ Chuyển đổi toàn diện sang AutoHotkey v2.0**:
  * Viết lại toàn bộ nhân ứng dụng trên nền tảng **AutoHotkey v2.0 (64-bit)** hiện đại, ổn định hơn, xử lý hook và tài nguyên GDI+ mượt mà hơn.
  * Tự động đóng gói tài nguyên WebView2 (`FileInstall`) và biểu tượng vào 1 file `.exe` độc lập có chữ ký số **UIAccess**.

* **🎨 Giao diện Cài đặt WebView2 (Fluent Design)**:
  * Làm mới hoàn toàn cửa sổ Cài đặt bằng **Microsoft Edge WebView2** hỗ trợ **Light / Dark mode**, tìm kiếm cài đặt nhanh (`Ctrl+F`), đổi ngôn ngữ **VI / EN** tức thì và bảng điều khiển nhanh (Quick Toggles).
  * Khởi tạo ngầm giúp mở cửa sổ cài đặt nhanh chóng và tiết kiệm RAM khi đóng.

* **🪟 Bộ tiện ích Cửa sổ & Thao tác nhanh**:
  * **Move & Resize Windows**: Di chuyển và thay đổi kích thước cửa sổ trực tiếp bằng phím bổ trợ (`Alt`/`Win`) + kéo chuột.
  * **App Window Switcher**: Chuyển đổi nhanh giữa các cửa sổ cùng ứng dụng với giao diện xem trước trực quan.
  * **Always on Top**: Ghim cửa sổ luôn nổi kèm viền sáng nhận diện.
  * **Minimize / Restore (LIFO)**: Thu nhỏ và phục hồi cửa sổ theo thứ tự gần nhất.
  * **Popup Blocker**: Tự động nhận diện và chặn các cửa sổ popup phiền phức từ phần mềm desktop.

* **🔒 Trung tâm Khóa (Lock Center) & Bảo mật**:
  * Hợp nhất **Khóa bàn phím/chuột**, **Khóa màn hình** và **Focus Lock** (`Ctrl+Alt+L`).
  * Hỗ trợ tự động khóa khi rảnh (Idle), tạm hoãn khóa khi đang phát video/toàn màn hình, hẹn giờ khóa và mở khóa bằng mã tự chọn hoặc Windows Auth.

* **🔊 Âm lượng, Độ sáng, Mic & Màn hình**:
  * Hỗ trợ cuộn chỉnh âm lượng trực tiếp tại **Taskbar** và sát mép phải/mép dưới màn hình.
  * Nâng cấp **OSD Độ sáng** dạng thanh trượt GDI+ hỗ trợ kéo trực tiếp, **Mic Mute** (Toggle / Push-to-Talk) và **Quick Screen Off**.

---

### 📥 Tải về (Downloads)

* **`GestureMouse.exe`** (~2.1 MB): File thực thi độc lập (Single-file Standalone), đã nhúng sẵn giao diện WebView2 và ký số UIAccess. Nhấp chuột phải vào icon khay hệ thống chọn **Cài đặt vào hệ thống (UIAccess)** để cuộn được cả Task Manager và ứng dụng quyền Admin.
* **`GestureMouse-v1.2.0-Portable.zip`** (~1.0 MB): Bản nén Portable kèm thư mục `ui/` chạy trực tiếp không cần giải nén tạm.

**Mã băm SHA256 (Checksums):**
* `GestureMouse.exe`: `4348E290E5D12131BD9B40C39D41333B928D8DC566F1C9CB49CACC664FBF54C7`
* `GestureMouse-v1.2.0-Portable.zip`: `21A493391A8422A0B9D4EC5E0BCAA02E9D9E9B5E77A845A061AF2B7C5335362A`
