# Hợp đồng Cấu hình (`config.json`) — GestureMouse v2

Tài liệu này là nguồn chân lý duy nhất cho schema file cấu hình cục bộ `config.json` của GestureMouse (Rust + Tauri v2).

## 1. Quy ước chung
* **Định dạng:** UTF-8 JSON, các trường dùng `camelCase` (`#[serde(rename_all = "camelCase")]`).
* **Tương thích ngược:** Mọi struct đều gắn `#[serde(default)]` để khi thiếu trường ở bản cấu hình cũ vẫn nạp mặc định an toàn.
* **Ghi an toàn (Atomic Save):** Ghi ra `config.json.tmp` rồi `rename` sang `config.json`.
* **Di trú từ AHK v2:** Nếu phát hiện `GestureMouse.ini` cũ mà chưa có `config.json`, sao lưu sang `GestureMouse.ini.bak` rồi chuyển đổi tự động.
* **Bảo mật:** Mã mở khóa của `LockManager` **không bao giờ lưu chữ rõ** — chỉ lưu `unlockKeywordHash` (SHA-256 kèm salt ứng dụng).

## 2. Vị trí lưu trữ
* **Windows:** `%AppData%\GestureMouse\config.json`
* **macOS:** `~/Library/Application Support/GestureMouse/config.json`

## 3. Các trường cấu hình chính
| Nhóm | Trường JSON (`camelCase`) | Kiểu | Mặc định | Ghi chú |
| :--- | :--- | :--- | :--- | :--- |
| Chung | `language` | `"vi" \| "en"` | `"vi"` | Ngôn ngữ giao diện & Tray |
| Chung | `theme` | `"system" \| "light" \| "dark"` | `"system"` | Chủ đề sáng/tối |
| Chung | `autoStart` | `bool` | `false` | Khởi chạy cùng hệ thống |
| Cử chỉ & Cuộn | `gestureEnabled` | `bool` | `true` | Bật/tắt cử chỉ & cuộn nâng cao |
| Cử chỉ & Cuộn | `scrollStyle` | `1 \| 2` | `1` | `1`: kéo nội dung, `2`: kéo thanh cuộn |
| Cử chỉ & Cuộn | `excludedApps` | `string[]` | `[]` | Danh sách tiến trình loại trừ Gesture |
| Move & Resize | `mrEnabled` | `bool` | `true` | Bật Move & Resize Windows |
| Move & Resize | `mrModifier` | `"alt" \| "win"` | `"alt"` | Phím kích hoạt (`Option`/`Cmd` trên macOS) |
| Move & Resize | `mrGameMode` | `bool` | `true` | Bỏ qua khi đang chơi game toàn màn hình |
| Move & Resize | `mrOsd` | `bool` | `true` | Hiện OSD tọa độ & kích thước |
| Move & Resize | `mrExcludedApps` | `string[]` | `[]` | Tiến trình loại trừ Move & Resize |
| Always On Top | `aotEnabled` | `bool` | `true` | Ghim cửa sổ (macOS: chỉ cửa sổ nội bộ) |
| Always On Top | `aotBorder` | `bool` | `true` | Hiện viền nổi khi ghim |
| Always On Top | `aotHotkey` | `string` | `"Ctrl+Shift+Space"` | Phím tắt ghim/bỏ ghim |
| Always On Top | `aotOpacity` | `u8` | `100` | Độ mờ mặc định `20..=100` |
| Always On Top | `aotAutoClickThrough` | `bool` | `false` | Tự bật click-through |
| Always On Top | `aotClickThroughHotkey` | `string` | `""` | Phím tắt click-through |
| Always On Top | `aotOpacityUpHotkey` | `string` | `""` | Phím tăng độ mờ |
| Always On Top | `aotOpacityDownHotkey` | `string` | `""` | Phím giảm độ mờ |
| Minimize/Restore | `winMinEnabled` | `bool` | `true` | Bật thu nhỏ/phục hồi LIFO |
| Minimize/Restore | `winMinTrackManual` | `bool` | `true` | Theo dõi thu nhỏ thủ công |
| Minimize/Restore | `winMinHotkey` | `string` | `"Alt+M"` | Phím thu nhỏ |
| Minimize/Restore | `winRestHotkey` | `string` | `"Alt+Shift+M"` | Phím phục hồi LIFO |
| App Switcher | `awsEnabled` | `bool` | `true` | Bật chuyển cửa sổ cùng app |
| App Switcher | `awsPreview` | `bool` | `true` | Hiện xem trước |
| App Switcher | `awsFwdHotkey` | `string` | `"Alt+\`"` | Phím tiến |
| App Switcher | `awsBackHotkey` | `string` | `"Alt+Shift+\`"` | Phím lùi |
| Mic Mute | `micEnabled` | `bool` | `true` | Bật quản lý mic |
| Mic Mute | `micDeviceVal` | `string` | `"__DEFAULT__"` | `__ALL__`, `__DEFAULT__` hoặc Device ID |
| Mic Mute | `micToggleHotkey` | `string` | `"Ctrl+Shift+M"` | Phím tắt bật/tắt mic |
| Mic Mute | `micPttHotkey` | `string` | `""` | Phím Push-to-Talk |
| Mic Mute | `micPttInvert` | `bool` | `false` | Đảo ngược PTT |
| Mic Mute | `micReleaseDelay` | `u32` | `200` | Trễ nhả mic (ms) |
| Mic Mute | `micOsdEnabled` | `bool` | `true` | Hiện OSD trạng thái mic |
| Mic Mute | `micOsdDuration` | `u32` | `1500` | Thời lượng OSD (ms) |
| Mic Mute | `micBadgeEnabled` | `bool` | `false` | Hiện Badge nổi |
| Mic Mute | `micBeepEnabled` | `bool` | `true` | Phát âm báo khi tắt/mở mic |
| Audio Switcher | `audioSwitchEnabled` | `bool` | `true` | Bật chuyển thiết bị loa |
| Audio Switcher | `audioSwitchHotkey` | `string` | `"Ctrl+Alt+A"` | Phím chuyển thiết bị |
| Audio Switcher | `audioSwitchSelectedIds` | `string` | `""` | Danh sách ID nối bằng `\|` |
| Screen Off | `screenOffEnabled` | `bool` | `true` | Bật tắt màn hình nhanh |
| Screen Off | `screenOffHotkey` | `string` | `"Ctrl+Alt+S"` | Phím tắt màn hình |
| Popup Blocker | `popupEnabled` | `bool` | `true` | Bật chặn popup |
| Popup Blocker | `popupPickHotkey` | `string` | `"Ctrl+Alt+P"` | Phím chọn nhanh cửa sổ |
| MiniApps | `quickTextEnabled` | `bool` | `true` | Bật Quick Text Transform |
| MiniApps | `quickTextHotkey` | `string` | `"Ctrl+Alt+T"` | Phím mở Quick Text |
| MiniApps | `quickTextButtons` | `string` | `"upper,lower,title,sentence,noaccent,clean,search,translate,note,context"` | Thứ tự/nút hiển thị |
| MiniApps | `stickyNoteHotkey` | `string` | `"Ctrl+Alt+N"` | Phím mở Quick Note |
| MiniApps | `quickTranslateHotkey` | `string` | `"Ctrl+Alt+D"` | Phím dịch nhanh |
| EyeCare | `eyeCareEnabled` | `bool` | `false` | Bật nhắc nghỉ mắt |
| EyeCare | `eyeCareWorkMinutes` | `u32` | `20` | Thời gian làm việc (phút) |
| EyeCare | `eyeCareBreakSeconds` | `u32` | `20` | Thời gian nghỉ mắt (giây) |
| EyeCare | `eyeCareDimScreen` | `bool` | `true` | Làm dịu màn hình khi nghỉ |
| Hotkey chung | `allHotkeysEnabled` | `bool` | `true` | Bật toàn bộ phím tắt |
| Hotkey chung | `pastePlainEnabled` | `bool` | `true` | Dán văn bản thuần |
| Hotkey chung | `sysMuteEnabled` | `bool` | `true` | Tắt/bật âm lượng hệ thống |
| Hotkey chung | `brightnessHotkeyEnabled` | `bool` | `true` | Phím chỉnh độ sáng |
| Hotkey chung | `volumeControlEnabled` | `bool` | `true` | Chỉnh âm lượng bằng chuột |
| Khóa (`Lock`) | `lockCenterHotkey` | `string` | `"Ctrl+Alt+L"` | Phím mở Lock Center |
| Khóa (`Lock`) | `lockKeyboard` | `bool` | `true` | Khóa bàn phím |
| Khóa (`Lock`) | `lockMouse` | `bool` | `true` | Khóa chuột |
| Khóa (`Lock`) | `unlockKeywordHash` | `string` | `""` | SHA-256 hash (rỗng = mặc định `"unlock"`) |
| Khóa (`Lock`) | `alwaysShowLockToast` | `bool` | `true` | Hiện banner khi khóa |
| Khóa (`Lock`) | `idleLockEnabled` | `bool` | `false` | Tự khóa khi rảnh |
| Khóa (`Lock`) | `idleLockMinutes` | `u32` | `5` | Số phút rảnh |
| Khóa (`Lock`) | `showDesktopOnIdleLock` | `bool` | `false` | Thu gọn desktop khi khóa idle |
| Khóa (`Lock`) | `preventSleep` | `bool` | `false` | Ngăn máy ngủ |
| Khóa (`Lock`) | `preventScreenOff` | `bool` | `false` | Ngăn tắt màn hình |
| Khóa (`Lock`) | `windowsLogonOnly` | `bool` | `false` | Chỉ mở bằng xác thực hệ thống |
| Khóa (`Lock`) | `allowSpace` | `bool` | `false` | Cho phép phím Space khi khóa |
| Khóa (`Lock`) | `allowMedia` | `bool` | `true` | Cho phép phím Media khi khóa |
| Khóa (`Lock`) | `allowNav` | `bool` | `false` | Cho phép phím mũi tên khi khóa |
| Khóa (`Lock`) | `allowMouseMove` | `bool` | `true` | Cho phép di chuột khi khóa |
| Khóa (`Lock`) | `allowMouseWheel` | `bool` | `false` | Cho phép cuộn chuột khi khóa |
