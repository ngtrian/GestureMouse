#Requires AutoHotkey v2.0
; Volume.ahk - Cuộn điều chỉnh âm lượng tại Taskbar / mép màn hình

A_MaxHotkeysPerInterval := 200  ; Tăng giới hạn hotkeys để tránh lỗi

; Kiểm tra con trỏ chuột có đang nằm trên Taskbar (màn hình chính hoặc màn hình phụ) hay không
IsMouseOverTaskbar() {
    MouseGetPos(, , &hwndUnderMouse)
    if (!hwndUnderMouse)
        return false
    try {
        winClass := WinGetClass(hwndUnderMouse)
        return (winClass = "Shell_TrayWnd" || winClass = "Shell_SecondaryTrayWnd")
    }
    return false
}

; Cho phép cuộn chỉnh âm lượng khi ở Taskbar, sát mép phải (mọi lúc), hoặc sát mép dưới (khi Fullscreen)
ShouldScrollChangeVolume() {
    if (IsMouseOverTaskbar())
        return true

    pt := Buffer(8, 0)
    if (!DllCall("GetCursorPos", "Ptr", pt))
        return false
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")

    ; Tìm màn hình đang chứa con trỏ chuột (hỗ trợ đa màn hình)
    monCount := MonitorGetCount()
    mLeft := 0, mTop := 0, mRight := A_ScreenWidth, mBottom := A_ScreenHeight
    Loop monCount {
        MonitorGet(A_Index, &left, &top, &right, &bottom)
        if (mx >= left && mx < right && my >= top && my < bottom) {
            mLeft := left, mTop := top, mRight := right, mBottom := bottom
            break
        }
    }

    edgePx := Round(10 * (A_ScreenDPI / 96.0))

    ; Mép phải: luôn cho phép cuộn chỉnh âm lượng (cả khi chưa Fullscreen)
    if (mx >= mRight - edgePx)
        return true

    ; Mép dưới: chỉ kích hoạt khi cửa sổ đang Fullscreen (lúc bình thường đã có Taskbar)
    if (my < mBottom - edgePx)
        return false

    MouseGetPos(, , &hwndUnderMouse)
    if (!hwndUnderMouse)
        return false

    try {
        winClass := WinGetClass(hwndUnderMouse)
        if (winClass = "Progman" || winClass = "WorkerW" || winClass = "Shell_TrayWnd" || winClass = "Shell_SecondaryTrayWnd")
            return false

        WinGetPos(&wx, &wy, &ww, &wh, hwndUnderMouse)
        return (wx <= mLeft && wy <= mTop && (wx + ww) >= mRight && (wy + wh) >= mBottom)
    }
    return false
}

; 1. Win + Wheel -> Tăng / Giảm âm lượng
#HotIf GestureScrollEnabled
#WheelUp::Send("{Blind}{Volume_Up}")
#WheelDown::Send("{Blind}{Volume_Down}")

#WheelUp Up::
#WheelDown Up::return  ; Ngăn Windows xử lý thêm hành động

; Ngăn các phím Win + bất kỳ bị kích hoạt khi cuộn chuột
~LWin::return
~RWin::return

; 2. Cuộn trên Taskbar (bình thường) hoặc sát mép dưới / mép phải (khi Fullscreen) -> Tăng / Giảm âm lượng
#HotIf GestureScrollEnabled && ShouldScrollChangeVolume()
WheelUp::Send("{Blind}{Volume_Up}")
WheelDown::Send("{Blind}{Volume_Down}")

#HotIf
