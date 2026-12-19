# Hợp đồng Giao tiếp (Contracts-First)

Thư mục này là **nguồn chân lý duy nhất** cho mọi giao tiếp dữ liệu trong dự án. Trước khi code Backend/Core hay Frontend/UI, cần chốt hợp đồng tại đây.

## 1. Quy ước chung
* **Đặt tên trường:** Thống nhất dùng `snake_case` (hoặc `camelCase` nếu toàn bộ dự án dùng JS/TS, nhưng tuyệt đối không trộn cả hai).
* **Tương thích ngược:** Khi nâng cấp phiên bản, chỉ **thêm trường tùy chọn mới**, không tự ý đổi tên hoặc xóa trường cũ đang chạy.

## 2. Cấu trúc gợi ý theo loại dự án
* **Với Web App / API:** Chia theo miền nghiệp vụ (`auth.md`, `users.md`, `orders.md`...) ghi rõ Method, Endpoint, Request JSON, Response JSON, Mã lỗi và Sự kiện WebSocket.
* **Với Windows Desktop / Local App:** Ghi rõ cấu trúc **Lệnh IPC** (giữa UI và Core nếu có), **Schema file cấu hình/SQLite** (`config_schema.md`), hoặc **Định dạng dữ liệu xuất/nhập**.
