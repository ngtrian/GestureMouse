---
name: debug-and-learn
description: Quy trình sửa lỗi có hệ thống (phân loại mức độ -> tái hiện -> viết test bắt lỗi -> sửa tận gốc -> đúc kết bài học có kiểm soát). Dùng khi gặp lỗi khó, lỗi tái phát hoặc phản hồi lỗi từ người dùng.
---

# Quy trình Sửa lỗi & Đúc kết Bài học (Debug & Learn)

Khi gặp lỗi khó, lỗi tái phát hoặc sự cố từ người dùng thật:

0. **Phân loại mức độ & Mổ xẻ trước khi sửa (Bug Triage):**
   - **Lỗi nhỏ, rõ ràng, ít hệ lụy** (typo, lệch giao diện đơn lẻ): có thể sửa ngay và báo lại để giữ nhịp nhanh.
   - **Lỗi logic, luồng dữ liệu, đồng bộ, bảo mật hoặc hành vi khó hiểu:** **khoan vội sửa ngay**. Đọc code/log liên quan, mổ xẻ nguyên nhân gốc, rà soát các điểm liên quan có thể cùng gây lỗi, trình bày hướng xử lý để thống nhất với chủ dự án trước khi sửa.

1. **Tái hiện & Khoanh vùng:**
   - Xác định rõ lỗi xảy ra ở tầng nào (Hợp đồng dữ liệu, Core/Backend, Lưu trữ DB/File, hay Giao diện UI).
   - Không đoán mò sửa bừa; đọc log lỗi thực tế hoặc tái hiện bằng 1 kịch bản nhỏ.

2. **Viết bài test bắt đúng lỗi trước khi sửa (nếu có thể):**
   - Viết 1 Unit Test hoặc Integration Test mô phỏng đúng tình huống gây lỗi để thấy nó **ĐỎ**, chứng minh đã bắt đúng bệnh.

3. **Sửa tận gốc (tối đa 3–5 vòng thử):**
   - Sửa nguyên nhân gốc thay vì che triệu chứng.
   - Chạy lại toàn bộ test cũ + test mới để đảm bảo không sửa chỗ này hỏng chỗ khác.

4. **Đúc kết bài học & Tiến hóa Skill có kiểm soát (`Controlled Skill Evolution`):**
   - **Với bài học kỹ thuật nhỏ (1 dòng quy tắc):**
     - Bổ sung vào mục **Lưu ý kỹ thuật theo mảng** trong `docs/ARCHITECTURE_NOTES.md` (hoặc `AGENTS.md` nếu là nguyên tắc chung toàn dự án).
     - Giữ bài test vừa viết làm hàng rào vĩnh viễn và thông báo rõ 1 câu dễ hiểu cho chủ dự án.
   - **Với quy trình mới lặp đi lặp lại (cần tạo Skill mới hoặc nâng cấp lớn Skill trong `.agents/skills/`):**
     - **Tuyệt đối không tự ý tạo ngầm.** Trình bày đề xuất ngắn gọn theo 3 ý:
       1. *Tên & Mục đích Skill:* Giải quyết bài toán gì?
       2. *Khi nào tự kích hoạt:* Đụng đầu việc nào thì AI mở ra dùng?
       3. *Các bước chính:* Tóm tắt 3–4 bước bằng ngôn ngữ đời thường.
     - Chỉ khi chủ dự án đồng ý mới tạo hoặc cập nhật file `SKILL.md`.
