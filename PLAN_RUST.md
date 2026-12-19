# Kế hoạch phát triển lại GestureMouse bằng Rust + Tauri v2 (Windows & macOS)

> **Lưu ý:** Kế hoạch này đã được chuẩn hóa và tích hợp đầy đủ vào hệ thống tài liệu dự án tại [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md), [docs/ARCHITECTURE_NOTES.md](docs/ARCHITECTURE_NOTES.md), [docs/TECH_STACK.md](docs/TECH_STACK.md), [docs/REQUIREMENTS.md](docs/REQUIREMENTS.md) và [docs/milestones/M1-core-hook.md](docs/milestones/M1-core-hook.md).

> **Mục tiêu:** Viết lại toàn bộ **GestureMouse** sang **Rust** kết hợp **Tauri v2**, đạt hiệu năng native (độ trễ hook thấp, an toàn bộ nhớ, một file thực thi gọn nhẹ), hỗ trợ song song **Windows** và **macOS**, đồng thời **tái sử dụng tối đa bộ giao diện HTML/CSS/JS hiện có** trong thư mục `ui/`.

---

## 1. Kiến trúc tổng thể (Workspace & Crates)

Tổ chức theo **Cargo Workspace** (kết hợp Tauri v2) để tách biệt hoàn toàn logic dùng chung khỏi API đặc thù từng hệ điều hành:

```text
gesturemouse-rs/
├── Cargo.toml                  # Workspace root
├── crates/
│   ├── gm-core/                # Logic thuần Rust, cross-platform 100%
│   │   ├── config/             # Đọc/ghi cấu hình (JSON/TOML thay INI), migration từ INI cũ
│   │   ├── i18n/               # Đa ngôn ngữ VI/EN (xuất JSON cho WebView & Tray)
│   │   ├── gesture/            # Máy trạng thái nhận diện quỹ đạo chuột (L, LD, LU, R, RD, RU...)
│   │   ├── scroll/             # Thuật toán Kinetic Scroll (quán tính, fling velocity) & AutoScroll
│   │   ├── hotkey/             # Bộ phân tích & khớp tổ hợp phím, ExcludedApps matcher
│   │   ├── text/               # QuickTextTransform (đổi hoa/thường, bỏ dấu, v.v.)
│   │   ├── translate/          # QuickTranslate (HTTP client reqwest + cache)
│   │   └── notes/              # QuickNote data store (SQLite/JSON)
│   │
│   ├── gm-platform/            # Lớp trừu tượng hệ điều hành (HAL Traits + Impl)
│   │   ├── src/lib.rs          # Định nghĩa các Trait chung
│   │   ├── src/windows/        # Triển khai Win32 / WASAPI / GDI+ / UIA (windows-rs)
│   │   └── src/macos/          # Triển khai Cocoa / CoreGraphics / CoreAudio / AXUIElement
│   │
│   └── gm-overlay/             # Cửa sổ overlay trong suốt (OSD, Viền AlwaysOnTop, Gesture Hint, Lock Banner)
│
├── src-tauri/                  # Tauri v2 App Shell (Tray, Multi-window WebView, IPC Commands, Updater)
│   ├── src/main.rs
│   ├── src/tray.rs             # System Tray / macOS Menu Bar
│   ├── src/commands.rs         # Tauri commands giao tiếp với frontend
│   └── tauri.conf.json
│
└── ui/                         # Tái sử dụng & nâng cấp từ GestureMouse/ui/ hiện tại
    ├── settings.html / .css / .js
    ├── miniapp-dashboard.*
    ├── miniapp-header.*
    ├── miniapp-menu.*
    └── note-editor.*
```

---

## 2. Lớp Trừu tượng Hệ điều hành (`gm-platform`)

Mọi tính năng phụ thuộc OS được chuẩn hóa qua các `trait` để `gm-core` và `src-tauri` gọi thống nhất:

| Trait | Nhiệm vụ | Windows (`windows-rs`) | macOS (`objc2` / `core-graphics` / `coreaudio-rs`) |
| :--- | :--- | :--- | :--- |
| `InputHook` | Lắng nghe & chặn sự kiện chuột/phím toàn cục | `SetWindowsHookExW` (`WH_MOUSE_LL`, `WH_KEYBOARD_LL`) | `CGEventTapCreate` (yêu cầu quyền **Accessibility**) |
| `InputInjector` | Giả lập cuộn, click, phím tắt | `SendInput` (MouseWheel, Keybd) | `CGEventCreateScrollWheelEvent`, `CGEventPost` |
| `WindowManager` | Lấy thông tin, di chuyển, resize, thu nhỏ, ghim cửa sổ | `GetForegroundWindow`, `SetWindowPos`, `ShowWindow`, `SetWinEventHook` | `AXUIElement`, `CGWindowListCopyWindowInfo`, `NSWorkspace` |
| `AudioController` | Tăng/giảm âm lượng, tắt mic (Toggle/PTT), đổi thiết bị | Windows Core Audio (**WASAPI** COM) | **CoreAudio** (`AudioObjectGetPropertyData` / `SetPropertyData`) |
| `DisplayController` | Chỉnh độ sáng màn hình, tắt màn hình, bộ lọc ánh sáng xanh | DDC/CI (`dxva2`), WMI, `SendMessage(SC_MONITORPOWER)`, Gamma Ramp | `DisplayServices` / `IOKit`, `pmset displaysleepnow`, `CGSetDisplayTransferByTable` |
| `SystemPower` | Giữ màn hình không ngủ (Lock/EyeCare), theo dõi Idle/Sleep | `SetThreadExecutionState`, `GetLastInputInfo`, `WM_POWERBROADCAST` | `IOPMAssertionCreateWithName`, `CGEventSourceSecondsSinceLastEventType` |
| `Autostart` | Khởi chạy cùng hệ thống | Registry `HKCU\...\Run` hoặc Task Scheduler (cho Admin/UIAccess) | `LaunchAgents` (`~/Library/LaunchAgents/*.plist`) hoặc `SMAppService` |

### Các lưu ý kỹ thuật đặc thù khi port sang macOS
1. **Quyền hệ thống (Permissions):** macOS bắt buộc người dùng cấp quyền **Accessibility** (để hook chuột/phím và `AXUIElement` điều khiển cửa sổ) và **Input Monitoring**. Cần xây dựng màn hình hướng dẫn cấp quyền ngay lần đầu mở app trên macOS.
2. **Always On Top (Ghim cửa sổ):** Windows cho phép `HWND_TOPMOST` lên bất kỳ cửa sổ nào; macOS **không cho phép** app bên thứ 3 ép cửa sổ của app khác nổi trên tất cả một cách trực tiếp qua API công khai.
   - *Giải pháp:* Trên Windows giữ nguyên `HWND_TOPMOST` + viền overlay; trên macOS xử lý theo hướng hỗ trợ ghim cho chính các cửa sổ của GestureMouse (như `QuickNote`) bằng `NSWindowCollectionBehavior` / `NSFloatingWindowLevel`, hoặc ghi chú rõ giới hạn hệ điều hành với cửa sổ ngoài (trừ khi tích hợp cơ chế ScriptingAddition/Space riêng).
3. **Popup Blocker:** Windows bắt sự kiện tạo cửa sổ qua `SetWinEventHook(EVENT_OBJECT_CREATE)`; macOS theo dõi qua `AXObserver` (`kAXWindowCreatedNotification`).
4. **Hỗ trợ phần cứng đặc biệt trên macOS:** Chỉnh độ sáng màn hình ngoài trên Apple Silicon (M1/M2/M3/M4) cần qua IOKit/M1DDC; màn hình tích hợp dùng `DisplayServices`.

---

## 3. Ánh xạ toàn bộ module hiện tại sang Rust

| Module AHK hiện tại | Đích trong kiến trúc mới | Ghi chú triển khai |
| :--- | :--- | :--- |
| `Main.ahk` (Gesture & Kinetic Scroll) | `gm-core::gesture` + `gm-core::scroll` | Tách vòng lặp hook chạy trên dedicated OS thread độ ưu tiên cao, giao tiếp qua `crossbeam-channel` |
| `AutoScroll.ahk` | `gm-core::scroll` + `gm-platform` | Hỗ trợ cuộn mượt ở tần số 60–120Hz bằng timer chính xác |
| `MoveResize.ahk` | `gm-core` + `WindowManager` | Alt/Win (hoặc Option/Cmd trên Mac) + kéo chuột di chuyển/resize |
| `AlwaysOnTop.ahk` | `WindowManager` + `gm-overlay` | Viền bo góc vẽ bằng transparent click-through overlay window |
| `MinimizeRestore.ahk` | `WindowManager` (LIFO stack) | Lưu stack window ID đã thu nhỏ để phục hồi theo thứ tự |
| `AppWindowSwitcher.ahk` | `WindowManager` + `InputHook` | Chuyển nhanh các cửa sổ cùng process/bundle ID (`Alt+\`` / `Cmd+\``) |
| `PopupBlocker.ahk` | `gm-core::rules` + `WindowManager` | Rule theo title/class/bundle, log & chọn nhanh popup |
| `Volume.ahk`, `MicMute.ahk`, `AudioSwitcher.ahk` | `AudioController` + `gm-overlay` | OSD âm lượng/mic + Badge trạng thái mic |
| `Brightness.ahk`, `ScreenOff.ahk`, `EyeCare.ahk` | `DisplayController` + `gm-overlay` | Độ sáng, tắt màn hình nhanh, nhắc nghỉ mắt + overlay làm dịu mắt |
| `LockManager.ahk` | `gm-core::lock` + `InputHook` + `gm-overlay` | Khóa phím/chuột, Focus Lock, tự khóa khi rảnh, màn hình mở khóa |
| `QuickNote.ahk`, `QuickTranslate.ahk`, `QuickTextTransform.ahk`, `MiniApp.ahk` | `src-tauri` + `gm-core` + `ui/` | Mở nhiều cửa sổ Tauri WebView nhẹ (`QuickNote` sticky, `MiniApp` dashboard) |
| `Menu.ahk`, `ToggleGesture.ahk`, `ExcludedApps.ahk`, `Hotkey.ahk`, `HotkeyPicker.ahk` | `src-tauri::tray` + `gm-core::hotkey` | Tray menu động cập nhật theo ngôn ngữ VI/EN |
| `Settings.ahk`, `About.ahk`, `Language.ahk`, `WorkerIPC.ahk` | `src-tauri` + `ui/settings.*` | Thay `WorkerIPC` bằng Tauri Event/Command + `tauri-plugin-single-instance` |

---

## 4. Lộ trình triển khai chi tiết (4 Giai đoạn)

### Giai đoạn 1 — Khung nền tảng & Input Hook Cross-Platform
- [ ] Khởi tạo Cargo Workspace + **Tauri v2** (`src-tauri` + `gm-core` + `gm-platform`).
- [ ] Cài đặt `tauri-plugin-single-instance`, System Tray (`Menu.ahk` port) và hệ thống `Config` + `i18n` (VI/EN).
- [ ] Triển khai `InputHook` trên Windows (`WH_MOUSE_LL`/`WH_KEYBOARD_LL`) và macOS (`CGEventTap` + luồng kiểm tra quyền Accessibility).
- [ ] Tích hợp bộ nhận diện Gesture (`L`, `LD`, `LU`, `R`, `RD`, `RU`) + Kinetic Scroll + AutoScroll + `ExcludedApps`.

### Giai đoạn 2 — Quản lý Cửa sổ & Overlay
- [ ] Xây dựng `gm-overlay` (cửa sổ trong suốt không chiếm focus, click-through) cho Gesture Hint, OSD và Viền ghim.
- [ ] Port `MoveResize`, `MinimizeRestore`, `AppWindowSwitcher`, `AlwaysOnTop`, `PopupBlocker` trên `WindowManager` (Win32 & macOS AX).

### Giai đoạn 3 — Âm thanh, Màn hình & Hệ thống Khóa
- [ ] Port `Volume`, `MicMute` (Toggle/PTT + OSD + Badge), `AudioSwitcher` qua WASAPI (Win) & CoreAudio (Mac).
- [ ] Port `Brightness`, `ScreenOff`, `EyeCare`.
- [ ] Port `LockManager` (khóa chuột/phím, Focus Lock, Idle timer, mã mở khóa / xác thực hệ thống).

### Giai đoạn 4 — Giao diện Settings, MiniApps & Đóng gói phát hành
- [ ] Chuyển đổi lớp bridge JS trong `ui/` từ `window.chrome.webview.postMessage` sang `window.__TAURI__.core.invoke` / `listen`.
- [ ] Kết nối đầy đủ `Settings`, `HotkeyPicker`, `MiniApp Dashboard`, `QuickNote`, `QuickTranslate`, `QuickTextTransform`.
- [ ] Cấu hình GitHub Actions build song song:
  - **Windows:** `.exe` Portable & Installer (`.msi`/`.exe`), hỗ trợ manifest quyền cao/UIAccess khi cần.
  - **macOS:** Universal Binary (`aarch64` + `x86_64`) đóng gói `.app` / `.dmg`.
- [ ] Viết bộ unit test cho `gm-core` (gesture, scroll, hotkey, config migration) và kiểm thử thực tế trên cả Windows 11 & macOS.

---

## 5. Yêu cầu môi trường phát triển đề xuất
- **Rust toolchain:** `rustup` (stable), target `x86_64-pc-windows-msvc`, `aarch64-apple-darwin`, `x86_64-apple-darwin`.
- **Tauri CLI v2:** `@tauri-apps/cli` hoặc `tauri-cli` (Cargo).
- **Windows:** Visual Studio Build Tools (C++), WebView2 (có sẵn trên Win 10/11).
- **macOS:** Xcode Command Line Tools (để biên dịch & test phần `gm-platform/macos` và đóng gói `.dmg` — có thể dùng máy Mac thật hoặc GitHub Actions `macos-latest` runner).
