# Quy chuẩn Thiết kế Giao diện (Design System)

> Mọi màn hình mới hoặc chỉnh sửa UI đều phải đối chiếu tài liệu này để giữ sự đồng nhất.

## 1. Định hướng thẩm mỹ & Mật độ
* **Phong cách:** `[Ví dụ: Tối giản, sạch sẽ, ưu tiên nội dung / hoặc Native Windows Fluent Design]`
* **Chế độ màu:** `[Light Mode mặc định / Hỗ trợ Dark Mode]`

## 2. Bảng màu chuẩn (Design Tokens)
| Vai trò | Mã màu (Light) | Mã màu (Dark - nếu có) | Ghi chú sử dụng |
| :--- | :--- | :--- | :--- |
| Nền chính (Background) | `#FFFFFF` | `#121212` | Nền vùng làm việc |
| Nền phụ (Surface / Sidebar) | `#F5F6F8` | `#1E1E1E` | Thanh bên, thẻ |
| Màu nhấn chính (Primary) | `#0068FF` | `#3B82F6` | Nút hành động chính |
| Chữ chính (Text Primary) | `#111827` | `#F3F4F6` | Tiêu đề, nội dung |
| Chữ phụ (Text Muted) | `#6B7280` | `#9CA3AF` | Mô tả, thời gian |
| Cảnh báo / Lỗi (Danger) | `#DC2626` | `#EF4444` | Nút xóa, thông báo lỗi |

## 3. Kiểu chữ, Khoảng cách & Bo góc
* **Font chữ:** `[Ví dụ: Inter / Segoe UI / System Font]`
* **Cỡ chữ tối thiểu cho nội dung chính:** `14px` (không dùng chữ quá nhỏ gây khó đọc).
* **Bo góc chuẩn:** Nút bấm `8px`, Thẻ/Hộp thoại `12px`.

## 4. 5 Trạng thái UI bắt buộc cho mọi màn hình/thành phần
Khi thiết kế tính năng mới, luôn kiểm tra đủ 5 trạng thái:
1. **Bình thường (Default)**
2. **Đang tải (Loading / Skeleton)**
3. **Trống dữ liệu (Empty State — kèm hướng dẫn ngắn gọn)**
4. **Lỗi (Error State — thông báo dễ hiểu + nút Thử lại)**
5. **Bị khóa / Vô hiệu hóa (Disabled)**
