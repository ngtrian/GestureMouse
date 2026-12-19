---
name: vertical-slice-dev
description: Quy trình chuẩn khi xây dựng một tính năng hoặc lát cắt dọc mới (từ contracts -> Core/Backend + test -> UI/Frontend + test -> tự rà git diff -> cập nhật checklist). Dùng mỗi khi bắt đầu code một tính năng hoặc lát cắt mới.
---

# Quy trình Phát triển Lát cắt Dọc (Vertical Slice)

Tuân thủ đúng thứ tự 6 bước sau cho mỗi lát cắt nhỏ (áp dụng linh hoạt theo loại dự án khai báo ở `AGENTS.md`):

0. **Kiểm tra Ranh giới Module (`modular-guard`):**
   - Trước khi viết code, tự kiểm tra nhanh 4 dấu hiệu phình to/trộn vai trò (file vượt đèn vàng 800 dòng hoặc khóa trần >1.000 dòng, tính năng nặng cần tách module/`lazy load`, biến thể mới cần cơ chế cắm rút Registry/Map, hoặc state đặt quá cao gây chậm).
   - Nếu chạm vào file đã ôm quá nhiều vai trò, áp dụng `modular-guard` tách ngăn sạch sẽ và chạy xanh test cũ trước khi thêm code mới.

1. **Đối chiếu Hợp đồng (`contracts/`) & Chốt UI Spec:**
   - Đọc `docs/IMPLEMENTATION_PLAN.md` (hoặc `docs/milestones/M*.md`) để giữ đúng phạm vi lát cắt hiện tại, không làm lan sang lát cắt khác.
   - Tạo hoặc cập nhật hợp đồng giao tiếp (API/WebSocket/IPC/Schema dữ liệu) trong `contracts/` (thống nhất quy ước đặt tên trường, ví dụ `snake_case`).
   - **Chốt UI Spec (bắt buộc nếu có giao diện):** Ghi ngắn gọn 4 điểm trước khi code UI: *(a) Đặt nút/thành phần ở đâu*, *(b) Từng trạng thái (bình thường / đang tải / bị chặn / lỗi / trống) hiện – mờ (`disabled`) – ẩn gì*, *(c) Khi thao tác xong thì vùng UI nào phải tự đồng bộ theo*, *(d) Tránh trùng nhãn/ngữ nghĩa với nút khác đang có*.

2. **Tầng Lõi / Backend / Core (`backend/` hoặc `core/`):**
   - Nếu có thay đổi cấu trúc lưu trữ (DB hoặc File cấu hình/SQLite), dùng skill `db-migration-safe`.
   - Giữ log sạch (tuyệt đối không log mật khẩu, token, OTP hoặc dữ liệu nhạy cảm của người dùng).
   - Viết Unit Test cho logic thuần (nhiều ca biên).
   - **Nhánh `[Web / Backend API]`:** Viết Integration Test nối DB test thật + **AuthZ Matrix Test** (table-driven test đủ vai trò: *Chưa đăng nhập, Khách, Người ngoài, Thành viên, Bị chặn, Admin*) để khóa chặt IDOR.
   - **Nhánh `[Windows Desktop / Local App]`:** Kiểm tra xử lý đường dẫn có dấu tiếng Việt/khoảng trắng, quyền ghi file ở thư mục người dùng (`AppData`), và xử lý lỗi khi file đang bị khóa/thiếu quyền.

3. **Tầng Giao diện / Frontend / Client (`frontend/` hoặc `ui/`):**
   - Định nghĩa kiểu dữ liệu (Type/Model) khớp 100% với `contracts/`.
   - **Quy tắc đồng bộ mắt xích:** Khi thêm/sửa trường của thực thể cốt lõi, rà soát đồng bộ đủ các tầng: `Hợp đồng (contracts)` ↔ `Core/DB` ↔ `State trên RAM (Store)` ↔ `Bộ nhớ cục bộ (Local Storage / File / SQLite)`.
   - Tách logic xử lý khỏi giao diện để dễ viết Unit Test và giữ UI mượt.

4. **Cổng kiểm tra Chống hồi quy (Zero-Regression Gate) & Tự rà `git diff`:**
   - Giữ **tương thích ngược** với dữ liệu/API cũ (có thể giữ 1–2 mẫu payload/file cũ trong test để khóa bằng máy).
   - Chạy bộ kiểm tra phù hợp với phần vừa sửa (Linter, Type-check, Unit/Integration Test, Build). Với sửa nhẹ/đơn giản không cần chạy lại toàn bộ E2E nặng trên máy nếu đã có CI.
   - **Tự rà `git diff` (Senior Self-Review):** Kiểm tra 4 điểm trước khi commit: *(a) Không lặp logic*, *(b) Không nuốt lỗi âm thầm & đủ ca biên*, *(c) Không lọt log nhạy cảm*, *(d) Đúng ranh giới module*.
   - **Tự động kích hoạt `security-race-audit`** ngay trong lát cắt nếu đụng vào phân quyền, xác thực, tải URL ngoài, định dạng HTML/link, đa luồng/shared state, upload file, hoặc thực thi lệnh hệ thống/đường dẫn file.
   - Nếu có lỗi, tự đọc log và sửa tối đa 3–5 vòng; **tuyệt đối không xóa hoặc làm yếu test cũ để ép xanh**.

5. **Cập nhật Checklist, Lưu Git & Báo cáo ngắn:**
   - Đánh dấu `[x]` vào mục đã xong trong `docs/milestones/` hoặc `docs/IMPLEMENTATION_PLAN.md`.
   - Thực hiện `git commit` (và `git push` nếu có remote) với thông điệp rõ ràng, rồi báo cáo ngắn gọn cho chủ dự án duyệt bước tiếp theo.
