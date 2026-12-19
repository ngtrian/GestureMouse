---
name: security-race-audit
description: Đóng vai AI soi lỗi độc lập (Security & Concurrency Auditor) rà soát lỗ hổng bảo mật và xung đột luồng trước khi chốt chặng hoặc khi chạm vào phân quyền, xác thực, upload, thực thi lệnh, lưu bí mật.
---

# Kiểm toán Bảo mật & Xung đột Luồng Độc lập

Khi được kích hoạt, hãy tạm gác vai trò người viết code và đóng vai **kẻ tấn công / người kiểm duyệt khắt khe** rà soát theo phần chung và nhánh môi trường phù hợp:

## 1. Phần Chung (Mọi dự án)
1. **Nhật ký sạch quyền riêng tư (Log Hygiene):**
   - Kiểm tra toàn bộ câu lệnh log: tuyệt đối không in ra mật khẩu, Token, OTP, API Key, hoặc dữ liệu nhạy cảm của người dùng.
2. **Xung đột luồng & Tài nguyên dùng chung (Race Conditions):**
   - Rà soát biến RAM chia sẻ giữa nhiều luồng/goroutine/worker (bộ nhớ đệm, danh sách kết nối, bộ đếm) phải có khóa đồng bộ (`Mutex` / `Channel` / `Lock`) hoặc cơ chế an toàn luồng.
3. **Kiểm tra đầu vào & Giới hạn tài nguyên:**
   - Mọi dữ liệu từ bên ngoài (người dùng, file tải lên, API ngoài) đều phải kiểm tra định dạng, độ dài, dung lượng tối đa trước khi xử lý.

---

## 2. Nhánh `[Web / Backend API]`
1. **Chống đọc trộm dữ liệu (IDOR):**
   - Mọi API đọc/sửa/xóa đều phải kiểm tra quyền sở hữu/thành viên dựa trên `user_id` lấy từ Token đã xác thực, **không bao giờ tin `user_id` hay quyền do Client tự gửi lên**.
2. **Bảo mật Web, Cookie & Chống XSS:**
   - Token nhạy cảm lưu trong `HttpOnly` Cookie (`SameSite`, `Secure` trên HTTPS).
   - Không render HTML thô chưa làm sạch (`dangerouslySetInnerHTML`), link ngoài chỉ cho phép `http://` hoặc `https://` kèm `rel="noopener noreferrer"`.
   - Kiểm tra cấu hình `Origin` cho CORS và WebSocket.
3. **Chống SSRF khi tải URL ngoài:**
   - Nếu Backend tải dữ liệu từ URL người dùng nhập, bắt buộc chặn dải IP nội bộ/loopback (`localhost`, `127.0.0.0/8`, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.0.0/16`), giới hạn timeout ngắn và dung lượng đọc tối đa.
4. **Chống spam (Rate Limit):**
   - Có Rate Limit cho đăng nhập, OTP, gửi yêu cầu liên tục và upload.

---

## 3. Nhánh `[Windows Desktop / Local App]`
1. **Chống chèn lệnh hệ thống (Command Injection):**
   - Khi gọi CMD, PowerShell hoặc tiến trình ngoài, truyền tham số dạng mảng/tách biệt thay vì nối chuỗi lệnh thô từ dữ liệu người dùng hoặc tên file.
2. **Chống vượt thư mục (Path Traversal) & Khóa file:**
   - Khi ghép đường dẫn lưu file từ tên file ngoài, kiểm tra chuẩn hóa đường dẫn (`Path.GetFullPath` / `filepath.Clean`) để đảm bảo không thoát ra ngoài thư mục đích (`..\`).
   - Đóng mở file đúng cách (dùng `using` / `defer` / `try-finally`) để không làm kẹt file lock trên Windows.
3. **Lưu trữ bí mật trên máy (Secret Storage):**
   - API Key, Token đăng nhập, mật khẩu không được lưu dạng chữ rõ (plain text) trong file `.ini`/`.json` nếu có thể dùng **Windows Credential Manager / DPAPI** hoặc mã hóa bảo vệ theo người dùng Windows.
4. **Nguyên tắc quyền tối thiểu (Least Privilege / UAC):**
   - App chỉ chạy dưới quyền User thường, lưu dữ liệu vào `%AppData%` hoặc `%LocalAppData%` thay vì đòi quyền Administrator hoặc ghi vào `Program Files`.

---

## 4. Báo cáo kết quả
* Liệt kê ngắn gọn các điểm **Đã đạt** và các rủi ro **Cần vá ngay** (phân mức **Cao / Trung bình / Thấp**) trước khi chốt mốc Git.
