# Ghi chú Kiến trúc & Bài học Kỹ thuật (Architecture Notes)

## 1. Kiến trúc tổng thể & Ranh giới 3 lớp
* **Lớp Giao diện (UI):** `[Mô tả công nghệ & trách nhiệm]`
* **Lớp Điều phối (Controller / Hook / Service):** `[Mô tả trách nhiệm]`
* **Lớp Lõi & Lưu trữ (Core / DB / Local File):** `[Mô tả trách nhiệm]`

## 2. Các quyết định công nghệ quan trọng (ADR)
| Ngày | Vấn đề | Phương án đã chọn | Lý do & Đánh đổi |
| :--- | :--- | :--- | :--- |
| `[YYYY-MM-DD]` | `[Ví dụ: Lưu dữ liệu cục bộ]` | `[SQLite / JSON]` | `[Nhẹ, không cần cài thêm server]` |

---

## 3. Lưu ý kỹ thuật chi tiết theo từng mảng (Cập nhật từ `/learn`)
*(Ghi các bài học 1–2 dòng theo từng mảng như Auth, Lưu trữ, Giao diện, Đóng gói, Test để tránh lặp lại lỗi cũ mà không làm phình `AGENTS.md`).*

* **Lưu trữ / Migration:**
  * *(Chưa có)*
* **Giao diện / Trải nghiệm (UI/UX):**
  * *(Chưa có)*
* **Kiểm thử / CI:**
  * *(Chưa có)*
