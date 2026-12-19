# Chặng M4: Giao diện Settings, MiniApps & Đóng gói phát hành

* **Mục tiêu:** Kết nối toàn bộ giao diện WebView sẵn có trong `ui/` với lõi Rust qua Tauri v2, hoàn thiện các MiniApp (`QuickNote`, `QuickTranslate`, `QuickTextTransform`, `MiniApp Dashboard`), di trú dữ liệu từ bản AHK v2, kiểm thử hồi quy và thiết lập pipeline đóng gói phát hành cho Windows (`.exe`/`.msi`) và macOS (`.app`/`.dmg`).
* **Tag mục tiêu:** `v2.0.0`

---

## Danh sách Lát cắt Dọc (Vertical Slices)

### Lát cắt 4.1: Hợp đồng IPC & Chuyển đổi lớp Bridge cho `ui/`
* **Phạm vi:** `contracts/tauri_ipc.md` + `src-tauri/src/commands.rs` + tạo lớp adapter JS dùng chung cho `ui/settings.js`, `ui/miniapp-*.js`, `ui/note-editor.js`.
* **UI Spec:**
  * *(a) Vị trí & tương thích:* Giữ nguyên bố cục HTML/CSS hiện có; thêm màn hình/banner hướng dẫn cấp quyền **Accessibility / Input Monitoring** khi chạy trên macOS chưa đủ quyền.
  * *(b) Các trạng thái:* Kiểm tra đủ 5 trạng thái (Default / Loading / Empty / Error / Disabled-Permission) theo `docs/DESIGN_SYSTEM.md`.
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* Người dùng nâng cấp từ bản AHK v2 có sẵn `GestureMouse.ini` và ghi chú cũ → tự động phát hiện và import sang `config.json` / `notes.json` ở lần mở đầu tiên kèm backup `.bak`.
  * *3 điểm dễ gãy nhất:* (1) Lệch tên trường JSON giữa Rust `serde` (`snake_case` vs `camelCase`) và code JS cũ trong `ui/`; (2) Cửa sổ Settings/MiniApp đóng lại nhưng bị hủy thay vì ẩn khiến mở lại chậm (cần xử lý `CloseRequested` để hide window trừ khi thoát app); (3) CSP của Tauri v2 chặn inline script hoặc resource cục bộ trong `ui/`.
* **Checklist thực thi:**
  - [x] Chốt `contracts/tauri_ipc.md`
  - [x] Viết `gm-bridge.js` bọc `window.__TAURI__.core.invoke` & `event.listen` thay cho `window.chrome.webview`
  - [x] Kết nối toàn bộ tab trong `Settings` (`Chung`, `Cuộn & Cử chỉ`, `Cửa sổ`, `Phím tắt & Tiện ích`, `Khóa & Bảo mật`, `Thông tin`) + `HotkeyPicker`
  - [x] Đổi ngôn ngữ VI/EN trực tiếp trên WebView đồng bộ tức thì sang Tray Menu & Overlay
  - [x] `git commit`

### Lát cắt 4.2: Hoàn thiện `MiniApp Dashboard`, `QuickNote`, `QuickTranslate` & `QuickTextTransform`
* **Phạm vi:** `gm-core::notes`, `gm-core::translate`, `gm-core::text` + `src-tauri` multi-window + `ui/miniapp-*`, `ui/note-editor.*`.
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* `QuickTranslate` khi mất mạng hoặc API dịch bị giới hạn → hiển thị thông báo lỗi rõ ràng + nút Thử lại, không làm treo cửa sổ.
  * *3 điểm dễ gãy nhất:* (1) `QuickTextTransform` và `QuickTranslate` thao tác clipboard (`Ctrl+C` / `Cmd+C`, `Ctrl+V` / `Cmd+V`) bị mất nội dung clipboard gốc của người dùng (cần sao lưu & khôi phục clipboard); (2) Mở nhiều cửa sổ `QuickNote` sticky cùng lúc bị trùng label cửa sổ trong Tauri (phải đặt label duy nhất `note-<id>`); (3) Chưa tự lưu (auto-save) nội dung `QuickNote` trước khi đóng app đột ngột.
* **Checklist thực thi:**
  - [x] Port `QuickTextTransform` (chuyển hoa/thường, bỏ dấu tiếng Việt, v.v.) + Unit Tests
  - [x] Port `QuickTranslate` (HTTP `reqwest`, chọn nhanh ngôn ngữ, thay thế/copy kết quả)
  - [x] Port `QuickNote` (lưu tự động, ghim sticky note, mở từ Tray hoặc `--quicknote` CLI) + `MiniApp Dashboard`
  - [x] Kết nối `About` & kiểm tra cập nhật GitHub Releases
  - [x] `git commit`

### Lát cắt 4.3: Kiểm thử Hồi quy, Tối ưu & CI/CD Đóng gói (Windows + macOS)
* **Phạm vi:** `.github/workflows/release.yml` + `docs/DEPLOYMENT_GUIDE.md` + bộ test toàn workspace + kiểm thử đa nền tảng.
* **Checklist thực thi:**
  - [x] Rà soát toàn bộ file code đảm bảo tuân thủ ngưỡng `modular-guard` (< 800–1.000 dòng/file — lớn nhất 463 dòng)
  - [x] Rà soát bảo mật & concurrency (`security-race-audit`: hook thread safety, lưu mã mở khóa SHA-256, không giữ Mutex qua HTTP)
  - [x] Cấu hình GitHub Actions build song song (`.github/workflows/rust-release.yml`):
    - Windows (`x86_64-pc-windows-msvc`): `.exe` Portable & `.msi`/NSIS Installer
    - macOS (`universal-apple-darwin`): `.app` & `.dmg`
  - [x] Chạy `cargo test --workspace && cargo clippy --workspace --all-targets -- -D warnings` và `cargo build --release` xanh toàn bộ
  - [x] Cập nhật `docs/ROADMAP.md` & `docs/DEPLOYMENT_GUIDE.md`, chốt `v2.0.0`

---

## Phiếu Kiểm thử Thủ công (Dành cho Chủ dự án cuối chặng M4 / Release `v2.0.0`)
1. **Chuẩn bị:** Cài đặt bản build đóng gói thử trên **Windows 10/11** và **macOS** (hoặc tải artifact từ GitHub Actions).
2. **Thao tác chính:**
   - Mở Settings thay đổi các tùy chọn (Ngôn ngữ VI/EN, Autostart, Gesture, ExcludedApps, HotkeyPicker, MicMute, LockManager), tắt mở lại app để kiểm tra lưu cấu hình.
   - Mở `MiniApp Dashboard`, tạo và ghim `QuickNote`, test `QuickTranslate` và `QuickTextTransform` trên đoạn văn bản bất kỳ.
   - Kiểm tra `About` -> Kiểm tra cập nhật.
   - Trên macOS: thử khởi chạy khi chưa cấp quyền Accessibility để xác nhận màn hình hướng dẫn hoạt động rõ ràng, sau đó cấp quyền và thử lại.
3. **Tình huống khó (Edge Case):** Import cấu hình từ máy đang cài bản AHK v2 (`v1.2.0`); test mất mạng khi dùng `QuickTranslate`; test trên màn hình Retina (macOS) và đa màn hình DPI cao (Windows).
4. **Kết quả đạt yêu cầu:** Toàn bộ tính năng tương đương bản v1.2.0 hoạt động ổn định trên Windows, các tính năng hỗ trợ hoạt động mượt trên macOS, gói `.exe`/`.dmg` cài đặt sạch sẽ.
