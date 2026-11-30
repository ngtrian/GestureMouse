#Requires AutoHotkey v2.0
; ToggleGesture.ahk - Quản lý bật/tắt tính năng cử chỉ chuột và cuộn

; Hàm khởi tạo trạng thái từ Registry
InitGestureScroll() {
    global GestureScrollEnabled
    GestureScrollEnabled := 1 ; Mặc định là bật
    try {
        valEnabled := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "GestureEnabled")
        if (valEnabled != "")
            GestureScrollEnabled := valEnabled ? 1 : 0
    }
}

; Hàm thực hiện bật/tắt tính năng
ToggleGestureScroll(*) {
    global GestureScrollEnabled, isGestureTracking
    GestureScrollEnabled := !GestureScrollEnabled

    ; Lưu trạng thái vào registry
    RegWrite(GestureScrollEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "GestureEnabled")

    ; Nếu tắt, dừng ngay các timer đang cuộn hay hint
    if (!GestureScrollEnabled) {
        isGestureTracking := 0
        StopAutoScroll()
        SetTimer(CheckGesture, 0)
        HideGestureHint()
    }

    ; Cập nhật biểu tượng khay hệ thống (màu hoặc xám trắng)
    UpdateTrayIcon()

    ; Cập nhật tooltip và menu khay hệ thống
    UpdateTrayTip()
    UpdateTrayMenu()

    ; Thông báo trực quan nhanh
    ToolTip(GestureScrollEnabled ? L("Toggle_On") : L("Toggle_Off"))
    SetTimer(() => ToolTip(), -1200)
}

; Cập nhật biểu tượng System Tray: màu khi Bật, xám trắng khi Tắt
UpdateTrayIcon() {
    global GestureScrollEnabled
    iconName := GestureScrollEnabled ? "image\unnamed.ico" : "image\unnamed_gray.ico"
    if (A_IsCompiled) {
        resId := GestureScrollEnabled ? 1 : 311
        try TraySetIcon(A_ScriptFullPath, -resId)
    } else {
        targetIcon := A_ScriptDir "\" iconName
        if !FileExist(targetIcon)
            targetIcon := A_ScriptDir "\..\" iconName
        if FileExist(targetIcon)
            TraySetIcon(targetIcon)
        else if FileExist(iconName)
            TraySetIcon(iconName)
    }
    ; Khôi phục icon của A_ScriptHwnd và Taskbar LUÔN là màu vàng
    SetScriptYellowIcon()
}
