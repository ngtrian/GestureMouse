---
name: db-migration-safe
description: Quy trình nâng cấp cấu trúc dữ liệu an toàn (PostgreSQL/Server DB hoặc SQLite/JSON/INI cục bộ trên Windows) có sao lưu, khả năng quay lui và tương thích ngược dữ liệu cũ. Dùng mỗi khi thêm hoặc sửa bảng, cột hoặc định dạng lưu trữ.
---

# Quy trình Nâng cấp Dữ liệu An toàn (DB & Local Storage Migration)

Chọn đúng nhánh tương ứng với công nghệ lưu trữ của dự án:

---

## Nhánh A: `[Server DB — PostgreSQL / MySQL]`
1. **Không sửa tay Database đang chạy:** Mọi thay đổi phải nằm trong file SQL đánh số thứ tự (ví dụ `goose`, `golang-migrate`, `prisma`, `alembic`).
2. **Đủ 2 chiều (`Up` và `Down`):**
   - Viết rõ câu lệnh nâng cấp và câu lệnh lùi lại tương ứng.
   - Ưu tiên thay đổi tương thích ngược: thêm cột mới có `DEFAULT` hoặc cho phép `NULL` trước; không xóa/đổi tên cột đang chạy ngay lập tức.
   - Nếu thêm cột phân loại/liên kết lên bảng lịch sử lớn, bắt buộc kèm bước **backfill an toàn** cho dữ liệu cũ.
   - Khi mở rộng loại dữ liệu có `CHECK constraint`, nhớ cập nhật constraint ở cả chiều `Up` và `Down`.
3. **Kiểm chứng cục bộ:** Chạy thử Migration trên DB test/dev và chạy toàn bộ Integration Test để xác nhận câu truy vấn khớp schema mới.

---

## Nhánh B: `[Windows Desktop / Local App — SQLite / JSON / INI / Registry]`
*(Dữ liệu nằm trực tiếp trên máy người dùng, nếu hỏng sẽ không thể khôi phục từ server — cần cẩn trọng hơn nữa).*
1. **Đánh số phiên bản Schema (`schema_version` / `config_version`):**
   - Mọi file cấu hình (JSON/INI) hoặc SQLite cục bộ phải lưu kèm số phiên bản hiện tại (ví dụ `version: 2`).
2. **Sao lưu tự động trước khi nâng cấp (Auto-Backup):**
   - Trước khi chạy hàm nâng cấp từ phiên bản cũ lên mới, bắt buộc copy file dữ liệu hiện tại thành bản dự phòng (ví dụ `data.db.bak-v1` hoặc `config.json.bak`) rồi mới ghi đè.
3. **Tương thích ngược & Giá trị mặc định an toàn:**
   - Khi đọc file cũ thiếu trường mới, code phải tự điền giá trị mặc định hợp lý thay vì crash.
   - Viết hàm nâng cấp theo từng bước tuần tự (`v1 -> v2 -> v3`) để người dùng nhảy cóc từ bản rất cũ lên bản mới nhất vẫn chạy đúng.
4. **Kiểm chứng với mẫu dữ liệu cũ:** Lưu ít nhất 1 file mẫu của phiên bản cũ trong thư mục test để đảm bảo bản mới đọc và nâng cấp thành công 100%.
