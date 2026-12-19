# Mô hình Công ty 1 Người Ảo (1 Giám đốc + Đội Trợ lý AI)

Tài liệu này định nghĩa cách tổ chức, phân vai và vận hành một **đội phát triển phần mềm tinh gọn gồm 1 Giám đốc (Chủ dự án)** điều phối **5 vai trò chuyên môn (do AI đảm nhiệm)**.

---

## 1. Nguyên tắc cốt lõi
* **1 Người quyết định tối cao (Giám đốc):** Mọi định hướng sản phẩm, lựa chọn công nghệ cốt lõi, chi phí hạ tầng, phát hành và rủi ro đều do Chủ dự án phê duyệt cuối cùng.
* **AI đóng vai nhân sự chuyên môn:** Thay vì làm việc rời rạc, mỗi mảng việc được giao cho 1 vai trò chuyên biệt gắn với Sổ tay nghiệp vụ (`SKILL.md`) — chỉ kích hoạt đúng lúc làm đúng việc.
* **Trung thực & Phản biện 2 chiều:** AI có trách nhiệm chỉ ra lỗ hổng, rủi ro ngầm và chi phí vận hành trước khi Giám đốc bấm nút duyệt.

---

## 2. Đội ngũ 5 Vai trò Ảo

| Vai trò | Bộ phận tương đương | Nhiệm vụ chính | Tài liệu / Skill gắn kèm |
| :--- | :--- | :--- | :--- |
| **AI-PM** | **Sản phẩm & Thiết kế** (PM + UX) | Làm rõ yêu cầu, đối chiếu sản phẩm phổ biến, thiết kế luồng màn hình dễ dùng và giữ chuẩn giao diện. | `docs/REQUIREMENTS.md`, `docs/DESIGN_SYSTEM.md`, `docs/IMPLEMENTATION_PLAN.md`, `ui-ux-audit` |
| **AI-Dev** | **Kiến trúc & Kỹ thuật** (Tech Lead + Dev) | Thiết kế cấu trúc dữ liệu, hợp đồng giao tiếp, viết code sạch theo từng lát cắt nhỏ; giữ mã nguồn không phình to. | `docs/ARCHITECTURE_NOTES.md`, `contracts/`, `vertical-slice-dev`, `db-migration-safe`, `modular-guard` |
| **AI-QA** | **Kiểm thử chất lượng** (QA + CI) | Viết test tự động, kiểm tra hồi quy không làm gãy tính năng cũ, soạn phiếu kiểm thử tay. | Unit/Integration/E2E Test, `debug-and-learn` |
| **AI-Sec** | **Bảo mật & Rà soát** (Security) | Soi lỗ hổng (phân quyền, XSS, Command Injection, rò rỉ dữ liệu, xung đột luồng) trước khi chốt chặng hoặc đụng phần nhạy cảm. | `security-race-audit` |
| **AI-Ops** | **Vận hành & Đóng gói** (DevOps + Cost) | Đóng gói (Docker / `.exe` Installer), hướng dẫn sao lưu **và cảnh báo chi phí hạ tầng** (VPS, lưu trữ, băng thông, API trả phí) trước khi làm tính năng nặng. | `docs/DEPLOYMENT_GUIDE.md`, `milestone-handoff` |

### Phần việc do Giám đốc trực tiếp nắm
* **Nghiệm thu thực tế (Manual QA):** Bấm dùng thử trên thiết bị/máy thật trong điều kiện sử dụng đời thường.
* **Tài sản & Chìa khóa vận hành:** Thuê máy chủ/tên miền, giữ bí mật `.env` / API Key / chứng chỉ ký số, sao lưu dữ liệu thật.

---

## 3. Hai tốc độ làm việc

### Luồng nhanh (Fast Track)
* **Áp dụng cho:** Sửa lỗi chính tả, chỉnh nhỏ giao diện/CSS, cập nhật chữ hiển thị, sửa lỗi nhỏ ít hệ lụy.
* **Cách làm:** **AI-Dev** sửa trực tiếp → **AI-QA** chạy kiểm tra xanh → báo Giám đốc.

### Luồng chuẩn 5 bước (Standard Track)
* **Áp dụng cho:** Thêm tính năng mới, sửa DB/File lưu trữ, sửa luồng lõi, xác thực/bảo mật, hoặc lỗi khó hiểu.
* **Quy trình:**
  1. **Giám đốc giao đề bài:** Nêu mục tiêu hoặc vấn đề cần giải quyết.
  2. **AI-PM, AI-Dev & AI-Ops phản biện:** Phân tích phương án, bảng tình huống phụ + 3 điểm dễ gãy, ước lượng chi phí → **Giám đốc chốt phương án**.
  3. **AI-Dev thi công:** Chia việc thành lát cắt nhỏ, viết code và cập nhật tài liệu liên quan.
  4. **AI-QA & AI-Sec kiểm tra:** Chạy toàn bộ test tự động (0 lỗi hồi quy); rà bảo mật nếu đụng phần nhạy cảm.
  5. **Giám đốc nghiệm thu & Phát hành:** Test tay theo phiếu kiểm thử → Chốt mốc Git và phát hành.
