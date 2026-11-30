#Requires AutoHotkey v2.0

global PastePlainEnabled       := 1
global SysMuteEnabled          := 1
global BrightnessHotkeyEnabled := 1
global VolumeControlEnabled    := 1

InitUtilityHotkeys() {
    global PastePlainEnabled, SysMuteEnabled, BrightnessHotkeyEnabled, VolumeControlEnabled
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try {
        v := RegRead(regKey, "PastePlainEnabled")
        if (v != "")
            PastePlainEnabled := v ? 1 : 0
    }
    try {
        v := RegRead(regKey, "SysMuteEnabled")
        if (v != "")
            SysMuteEnabled := v ? 1 : 0
    }
    try {
        v := RegRead(regKey, "BrightnessHotkeyEnabled")
        if (v != "")
            BrightnessHotkeyEnabled := v ? 1 : 0
    }
    try {
        v := RegRead(regKey, "VolumeControlEnabled")
        if (v != "")
            VolumeControlEnabled := v ? 1 : 0
    }
}

; Các phím tắt tiện ích (chỉ hoạt động khi bật Cử chỉ & Phím tắt + tùy chọn tương ứng)
#HotIf (GestureScrollEnabled && PastePlainEnabled)

; Paste (dán) văn bản mà không định dạng, không có khoảng trắng, không có \r, \n
$^+v:: {
    ClipSaved := ClipboardAll()  ; Lưu clipboard gốc
    text := A_Clipboard          ; Lấy nội dung clipboard
    text := RegExReplace(text, "^[\s\r\n]+|[\s\r\n]+$", "")  ; Xóa khoảng trắng, \r, \n
    A_Clipboard := text          ; Ghi nội dung đã xử lý
    ClipWait(1)                  ; Đợi clipboard sẵn sàng
    Send("^v")                   ; Dán nội dung
    Sleep(50)                    ; Đợi ngắn
    A_Clipboard := ClipSaved     ; Khôi phục clipboard gốc
}

#HotIf (GestureScrollEnabled && SysMuteEnabled)

; Bật/tắt âm thanh hệ thống
^+m:: {
    SoundSetMute(-1)
}

#HotIf
