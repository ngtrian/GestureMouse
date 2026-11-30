#Requires AutoHotkey v2.0

; Các phím tắt tiện ích (chỉ hoạt động khi bật Cử chỉ & Phím tắt)
#HotIf GestureScrollEnabled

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

; Bật/tắt âm thanh hệ thống
^+m:: {
    SoundSetMute(-1)
}

#HotIf
