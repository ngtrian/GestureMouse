# Chặng `[M<số>]`: `[Tên chặng]`

* **Mục tiêu:** `[Mô tả ngắn gọn giá trị mang lại cho người dùng sau chặng này]`
* **Tag mục tiêu:** `v0.1.0`

---

## Danh sách Lát cắt Dọc (Vertical Slices)

### Lát cắt 1: `[Tên lát cắt]`
* **Phạm vi:** `[Backend/Core + UI/Client + Test]`
* **UI Spec (nếu có giao diện):**
  * *(a) Vị trí đặt nút/thành phần:* ...
  * *(b) Các trạng thái (Default / Loading / Empty / Error / Disabled):* ...
  * *(c) Vùng UI cũ tự đồng bộ theo:* ...
  * *(d) Kiểm tra không trùng nhãn:* ...
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* ...
  * *3 điểm dễ gãy nhất:* ...
* **Checklist thực thi:**
  - [ ] Cập nhật hợp đồng trong `contracts/` (nếu cần)
  - [ ] Code tầng Core/Backend + Unit/Integration Test
  - [ ] Code tầng UI/Frontend + Unit Test
  - [ ] Chạy toàn bộ test/linter xanh + tự rà `git diff`
  - [ ] `git commit` với thông điệp rõ ràng

---

## Phiếu Kiểm thử Thủ công (Dành cho Chủ dự án cuối chặng)
1. **Chuẩn bị:** `[Cách mở app / tạo dữ liệu mẫu]`
2. **Thao tác chính:** `[Bấm gì -> thấy gì]`
3. **Tình huống khó (Edge Case):** `[Ví dụ: ngắt mạng / nhập ký tự đặc biệt / thu phóng cửa sổ]`
4. **Kết quả đạt yêu cầu:** `[...]`
