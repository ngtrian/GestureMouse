# Hướng dẫn Triển khai & Đóng gói (Deployment & Release Guide)

> Rà soát và cập nhật tài liệu này ở cuối mỗi chặng khi có thêm phụ thuộc hoặc bước đóng gói mới.

## 1. Yêu cầu môi trường phát triển (Local Dev)
* **Chung:** `rustup` (Rust stable), Node.js 20+ (nếu dùng `@tauri-apps/cli` hoặc kiểm tra UI), Tauri CLI v2.
* **Windows:** Visual Studio Build Tools (Desktop development with C++), WebView2 Runtime (có sẵn trên Windows 10/11).
* **macOS:** Xcode Command Line Tools (`xcode-select --install`), target `aarch64-apple-darwin` và `x86_64-apple-darwin`.

## 2. Cấu hình & Dữ liệu người dùng
| Thành phần | Vị trí lưu trữ | Ghi chú |
| :--- | :--- | :--- |
| Cấu hình chính (`config.json`) | Windows: `%AppData%\GestureMouse\` <br> macOS: `~/Library/Application Support/GestureMouse/` | Tự động import từ `GestureMouse.ini` (bản AHK v2) nếu phát hiện |
| Ghi chú (`QuickNote`) & Rules | Thư mục dữ liệu cục bộ của app | Lưu cục bộ dạng JSON/SQLite |

## 3. Cách chạy & Đóng gói phát hành
* **Kiểm tra Core & Linter (trong `gesturemouse-rs/`):**
  ```bash
  cargo test --workspace && cargo clippy --workspace --all-targets -- -D warnings
  ```
* **Biên dịch Release cục bộ:**
  ```bash
  cargo build --release
  ```
  * Binary Windows: `gesturemouse-rs/target/release/gesturemouse.exe`
* **Đóng gói tự động qua GitHub Actions (`.github/workflows/rust-release.yml`):**
  * **CI kiểm thử:** Tự động chạy `cargo clippy` + `cargo test` trên cả `windows-latest` và `macos-latest`.
  * **Build phát hành (khi push tag `v2.*` hoặc `workflow_dispatch`):** Tạo artifact Windows (`gesturemouse.exe`, `.msi`, NSIS `.exe`) và macOS Universal Binary (`.app`, `.dmg`).

## 4. Sao lưu & Khôi phục dữ liệu
* Sao lưu toàn bộ thư mục dữ liệu app (`%AppData%\GestureMouse\` trên Windows hoặc `~/Library/Application Support/GestureMouse/` trên macOS) trước khi nâng cấp lớn.
