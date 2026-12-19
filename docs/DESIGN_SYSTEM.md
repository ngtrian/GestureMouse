# Quy chuẩn Thiết kế Giao diện (Design System)

> Mọi màn hình mới hoặc chỉnh sửa UI đều phải đối chiếu tài liệu này để giữ sự đồng nhất với bộ giao diện hiện có trong `ui/`.

## 1. Định hướng thẩm mỹ & Mật độ
* **Phong cách:** Hiện đại, gọn gàng kiểu Desktop Utility (tham chiếu Fluent Design trên Windows & macOS native settings), giữ nguyên ngôn ngữ thiết kế của `ui/settings.css` và `ui/miniapp-dashboard.css`.
* **Chế độ màu:** Hỗ trợ Light Mode & Dark Mode đồng bộ theo theme hệ thống hoặc tùy chọn người dùng.

## 2. Bảng màu chuẩn (Design Tokens)
| Vai trò | Mã màu (Light) | Mã màu (Dark) | Ghi chú sử dụng |
| :--- | :--- | :--- | :--- |
| Nền chính (Background) | `#FFFFFF` | `#121212` | Nền vùng làm việc chính |
| Nền phụ (Surface / Sidebar) | `#F5F6F8` | `#1E1E1E` | Sidebar, thẻ cài đặt, thanh công cụ |
| Màu nhấn chính (Primary) | `#0068FF` | `#3B82F6` | Nút hành động chính, trạng thái bật (Toggle) |
| Chữ chính (Text Primary) | `#111827` | `#F3F4F6` | Tiêu đề, nhãn tùy chọn |
| Chữ phụ (Text Muted) | `#6B7280` | `#9CA3AF` | Mô tả phụ, phím tắt gợi ý |
| Cảnh báo / Lỗi (Danger) | `#DC2626` | `#EF4444` | Nút xóa rule/ghi chú, cảnh báo thiếu quyền |

## 3. Kiểu chữ, Khoảng cách & Bo góc
* **Font chữ:** System font stack (`-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif`) để hiển thị tự nhiên trên cả Windows và macOS.
* **Cỡ chữ tối thiểu cho nội dung chính:** `13px–14px`.
* **Bo góc chuẩn:** Nút bấm `8px`, Thẻ/Hộp thoại `12px`, Overlay OSD `10–12px`.

## 4. 5 Trạng thái UI bắt buộc cho mọi màn hình/thành phần
Khi thêm hoặc cập nhật màn hình (Settings, ExcludedApps, PopupBlocker, QuickNote, Onboarding quyền macOS), luôn kiểm tra đủ 5 trạng thái:
1. **Bình thường (Default)**
2. **Đang tải (Loading / Skeleton)**
3. **Trống dữ liệu (Empty State — kèm hướng dẫn ngắn gọn)**
4. **Lỗi (Error State — thông báo dễ hiểu + nút Thử lại)**
5. **Bị khóa / Thiếu quyền (Disabled / Permission Required — kèm nút mở Cài đặt hệ thống trên macOS hoặc cấp quyền Admin trên Windows)**
