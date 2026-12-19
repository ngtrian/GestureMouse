---
name: milestone-handoff
description: Quy trình kết thúc và bàn giao một chặng phát triển: chạy kiểm tra toàn diện, rà tài liệu & giao diện, soạn Phiếu kiểm thử thủ công 5-10 bước dễ hiểu, chốt mốc Git và đề xuất bài học /learn.
---

# Bàn giao & Chốt mốc Chặng (Milestone Handoff)

Thực hiện khi hoàn thành tất cả lát cắt trong một chặng:

1. **Kiểm tra tự động & Rà soát chất lượng cuối chặng:**
   - **Nhánh `[Web / Backend]`:** Chạy toàn bộ test Backend, Type-check, Linter, Build Frontend và Playwright E2E bao phủ các luồng trọng tâm mới trên trình duyệt thật (kết nối DB/Backend thật) trước khi gắn tag.
   - **Nhánh `[Windows Desktop / Local App]`:** Chạy toàn bộ Unit Test, Linter, Build sạch ra file chạy thật (`.exe` / installer) và kiểm tra khởi chạy trên tài khoản User thường (không cần quyền Admin nếu không bắt buộc).
   - Nếu chặng có đụng tới phân quyền, xác thực, lưu trữ nhạy cảm, đa luồng hoặc thực thi hệ thống, chạy qua skill `security-race-audit` trước khi bàn giao.
   - **Rà soát `docs/DEPLOYMENT_GUIDE.md` & `docs/TECH_STACK.md`:** Đối chiếu biến môi trường, cấu hình đóng gói hoặc thư viện mới phát sinh trong chặng để cập nhật kịp thời.
   - **Rà soát nhanh UI/UX cuối chặng:** Nếu có thêm nút bấm, menu, màn hình mới, đối chiếu nhanh với `docs/DESIGN_SYSTEM.md` và skill `ui-ux-audit` (mặt tiền gọn, không trùng lối vào, không vỡ bố cục).

2. **Cập nhật tài liệu tiến độ:**
   - Đánh dấu `[x]` đầy đủ trong `docs/IMPLEMENTATION_PLAN.md` và file milestone chi tiết (`docs/milestones/M*.md`).
   - Cập nhật `docs/ROADMAP.md`: chuyển chặng vừa xong vào bảng **Phiên bản đã phát hành (✅)** kèm tag Git.

3. **Soạn Phiếu kiểm thử thủ công (5–10 bước):**
   - Viết bằng ngôn ngữ đời thường, dễ bấm theo cho chủ dự án.
   - Ghi rõ: *Cách mở app*, *từng thao tác thử* (kèm 1–2 tình huống thực tế: với Web là tắt/bật mạng, mở 2 cửa sổ, test điện thoại; với Windows là đường dẫn có dấu/khoảng trắng, thu phóng DPI, tắt mở lại khi chạy ngầm), và *kết quả mong đợi*.

4. **Chốt mốc Git ("Save game"):**
   - Sau khi chủ dự án xác nhận chạy đạt, thực hiện `git add`, `git commit` và gắn tag mốc tương ứng (ví dụ `v0.1.0`, `v1.0.0`...).

5. **Đề xuất đúc kết bài học (`/learn`):**
   - Tự rà lại các lỗi thực tế hoặc vướng mắc vừa gặp trong chặng và đề xuất ngắn gọn bài học nên bổ sung để chủ dự án duyệt trước khi lưu.
