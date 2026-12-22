# Chặng `M6`: Quick Note — Nâng cấp Trải nghiệm Dùng Sướng Tay (UX)

* **Mục tiêu:** Biến Quick Note thành công cụ ghi chú tức thì tốc độ cao: mở là gõ, gõ tắt Markdown mượt với bộ gõ tiếng Việt, tìm kiếm/lọc tức thì và Popout Ghost Opacity chuẩn đa màn hình DPI cao.

---

## Danh sách Lát cắt Dọc (Vertical Slices)

### Lát cắt 2.1: Zero-Latency Capture & Auto-Focus
* **Phạm vi:** Tự động focus vào vùng nhập khi mở Quick Note; phím tắt `Esc` thoát tìm kiếm/ẩn cửa sổ; thêm Quick Capture toàn cục từ văn bản đang bôi đen ở app khác.
* **Checklist thực thi:**
  - [ ] Auto-focus vào editor hoặc composer khi `ShowStickyNote()`.
  - [ ] Hỗ trợ Quick Capture (Copy selection an toàn không làm mất clipboard cũ -> tạo note mới hoặc nối vào note ghim + hiện toast).
  - [ ] Kiểm tra đa app + `git commit`.

### Lát cắt 2.2: Markdown Shortcuts & Checklist Thông minh
* **Phạm vi:** Gõ tắt `- `, `[] `, `# `, ```` ``` ```` ngay trong `ui/note-editor.js` (có guard IME tiếng Việt); tùy chọn tự đẩy mục đã tick xuống cuối; nút Copy sạch (Plain Text / Markdown).
* **Checklist thực thi:**
  - [ ] Cài đặt Markdown shortcuts có IME composition guard trong `ui/note-editor.js`.
  - [ ] Thêm tùy chọn sort mục đã tick xuống cuối checklist + Copy Plain Text / Markdown.
  - [ ] Bổ sung unit test vào `tests/note-editor.test.mjs`, chạy `npm test` xanh + `git commit`.

### Lát cắt 2.3: Tìm kiếm Tức thì & Bộ lọc Nhanh
* **Phạm vi:** Thanh tìm kiếm (`Ctrl+F`) highlight từ khóa realtime, lọc theo *Đang ghim / Có checklist / Có ảnh / Màu*; phím tắt `Ctrl+N` và mũi tên điều hướng.
* **Checklist thực thi:**
  - [ ] UI thanh tìm kiếm & chip lọc nhanh + phím tắt điều hướng.
  - [ ] Unit test cho hàm lọc/tìm kiếm JS, chạy `npm test` xanh + `git commit`.

### Lát cắt 2.4: Popout Ghost Opacity & Đa màn hình DPI
* **Phạm vi:** Tự làm mờ nhẹ cửa sổ Popout khi không focus (rê chuột/click vào rõ 100%) và lưu/khôi phục vị trí chuẩn DPI đa màn hình.
* **Checklist thực thi:**
  - [ ] Thêm toggle Ghost Opacity trên thanh tiêu đề Popout + `WinSetTransparent` mượt.
  - [ ] Chuẩn hóa lưu/khôi phục tọa độ theo màn hình DPI cao.
  - [ ] Kiểm thử thủ công đa màn hình + `git commit`.

---

## Phiếu Kiểm thử Thủ công (Cuối chặng M6)
1. **Chuẩn bị:** Bật bộ gõ tiếng Việt (EVKey/UniKey), mở trình duyệt/trình soạn thảo khác và mở Quick Note.
2. **Thao tác chính:** Bôi đen đoạn text ở trình duyệt bấm Quick Capture; gõ `- `, `[] `, `# ` bằng tiếng Việt có dấu; nhấn `Ctrl+F` tìm kiếm; bật Ghost Opacity trên Popout.
3. **Tình huống khó:** Gõ tiếng Việt có dấu ngay sau prefix `- ` / `[] ` (không được mất dấu); kéo Popout giữa 2 màn hình DPI khác nhau (100% và 125%/150%).
4. **Kết quả đạt yêu cầu:** Phản hồi tức thì, không mất dấu tiếng Việt, `npm test` xanh 100%.
