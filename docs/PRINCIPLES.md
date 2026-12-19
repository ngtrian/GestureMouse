# Tôn chỉ Dự án (Principles)

> Dùng để quyết định nhanh khi các lựa chọn xung đột. Ngắn gọn, đo được, không hứa quá khả năng.

## 1. Các nguyên tắc cốt lõi (theo thứ tự ưu tiên)
1. **Độ trễ cực thấp & Mượt:** Mouse/Keyboard hook và Kinetic Scroll phải phản hồi tức thì, không làm khựng con trỏ chuột hay rớt khung hình.
2. **Chắc chắn & Tin cậy:** Không mất dữ liệu ghi chú (`QuickNote`) hay cấu hình người dùng; báo rõ ràng khi thiếu quyền hệ thống (đặc biệt Accessibility trên macOS hoặc Admin/UIAccess trên Windows).
3. **Gọn và nhẹ:** Tách biệt rõ lớp Core, Platform và UI theo `modular-guard`; không nhồi logic vào một file vượt quá 1.000 dòng.
4. **Trung thực về giới hạn OS:** Nói rõ khác biệt giữa Windows và macOS (ví dụ: giới hạn `AlwaysOnTop` đối với cửa sổ ứng dụng ngoài trên macOS), không hứa hẹn vượt rào API hệ điều hành.
5. **Dễ sử dụng:** Song ngữ Việt/Anh đầy đủ, cài đặt trực quan trên WebView, thao tác ít bước.

## 2. Ngân sách hiệu năng (GestureMouse — Rust + Tauri v2)
| Thao tác | Mục tiêu |
| :--- | :--- |
| Độ trễ xử lý mỗi sự kiện trong Input Hook (`WH_MOUSE_LL` / `CGEventTap`) | `< 2ms` (không block luồng OS) |
| Khởi động app đến khi Tray sẵn sàng & Hook hoạt động | `< 1,0 giây` |
| Mở cửa sổ Settings / QuickNote WebView | `< 300ms` |
| Phản hồi khi vẽ Gesture hoặc bấm Hotkey | `< 50ms` |
| Kinetic Scroll & AutoScroll | Mượt `60–120 fps`, không khựng |
| RAM nền khi thu gọn về Tray (không mở WebView) | Nhẹ nhất có thể (`~20–50MB`) |

## 3. 3 câu hỏi sàng lọc trước mỗi tính năng mới
1. Có phục vụ trực tiếp mục tiêu cốt lõi (cử chỉ chuột, quản lý cửa sổ, tiện ích nhanh trên desktop) không?
2. Có làm tăng độ trễ hook chuột/phím hoặc làm app nặng thêm đáng kể không?
3. Có hoạt động ổn định trên cả Windows và macOS (hoặc có phương án fallback rõ ràng) không?

*(Nếu câu 1 là "Không" mà câu 2 hoặc 3 là "Có" → Hoãn hoặc bỏ).*
