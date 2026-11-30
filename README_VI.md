<div align="center">

# 🖱️ GestureMouse

**[🇻🇳 Tiếng Việt](README_VI.md)** • **[🇺🇸 English](Readme.md)**

[![Release](https://img.shields.io/github/v/release/ngtrian/GestureMouse?color=blue&logo=github)](https://github.com/ngtrian/GestureMouse/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Platform: Windows](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-blue?logo=windows)](https://github.com/ngtrian/GestureMouse)
[![WinGet](https://img.shields.io/badge/WinGet-ngtrian.GestureMouse-blueviolet?logo=windows-terminal)](https://github.com/microsoft/winget-pkgs/pull/468668)

> **Tiện ích Cử chỉ Chuột Phải Thông Minh, Cuộn Siêu Tốc Quán Tính, Công Cụ Cửa Sổ & Khóa Thiết Bị Cho Windows**

🌐 **Trang chủ Website**: [https://ngtrian.github.io/GestureMouse/](https://ngtrian.github.io/GestureMouse/)

</div>

---

## 📖 Giới Thiệu

**GestureMouse** là ứng dụng tiện ích mã nguồn mở nhỏ gọn, mượt mà dành cho Windows. Ứng dụng giúp tối ưu hóa thao tác làm việc hàng ngày thông qua các cử chỉ chuột phải thông minh, cơ chế cuộn trang linh hoạt (cuộn trực tiếp, cuộn tự động quán tính vật lý, cuộn trang), bộ công cụ quản lý cửa sổ, điều khiển âm lượng/độ sáng/mic và Trung tâm Khóa bảo mật — đi kèm giao diện cài đặt **WebView2 Fluent Design** hiện đại và hỗ trợ **UIAccess**.

---

## ⚡ Cài Đặt Nhanh

### Cách 1: Qua Windows Package Manager (Khuyến nghị)
Mở **Windows Terminal** (hoặc PowerShell / Command Prompt) và chạy:
```powershell
winget install GestureMouse
```

### Cách 2: Tải file chạy trực tiếp (.exe / .zip)
1. Tải bản phát hành mới nhất từ [GitHub Releases](https://github.com/ngtrian/GestureMouse/releases/latest).
2. Tải về file `GestureMouse.exe` (bản chạy đơn lẻ) hoặc `GestureMouse-v1.2.0-Portable.zip` rồi giải nén.
3. Nhấp đúp vào `GestureMouse.exe` để bắt đầu trải nghiệm ngay lập tức.
4. *(Tùy chọn khuyến nghị)*: Nhấp chuột phải vào biểu tượng GestureMouse ở khay hệ thống -> Chọn **"Cài đặt vào hệ thống (UIAccess)"** để kích hoạt tự động khởi động cùng Windows và cho phép thao tác trên các cửa sổ nâng quyền (như Task Manager) mà không bị hộp thoại UAC làm phiền.

---

## 🌟 Tính Năng Nổi Bật

### 1. 🖱️ Cử chỉ Chuột Phải Thông Minh (Mouse Gestures)
Giữ phím chuột phải và di chuyển chuột theo các hướng để thao tác nhanh trên các **Trình duyệt web** (Chrome, Microsoft Edge, Firefox, Cốc Cốc, Brave, Opera, Vivaldi...) và **File Explorer**:

| Ký hiệu | Hướng vẽ | Chức năng | Phím tắt tương đương |
| :---: | :--- | :--- | :--- |
| **←** | Sang trái (L) | Quay lại trang trước (Back) | `Alt + Left` |
| **→** | Sang phải (R) | Tiến tới trang tiếp theo (Forward) | `Alt + Right` |
| **↑__** | Lên rồi sang trái (LU) | Chuyển sang tab trước đó | `Ctrl + Shift + Tab` |
| **↓¯¯** | Xuống rồi sang trái (LD) | Chuyển sang tab tiếp theo | `Ctrl + Tab` |
| **__↑** | Phải rồi hướng lên (RU) | Đóng tab hiện tại | `Ctrl + W` |
| **¯¯↓** | Phải rồi hướng xuống (RD) | Tải lại / Làm mới trang | `F5` / `Ctrl + R` |

- **Giao diện HUD trực quan**: Hiển thị biểu tượng và tên cử chỉ mờ nổi bật ở giữa màn hình ngay khi vẽ.
- **Tự động bảo vệ ngữ cảnh**: Không kích hoạt cử chỉ trong danh sách ứng dụng loại trừ, khi con trỏ nằm ngoài cửa sổ đang chọn, hoặc khi đang chọn file trong File Explorer.

---

### 2. 📜 Hệ Thống Cuộn Chuột Toàn Diện (Smart Scrolling)
Áp dụng cho mọi phần mềm có hỗ trợ thanh cuộn (Trình duyệt, VS Code, Word, Excel, Zalo, File Explorer...):

- **Cuộn thủ công mượt mà (Manual Scroll)**: Giữ chuột phải và rê chuột lên / xuống. Tốc độ cuộn thích ứng theo gia tốc di chuyển chuột. Hỗ trợ 2 chế độ trong Cài đặt:
  1. *Kéo nội dung lên xuống* (tương tự lướt màn hình cảm ứng).
  2. *Kéo thanh cuộn lên xuống*.
- **Cuộn tự động theo quán tính (Inertial Auto-Scroll)**: Giữ chuột phải vuốt nhanh lên hoặc xuống rồi thả tay. Trang sẽ tự động trượt đi và giảm tốc dần theo lực ma sát mô phỏng vật lý.
  - *Cách dừng cuộn*: Nhấp chuột trái, chuột giữa hoặc rê chuột nhẹ.
- **Cuộn nhanh từng trang (Page Scroll)**: Giữ chuột phải kết hợp lăn bánh xe chuột để lật trang nhanh chóng (`Page Up` / `Page Down`).

---

### 3. 🪟 Bộ Công Cụ Quản Lý Cửa Sổ & Chặn Popup
- **Move & Resize Windows**: Giữ phím bổ trợ (`Alt` / `Win`) và kéo chuột ở bất kỳ vị trí nào trong cửa sổ để di chuyển hoặc thay đổi kích thước nhanh mà không cần căn thanh tiêu đề hay viền mảnh.
- **App Window Switcher**: Chuyển đổi nhanh giữa các cửa sổ cùng ứng dụng với giao diện xem trước trực quan.
- **Always on Top**: Ghim cửa sổ luôn nổi trên các cửa sổ khác kèm viền sáng nhận diện.
- **Thu nhỏ / Phục hồi cửa sổ (LIFO)**: Thu nhỏ cửa sổ hiện tại và khôi phục lại theo thứ tự gần nhất.
- **Chặn Popup (Popup Blocker)**: Tự động nhận diện và chặn các cửa sổ popup phiền phức từ phần mềm desktop theo bộ quy tắc tùy chỉnh.

---

### 4. 🔊 Âm Lượng, Độ Sáng, Mic & Màn Hình
- **Âm lượng thông minh bằng chuột**:
  - Lăn chuột trực tiếp trên **Taskbar**, tại **mép phải / mép dưới màn hình**, hoặc giữ `Win + Lăn chuột` để tăng/giảm âm lượng hệ thống.
  - `Ctrl + Shift + M`: Bật / Tắt âm thanh hệ thống (Mute / Unmute).
- **Thanh trượt Độ sáng (OSD)**:
  - Hiển thị thanh trượt độ sáng GDI+ hỗ trợ kéo trực tiếp bằng chuột cùng phím tắt tùy chỉnh để làm dịu mắt hoặc tăng sáng.
- **Tắt/Bật Mic (Mic Mute)**: Hỗ trợ chế độ Toggle hoặc Push-to-Talk kèm OSD, badge khay hệ thống và âm báo.
- **Tắt màn hình nhanh (Quick Screen Off)**: Tắt nhanh màn hình qua phím tắt hoặc menu khay hệ thống.

---

### 5. 🔒 Trung Tâm Khóa & Phím Tắt Tiện Ích
- **Trung tâm Khóa (Lock Center - `Ctrl + Alt + L`)**:
  - Hợp nhất **Khóa bàn phím & chuột**, **Khóa màn hình** và **Focus Lock** tại một nơi.
  - Hỗ trợ **Tự động khóa khi rảnh (Idle)** (tự động tạm hoãn khi đang xem video hoặc toàn màn hình), hẹn giờ khóa đếm ngược, giới hạn thời gian ngăn máy Sleep và mở khóa bằng mã tự chọn hoặc xác thực Windows.
- **Bật / Tắt nhanh ứng dụng (`Ctrl + Alt`)**:
  - Nhấn `Ctrl + Alt` hoặc **nhấp chuột trái vào biểu tượng ở khay hệ thống (System Tray)** để bật/tắt nhanh cử chỉ chuột và cuộn (Icon màu: *Đang bật*; Icon xám trắng: *Đang tắt*).
- **Dán văn bản thuần túy (`Ctrl + Shift + V`)**:
  - Tự động xóa định dạng font chữ, màu sắc, đồng thời cắt tỉa khoảng trắng thừa, tab và dòng trống ở đầu/cuối đoạn văn bản trước khi dán.

---

### 6. 🎨 Giao Diện Cài Đặt Hiện Đại & Tính Ổn Định
- **Cài đặt WebView2 (Fluent Design)**: Hỗ trợ giao diện **Sáng / Tối (Light / Dark)**, tìm kiếm nhanh (`Ctrl + F`), bảng điều khiển nhanh (Quick Toggles) và chuyển đổi **Tiếng Việt / English** tức thì.
- **Khôi phục Hook sau khi Sleep**: Tự động khôi phục hook chuột và bàn phím ngay khi máy thức dậy hoặc mở khóa màn hình Windows.
- **Hỗ trợ Task Manager & Elevated Apps**: Tích hợp sẵn *Chạy quyền Administrator* và *Cài đặt vào hệ thống (UIAccess)* để điều khiển mượt mà trên các cửa sổ nâng quyền.
- **Gỡ cài đặt sạch sẽ (Uninstall)**: Hỗ trợ gỡ cài đặt gọn gàng từ Start Menu và menu khay hệ thống.

---

## 📂 Cấu Trúc Thư Mục

```text
GestureMouse/
├── Main.ahk                  # Điểm khởi chạy chính của ứng dụng
├── Lib/                      # Các module chức năng (Cử chỉ, Cuộn, Cửa sổ, Khóa, Cài đặt)
├── ui/                       # Giao diện Cài đặt WebView2 (HTML / CSS / JS)
├── image/                    # Hình ảnh biểu tượng, icon cử chỉ, cờ quốc gia
├── docs/                     # Tài liệu & Trang chủ GitHub Pages
├── manifests/                # Hồ sơ phân phối Microsoft WinGet
├── tools/                    # Công cụ đóng gói và ký số UIAccess
├── bin/                      # Thư mục chứa file thực thi sau biên dịch
├── archive/                  # Lưu trữ mã nguồn phiên bản v1
├── README_VI.md              # Tài liệu tiếng Việt
└── Readme.md                 # Tài liệu tiếng Anh
```

---

## 👨‍💻 Tác Giả & Bản Quyền

- **Tác giả**: Nguyễn Tri Ân
- **Email liên hệ**: [nguyentrian87@gmail.com](mailto:nguyentrian87@gmail.com)
- **Bản quyền**: © 2026 NGUYENTRIAN. Phát hành theo giấy phép [MIT License](LICENSE).
