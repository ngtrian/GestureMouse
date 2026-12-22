# Chặng `M5`: Quick Note — Ổn định & Tách Module

* **Mục tiêu:** Đưa `Lib/QuickNote.ahk` từ 6.936 dòng xuống dưới 1.000 dòng, gia cố lưu trữ an toàn (Atomic Write + `.bak` fallback + Revision Guard) và tách giao diện WebView2 ra `ui/` để loại bỏ lỗi escape backtick và dễ viết unit test.

---

## Danh sách Lát cắt Dọc (Vertical Slices)

### Lát cắt 1.1: Gia cố Lưu trữ An toàn (`Lib/QuickNoteStorage.ahk`)
* **Phạm vi:** Tách logic đọc/ghi JSON, ảnh & dọn ảnh rác từ `Lib/QuickNote.ahk` sang `Lib/QuickNoteStorage.ahk` + gia cố an toàn dữ liệu.
* **Bảng tình huống phụ & 3 điểm dễ gãy:**
  * *Tình huống phụ:* `notes.json` bị hỏng/cắt cụt khi app tắt đột ngột → tự động fallback sang `notes.json.bak` thay vì trả về rỗng.
  * *3 điểm dễ gãy nhất:* (1) Ghi đè `notes.json` bằng chuỗi rỗng/lỗi JSON; (2) Ghi file trúng lúc Auto-Backup đang nén ZIP; (3) Popout cũ ghi đè ghi chú mới hơn.
* **Checklist thực thi:**
  - [x] Tách `GetStickyNoteDataDir`, `GetStickyNoteImagesDir`, `SN_DecodeDataUrlBase64`, `SN_SaveImageFromDataUrl`, `SN_CopyImageFromDataUrl`, `SN_ReadImageAsDataUrl`, `SN_GcStickyNoteImages`, `GetStickyNoteFilePath`, `GetStickyNoteJsonPath`, `SN_SanitizeJsonRaw`, `LoadStickyNoteDataJson`, `SaveStickyNoteDataJson` sang `Lib/QuickNoteStorage.ahk`.
  - [x] Thêm `#Include %A_ScriptDir%\Lib\QuickNoteStorage.ahk` vào `Main.ahk`.
  - [x] Bổ sung kiểm tra JSON hợp lệ, ghi `.tmp` -> giữ `.bak` -> thay thế `notes.json`, và fallback `.bak` khi `LoadStickyNoteDataJson()` gặp file hỏng.
  - [x] Kiểm tra cú pháp AHK v2 + chạy `npm test` xanh + `git commit`.

### Lát cắt 1.2: Tách Backup & Popout (`Lib/QuickNoteBackup.ahk`, `Lib/QuickNotePopout.ahk`)
* **Phạm vi:** Tách cụm Backup/ZIP/Cloud và cụm quản lý cửa sổ Popout ra 2 file riêng.
* **Checklist thực thi:**
  - [x] Tách các hàm `SN_Backup*`, `SN_RunZip*`, `SN_FindGoogleDrive*`, `SN_FindOneDrive*`, `SN_RestoreBackup` sang `Lib/QuickNoteBackup.ahk`.
  - [x] Tách `SN_PopoutMap`, `OpenStickyNotePopout`, `OnPopoutWebMessage`, `SN_SaveOpenPopouts`, `SN_RestoreOpenPopouts`, `SN_ShutdownPopouts` sang `Lib/QuickNotePopout.ahk`.
  - [x] Kiểm tra cú pháp AHK v2 + chạy `npm test` xanh + `git commit`.

### Lát cắt 1.3: Tách Giao diện Web ra `ui/` & Mở rộng Unit Test
* **Phạm vi:** Đưa HTML/CSS/JS nhúng của Quick Note chính và Popout ra file rời trong `ui/` (dùng `FileInstall` + `FileRead` giống `SN_LoadNoteEditorAsset()`).
* **Checklist thực thi:**
  - [x] Tách HTML/CSS/JS Quick Note chính sang `ui/quicknote.html` và các helper tài nguyên dùng chung sang `Lib/QuickNoteAssets.ahk`.
  - [x] Tách HTML/CSS/JS Popout sang `ui/quicknote-popout.html`.
  - [x] Cập nhật `FileInstall` để đóng gói `.exe` không bị trắng WebView2.
  - [x] Mở rộng `tests/quicknote-assets.test.mjs` kiểm tra cú pháp JS & `FileInstall`, chạy `npm test` xanh + `git commit`.

### Lát cắt 1.4: Vòng đời WebView2 & Phục hồi sau Sleep/Wake
* **Phạm vi:** Tự phục hồi khi WebView2 render process lỗi/trắng màn hình và tối ưu giải phóng tài nguyên khi đóng/ẩn lâu.
* **Checklist thực thi:**
  - [x] Bắt sự kiện lỗi render/JS qua `SN_LogClientError()` để tự reload WebView2 sạch (có cooldown chống lặp).
  - [x] Đảm bảo `_QuickNote_ShowLocal` tự tái tạo host nếu mất WebView2, khôi phục `AlwaysOnTop`, và báo `syncError` nếu lưu thất bại.
  - [x] Kiểm tra cú pháp & chạy `npm test` xanh + `git commit`.

---

## Phiếu Kiểm thử Thủ công (Cuối chặng M5)
1. **Chuẩn bị:** Chạy `Main.ahk`, mở Quick Note và tạo 2–3 ghi chú có text + ảnh + 1 cửa sổ Popout.
2. **Thao tác chính:** Sửa nội dung, đóng/mở lại Quick Note và Popout, chạy Backup thử.
3. **Tình huống khó:** Thử làm hỏng `notes.json` (xóa bớt ký tự cuối) rồi mở lại Quick Note → app phải tự khôi phục từ `notes.json.bak` không mất ghi chú.
4. **Kết quả đạt yêu cầu:** Mọi thao tác mượt, không trắng WebView2, `QuickNote.ahk` < 1.000 dòng, `npm test` xanh 100%.
