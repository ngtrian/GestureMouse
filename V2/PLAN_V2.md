# Kế hoạch chuyển đổi GestureMouse sang AutoHotkey v2 (AI trực tiếp + Settings WebView)

> **Chiến lược:** Chuyển trực tiếp từng module bằng AI (không dùng tool converter để tránh di chứng code), thay thế `Settings.ahk` Win32 cũ bằng **Settings WebView2** hiện đại, và triển khai theo mô hình **cuốn chiếu (Incremental)**: xong mỗi giai đoạn là `V2\Main.ahk` **chạy được ngay** kèm giao diện Settings WebView đủ dùng cho các tính năng của giai đoạn đó.

---

## Trạng thái nền hiện có (`V2\Lib\`)

Đã hoàn thành **12 module** bằng AI trực tiếp (lưu chuẩn UTF-8 with BOM, sạch cú pháp v2):
- [Hotkey.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/Hotkey.ahk)
- [ToggleGesture.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/ToggleGesture.ahk)
- [Volume.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/Volume.ahk)
- [ScreenOff.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/ScreenOff.ahk)
- [AutoScroll.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/AutoScroll.ahk)
- [MinimizeRestore.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/MinimizeRestore.ahk)
- [HotkeyPicker.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/HotkeyPicker.ahk)
- [About.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/About.ahk)
- [MoveResize.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/MoveResize.ahk)
- [ExcludedApps.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/ExcludedApps.ahk)
- [SettingsIcons.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/SettingsIcons.ahk)
- [Brightness.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/Brightness.ahk)

---

## Nguyên tắc kỹ thuật bắt buộc cho bản v2

1. **Thứ tự `#Include` an toàn:** Toàn bộ `#Include` chỉ chứa hàm/class/biến đặt trước `InitMenu()`; mọi module có `#HotIf` hoặc hotkey `::` ở top-level (`Hotkey.ahk`, `Brightness.ahk`, `AutoScroll.ahk`, `Volume.ahk`, ...) phải đặt **sau** `InitMenu()` hoặc đăng ký qua hàm `Hotkey()`.
2. **Quản lý `global` chặt chẽ:** Mọi biến dùng chung liên file đều khai báo và gán giá trị mặc định rõ ràng ở top-level; ưu tiên đóng gói state của từng module hoặc WebView bridge gọn gàng.
3. **Settings WebView2 (HTML/CSS/JS + AHK v2 Bridge):**
   - Giao diện đặt tại `V2\ui\settings.html` (kèm CSS/JS nội bộ hoặc tách file trong `V2\ui\`).
   - Giao tiếp 2 chiều AHK ↔ WebView qua JSON (`PostWebMessageAsJson` / `WebMessageReceived` hoặc `AddHostObjectToScript`).
   - Đồng bộ đa ngôn ngữ VI/EN tự động bằng cách đẩy bảng chuỗi từ `Language.ahk` sang JS.
4. **Quy tắc dự án:** 100% file `.ahk` và `.md` tiếng Việt lưu chuẩn **UTF-8 with BOM**; không tự build `.exe` khi chưa có yêu cầu.

---

## Giai đoạn A — Khung lõi chạy được ngay & Settings WebView nền

**Mục tiêu:** Chạy được `V2\Main.ahk` hoàn chỉnh các tính năng cốt lõi (Cử chỉ chuột, Cuộn quán tính, AutoScroll, Âm lượng, Độ sáng, Hotkey cơ bản, Tray Menu) + mở được **Settings WebView** với các thiết lập nền tảng.

- [x] **A.1. Chuyển trực tiếp [Language.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Lib/Language.ahk) → `V2\Lib\Language.ahk`:**
  - Dùng `Map()` cho `LangTable["vi"]` và `LangTable["en"]`, giữ nguyên 100% từ khóa song ngữ.
  - Thêm helper xuất JSON/Object cho WebView UI.
- [x] **A.2. Chuyển trực tiếp [Menu.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Lib/Menu.ahk) → `V2\Lib\Menu.ahk`:**
  - Hàm `InitMenu()`, `A_TrayMenu`, `UpdateTrayTip()`, `RebuildTrayMenu()`, `SetGuiYellowIcon()`, `RunAsAdmin()`, `/install` & `/uninstall`.
- [x] **A.3. Chuyển trực tiếp [Main.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Main.ahk) → `V2\Main.ahk` (phần lõi Giai đoạn A):**
  - Gesture tracking (`RButton`, `CheckGesture`, `ShowGestureHint`, `HideGestureHint` dùng `Map()` và mảng `positionsY`/`positionsTime`).
  - Kinetic Scroll + tích hợp `AutoScroll`, `Volume`, `Brightness`, `Hotkey`, `ToggleGesture`, `ExcludedApps` (cho Gesture), `PowerAndSessionWatch`.
  - Gọi an toàn các module chưa migrate ở giai đoạn sau bằng kiểm tra `IsSet(...)`.
- [x] **A.4. Dựng Settings WebView2 nền (`V2\Lib\WebView2.ahk`, `V2\Lib\Settings.ahk`, `V2\ui\settings.html`):**
  - Khung cửa sổ WebView2 (Singleton, icon vàng, resize/center, đóng ẩn để mở lại tức thì).
  - Giao diện WebView giai đoạn A gồm:
    - **Tab Cài đặt chung:** Khởi chạy cùng Windows, Ngôn ngữ (VI/EN), Trạng thái quyền (Standard / Admin / UIAccess) + nút Cấp quyền Admin.
    - **Tab Cuộn & Cử chỉ:** Bật/Tắt cử chỉ & cuộn, chọn kiểu cuộn (Kéo nội dung / Kéo thanh cuộn), nút mở danh sách `ExcludedApps`, minh họa cử chỉ.
    - **Tab Thông tin:** Phiên bản, tác giả, kiểm tra cập nhật, liên kết GitHub/Donate.

> **Kiểm thử cuối Giai đoạn A:** Chạy `V2\Main.ahk`, thử vẽ cử chỉ, cuộn quán tính, chỉnh âm lượng/độ sáng, đổi ngôn ngữ và đổi kiểu cuộn trong Settings WebView.

---

## Giai đoạn B — Tiện ích cửa sổ (AlwaysOnTop, MoveResize, MinimizeRestore)

**Mục tiêu:** Kích hoạt đầy đủ bộ công cụ thao tác cửa sổ và mở rộng Settings WebView tương ứng.

- [x] **B.1. Chuyển trực tiếp [AlwaysOnTop.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Lib/AlwaysOnTop.ahk) → `V2\Lib\AlwaysOnTop.ahk`:**
  - Dùng `Map()`, `Buffer()`, GDI+ border bo góc, `CallbackCreate` cho `SetWinEventHook`.
- [x] **B.2. Nối [MoveResize.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/MoveResize.ahk) & [MinimizeRestore.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/V2/Lib/MinimizeRestore.ahk) vào `V2\Main.ahk`:**
  - Bổ sung khối `#HotIf CanMoveResize(...)` vào phần hotkey cuối `V2\Main.ahk`.
  - Khởi tạo `InitMoveResize()`, `InitMinimizeRestore()`, `InitAlwaysOnTop()` trong `InitMenu()`.
- [x] **B.3. Mở rộng Settings WebView:**
  - Thêm cấu hình **Move & Resize** (Bật/tắt, phím Alt/Win, Game Mode, OSD, nút Excluded Apps).
  - Thêm cấu hình **Always On Top** (Bật/tắt, viền nổi, đổi phím tắt qua `HotkeyPicker`, nút Bỏ ghim tất cả).
  - Thêm cấu hình **Minimize & Restore** (Bật/tắt, theo dõi thu nhỏ thủ công, đổi phím tắt thu nhỏ/phục hồi).

> **Kiểm thử cuối Giai đoạn B:** Thử ghim cửa sổ có viền bo góc, Alt/Win + kéo để di chuyển/resize, thu nhỏ & phục hồi LIFO, và chỉnh toàn bộ tùy chọn qua Settings WebView.

---

## Giai đoạn C — AppWindowSwitcher, MicMute, ScreenOff & PopupBlocker

**Mục tiêu:** Hoàn thiện nhóm tiện ích nâng cao và Tab Phím tắt & Tiện ích trong Settings WebView.

- [x] **C.1. Chuyển trực tiếp [AppWindowSwitcher.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Lib/AppWindowSwitcher.ahk) → `V2\Lib\AppWindowSwitcher.ahk`:**
  - Nối khối `#HotIf (AppWinSwitchActive)` vào `V2\Main.ahk`.
- [x] **C.2. Chuyển trực tiếp [MicMute.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Lib/MicMute.ahk) → `V2\Lib\MicMute.ahk`:**
  - Core Audio WASAPI COM (`Buffer`, `NumGet`), Push-to-Talk, GDI+ OSD & Badge.
- [x] **C.3. Chuyển trực tiếp [PopupBlocker.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Lib/PopupBlocker.ahk) → `V2\Lib\PopupBlocker.ahk`:**
  - WinEventHook, quản lý rule (`PopupMgr` / `PopupLog` dùng `ListView` OOP), chọn nhanh popup.
- [x] **C.4. Mở rộng Settings WebView (Tab Phím tắt & Tiện ích):**
  - Cấu hình **App Window Switcher** (phím tiến/lùi, preview).
  - Cấu hình **Mic Mute** (thiết bị mic, Toggle/PTT, âm báo, OSD, Badge, nút Test OSD).
  - Cấu hình **Quick Screen Off** (bật/tắt, phím tắt, nút Tắt ngay).
  - Cấu hình **Popup Blocker** (bật/tắt, phím chọn nhanh, nút mở trình quản lý Rule).

> **Kiểm thử cuối Giai đoạn C:** Test Alt+` chuyển cửa sổ cùng app, tắt/bật mic + OSD, tắt màn hình nhanh, và chặn popup thử nghiệm.

---

## Giai đoạn D — Hệ thống Khóa (`LockManager`)

**Mục tiêu:** Đưa toàn bộ tính năng khóa phím/chuột, Focus Lock, hẹn giờ khóa lên v2 và hoàn thiện Tab Khóa trong Settings WebView.

- [x] **D.1. Chuyển trực tiếp [LockManager.ahk](file:///e:/DATA/Documents/AutoHotkey/GestureMouse/Lib/LockManager.ahk) → `V2\Lib\LockManager.ahk`:**
  - Đăng ký `^!l` bằng `Hotkey()` trong `InitLockManager()` (không chặn auto-execute).
  - Đổi tên biến tránh trùng `Buffer` của v2, dùng `ObjPtrAddRef`/`ObjFromPtrAddRef` cho `EnumWindows`.
  - Hoàn thiện GUI Trung tâm Khóa (`LockCenter`), Focus Lock, Countdown/Toast Banner.
- [x] **D.2. Mở rộng Settings WebView (Tab Khóa & Bảo mật):**
  - Bật/tắt khóa phím/chuột, tự động khóa khi rảnh (Idle), ngăn tắt màn hình/Sleep khi khóa, chế độ mở khóa (mã tự chọn / Windows Auth), nút đổi mã và danh sách Whitelist.

> **Kiểm thử cuối Giai đoạn D:** Test `Ctrl+Alt+L` mở Lock Center, Focus Lock, Idle timer, Toast thông báo và lưu/đọc cấu hình từ Settings WebView.

---

## Giai đoạn E — Hoàn thiện, Đóng gói & Build `.exe` (UIAccess)

- [ ] **E.1. Kiểm thử hồi quy toàn app:** Rà soát toàn bộ tính năng song ngữ VI/EN, đa màn hình DPI cao, chế độ Sleep/Wake và đổi ngôn ngữ trực tiếp trên WebView.
- [ ] **E.2. Đóng gói tài nguyên WebView:** Nhúng `V2\ui\settings.html` (và WebView2Loader nếu cần) bằng `@Ahk2Exe-AddResource` hoặc `FileInstall` khi biên dịch.
- [ ] **E.3. Cập nhật Pipeline Build:** Cập nhật `tools\Build.ps1` và `bin\CustomClass.bin` tương thích AutoHotkey v2 + Ahk2Exe v2, test `/install`, `/uninstall` và UIAccess trên Task Manager.
