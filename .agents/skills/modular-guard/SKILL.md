---
name: modular-guard
description: Quy trình kiểm soát phình to mã nguồn, giữ ranh giới 3 lớp, kiến trúc cắm rút (Extension Points) và tối ưu hiệu năng trước khi thêm tính năng mới hoặc khi tách dần file lớn.
---

# Quy trình Bảo vệ Cấu trúc Module & Hiệu năng (Modular Guard)

Áp dụng **tiêu chí mềm theo vai trò và ranh giới tính năng**, kết hợp **ngưỡng cảnh báo 800 dòng & khóa trần file > 1.000 dòng** cho file code chạy thật (không áp dụng cho file test và tránh xé vụn file nhỏ máy móc).

## 1. Khi nào tự động kích hoạt?
Kích hoạt ngay **trước khi viết code tính năng mới** nếu gặp 1 trong 4 dấu hiệu sau:
1. **File ôm nhiều vai trò hoặc chạm ngưỡng phình to:** File đích đang gánh nhiều trách nhiệm, **vượt đèn vàng 800 dòng**, hoặc **khóa trần > 1.000 dòng**. Với nhóm khóa trần, **cấm nhét thêm tính năng mới trực tiếp** — phải rút cụm liên quan ra file riêng trước.
2. **Thêm khối tính năng độc lập hoặc nặng:** Các module lớn/phụ trợ có thể tách riêng (và `lazy load` trên Web hoặc nạp động trên Desktop).
3. **Phát sinh `if/else` rải rác theo loại dữ liệu / hành động:** Thêm loại hiển thị hoặc hành động mới có nguy cơ làm phình hàm điều phối trung tâm.
4. **Dấu hiệu chậm hoặc test ì:** State đặt quá cao khiến thay đổi nhỏ làm vẽ lại toàn bộ màn hình, hoặc file test quá cồng kềnh.

---

## 2. Quy trình 4 bước thực thi an toàn

### Bước 1: Kiểm tra ranh giới & Lập điểm tách (Không đổi hành vi)
- Xác định rõ phần nào là **lõi dùng chung** và phần nào là **tính năng độc lập**.
- Nếu file đích đã ôm quá nhiều vai trò, **tách vùng liên quan ra trước** thành module con có ranh giới rõ ràng (làm gọn trong 1 bước, không đại tu lan man sang phần khác).

### Bước 2: Thiết kế theo dạng "Cắm rút" & Ranh giới 3 lớp
- **Ranh giới 3 lớp (để AI mở đúng file, không đọc lan man):**
  1. *Lớp Giao diện (UI / View):* Chỉ lo hiển thị và nhận thao tác bấm; không nhét xử lý mạng, đọc ghi file hay tính toán nặng vào đây.
  2. *Lớp Điều phối (Hooks / Controllers / Services):* Quản lý trạng thái, luồng nghiệp vụ, tách theo từng mảng chức năng.
  3. *Lớp Lõi & Lưu trữ (Core / Store / Repository):* Chỉ lo đọc/ghi DB, File hoặc gọi API/hệ thống.
- **1 mẫu chuẩn cho mỗi loại việc:** Thống nhất 1 kiểu viết API/Service và 1 kiểu Component/Widget để tránh tự chế biến thể thứ 2.
- **Không để đồ thừa:** Tự dọn sạch import/biến/file nháp phát sinh trong đợt sửa; nếu thấy code chết cũ không liên quan, báo lại chủ dự án chứ không tự xóa nhầm.
- **Cơ chế cắm rút (Registry/Map):** Khi thêm biến thể mới (loại thẻ, loại plugin, lệnh mới...), tách thành file riêng và đăng ký qua bảng ánh xạ (`Map`/`Registry`) thay vì viết `if/else` dài.

### Bước 3: Bảo vệ Tốc độ & Độ mượt (Performance Guard)
- Kiểm tra ngân sách hiệu năng trong `docs/PRINCIPLES.md`.
- Đặt state sát nơi sử dụng để tránh re-render / vẽ lại toàn màn hình không cần thiết.
- Không chặn luồng giao diện (UI Thread) khi đọc file lớn, gọi mạng hoặc chạy tác vụ nền (dùng async/worker/thread riêng).

### Bước 4: Xác nhận Xanh trước khi thêm mới
- Sau khi tách module xong, chạy lại bộ test hiện có để đảm bảo **0 lỗi hồi quy** rồi mới bắt đầu viết tính năng mới.
