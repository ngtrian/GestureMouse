# Tôn chỉ Dự án (Principles)

> Dùng để quyết định nhanh khi các lựa chọn xung đột. Ngắn gọn, đo được, không hứa quá khả năng.

## 1. Các nguyên tắc cốt lõi (theo thứ tự ưu tiên)
1. **Nhanh & Mượt:** Mọi thao tác chính nằm trong ngân sách hiệu năng bên dưới; chậm hơn mục tiêu được tính là lỗi.
2. **Chắc chắn & Tin cậy:** Không mất dữ liệu người dùng, xử lý rõ ràng khi mất kết nối hoặc thiếu quyền.
3. **Gọn và nhẹ:** Không nhồi nhét tính năng thừa; mọi tính năng mới đều phải đi qua cổng `modular-guard`.
4. **Trung thực:** Nói rõ giới hạn của hệ thống, không hứa điều kỹ thuật không đảm bảo được.
5. **Dễ sử dụng:** Giao diện trực quan, chữ rõ ràng, thao tác ít bước để người không rành công nghệ cũng dùng được ngay.

## 2. Ngân sách hiệu năng (Chỉnh lại theo loại dự án)
| Thao tác | Mục tiêu gợi ý (Web / Windows) |
| :--- | :--- |
| Khởi động app đến khi sẵn sàng thao tác | `< 1,5 giây` |
| Mở màn hình / tải dữ liệu cục bộ | `< 300ms` |
| Phản hồi khi bấm nút thao tác chính | `< 100ms` |
| Tìm kiếm cục bộ | `< 200ms` |
| Cuộn danh sách dài / kéo thả | Mượt `60 fps`, không khựng |

## 3. 3 câu hỏi sàng lọc trước mỗi tính năng mới
1. Có phục vụ trực tiếp mục tiêu cốt lõi hoặc điểm khác biệt của sản phẩm không?
2. Có làm app nặng hơn, chậm hơn hoặc khó bảo trì đáng kể không?
3. Có phát sinh chi phí vận hành/hạ tầng vượt dự kiến không?

*(Nếu câu 1 là "Không" mà câu 2 hoặc 3 là "Có" → Hoãn hoặc bỏ).*
