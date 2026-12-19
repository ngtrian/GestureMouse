# Hướng dẫn Triển khai & Đóng gói (Deployment & Release Guide)

> Rà soát và cập nhật tài liệu này ở cuối mỗi chặng khi có thêm biến môi trường hoặc bước đóng gói mới.

## 1. Yêu cầu môi trường phát triển (Local Dev)
* `[Ví dụ: Go 1.23+, Node.js 20+, PostgreSQL 16 | hoặc .NET 8 SDK]`

## 2. Biến môi trường / Cấu hình (`Config / .env`)
| Tên biến | Bắt buộc? | Giá trị mẫu (Dev) | Ý nghĩa |
| :--- | :---: | :--- | :--- |
| `[Ví dụ: PORT]` | Có | `8080` | Cổng chạy server |

## 3. Cách chạy & Đóng gói phát hành
* **Chạy thử (Dev):** `[Lệnh chạy]`
* **Đóng gói phát hành (Production / `.exe`):**
  * `[Nhánh Web]`: `docker compose -f docker-compose.prod.yml up -d --build`
  * `[Nhánh Windows]`: `[Lệnh build ra .exe / installer + kiểm tra chữ ký/tương thích]`

## 4. Sao lưu & Khôi phục dữ liệu
* `[Hướng dẫn sao lưu DB hoặc thư mục %AppData% của ứng dụng]`
