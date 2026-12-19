---
name: ui-ux-audit
description: Quy trình kiểm toán UI/UX & Kiến trúc thông tin (IA): kiểm kê nút/menu, gom theo tác vụ người dùng, phân tầng hiển thị (Progressive Disclosure), kiểm tra đa màn hình và đối chiếu DESIGN_SYSTEM.md trước khi sửa giao diện.
---

# Quy trình Kiểm toán UI/UX & Quy hoạch Giao diện (UI/UX Audit)

Đóng vai **Kiến trúc sư UX độc lập** để giữ giao diện tối giản, ngăn nắp, dễ đọc và nhất quán với `docs/DESIGN_SYSTEM.md`.

## 1. Khi nào tự động kích hoạt?
Kích hoạt ngay **trước khi code** khi gặp 1 trong các dấu hiệu sau:
1. Người dùng phản ánh giao diện bị rối, chật chội, khó tìm tính năng hoặc lặp nút ở nhiều nơi.
2. Sắp thêm nhiều nút bấm, menu, tab mới hoặc một cụm tính năng mới vào màn hình chính.
3. Chuẩn bị thiết kế lại bố cục, menu chuột phải hoặc hộp thoại (Modal/Dialog) chính.

---

## 2. Quy trình 4 bước Kiến trúc thông tin (IA)

### Bước 1: Kiểm kê toàn bộ tính năng & Lối vào
- Liệt kê tất cả nút bấm, menu, tab, badge và hộp thoại đang hiển thị trên từng vùng màn hình.
- Gắn nhãn tần suất sử dụng thực tế: **Hàng ngày (80% tác vụ)** · **Thỉnh thoảng** · **Hiếm khi / Kỹ thuật**.
- Đánh dấu thẳng các **nút bị trùng lặp lối vào** hoặc **đứng sai ngữ cảnh**.

### Bước 2: Gom nhóm theo Tác vụ Người dùng
- Phân bổ lại theo thói quen sử dụng của người dùng thật (thay vì chia theo cấu trúc code của lập trình viên):
  - *Điều hướng chính:* Thanh điều hướng bên trái (Desktop) hoặc thanh dưới cùng (Mobile).
  - *Thao tác cốt lõi:* Vùng làm việc trung tâm + thanh công cụ chính.
  - *Tiện ích phụ:* Menu `...` hoặc menu chuột phải (chia nhóm có vạch ngăn cách).
  - *Cài đặt & Nâng cao:* Gom vào cửa sổ Cài đặt chia tab rõ ràng.

### Bước 3: Hiển thị phân tầng (Progressive Disclosure)
- **Mặt tiền tối giản:** Mỗi thanh tiêu đề chỉ giữ **3–5 thao tác thường xuyên nhất** hoặc khẩn cấp theo ngữ cảnh.
- **Ẩn đúng chỗ:** Đưa các thao tác ít dùng vào menu `...`, menu chuột phải hoặc Tab Cài đặt.
- **Nhãn rõ ràng:** Người mới hoặc người lớn tuổi nhìn vào hiểu ngay bấm nút đó sẽ làm gì; không dùng thuật ngữ kỹ thuật làm tên nút.

### Bước 4: Kiểm tra Môi trường Hiển thị
- **Nhánh `[Web App]`:** Kiểm tra cả Desktop (1280px+) lẫn Mobile (360px–390px), không tràn ngang, vùng chạm tối thiểu `40x40px`, tương phản chữ rõ ràng.
- **Nhánh `[Windows Desktop]`:** Kiểm tra kéo giãn cửa sổ (kích thước tối thiểu không bị che nút), **tỷ lệ DPI/Scale màn hình (100%, 125%, 150%)**, điều hướng bằng phím tắt (`Tab`, `Esc`, `Enter`), và trạng thái khay hệ thống (System Tray) nếu có.
