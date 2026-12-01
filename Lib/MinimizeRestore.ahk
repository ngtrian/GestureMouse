#Requires AutoHotkey v2.0
; MinimizeRestore.ahk - Thu nhỏ nhanh & Phục hồi cửa sổ theo thứ tự gần nhất (LIFO)

; ========================================================
; KHỞI TẠO & LƯU CẤU HÌNH THU NHỎ / PHỤC HỒI CỬA SỔ
; ========================================================
InitMinimizeRestore() {
    global WinMinRestoreEnabled, WinMinimizeHotkey, WinRestoreHotkey, WinMinRestoreTrackManual
    global WinMinRegHk, WinRestRegHk, WinMinWheelRegHk, WinRestWheelRegHk, MinimizedWinStack, hMinWinEventHook, pMinWinEventCb

    WinMinRestoreEnabled     := 1
    WinMinimizeHotkey        := "^#Down" ; Mặc định: Ctrl + Win + ↓
    WinRestoreHotkey         := "^#Up"   ; Mặc định: Ctrl + Win + ↑
    WinMinRestoreTrackManual := 1
    WinMinRegHk              := ""
    WinRestRegHk             := ""
    WinMinWheelRegHk         := ""
    WinRestWheelRegHk        := ""
    MinimizedWinStack        := []
    hMinWinEventHook         := 0
    pMinWinEventCb           := 0

    LoadMinimizeRestoreSettings()
    ApplyMinimizeRestoreHotkeys()
    UpdateMinimizeRestoreHook()
    OnExit(CleanupMinimizeRestore)
}

LoadMinimizeRestoreSettings() {
    global WinMinRestoreEnabled, WinMinimizeHotkey, WinRestoreHotkey, WinMinRestoreTrackManual
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"

    try {
        valEn := RegRead(regKey, "WinMinRestoreEnabled")
        if (valEn != "")
            WinMinRestoreEnabled := valEn ? 1 : 0
    }

    try WinMinimizeHotkey := RegRead(regKey, "WinMinimizeHotkey")
    try WinRestoreHotkey := RegRead(regKey, "WinRestoreHotkey")

    try {
        valTrack := RegRead(regKey, "WinMinRestoreTrackManual")
        if (valTrack != "")
            WinMinRestoreTrackManual := valTrack ? 1 : 0
    }
}

SaveMinimizeRestoreSettings() {
    global WinMinRestoreEnabled, WinMinimizeHotkey, WinRestoreHotkey, WinMinRestoreTrackManual
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"

    RegWrite(WinMinRestoreEnabled,     "REG_DWORD", regKey, "WinMinRestoreEnabled")
    RegWrite(WinMinimizeHotkey,        "REG_SZ",    regKey, "WinMinimizeHotkey")
    RegWrite(WinRestoreHotkey,         "REG_SZ",    regKey, "WinRestoreHotkey")
    RegWrite(WinMinRestoreTrackManual, "REG_DWORD", regKey, "WinMinRestoreTrackManual")
}

; ========================================================
; ĐĂNG KÝ & HỦY PHÍM TẮT
; ========================================================
ApplyMinimizeRestoreHotkeys() {
    global AllHotkeysEnabled, WinMinRestoreEnabled, WinMinimizeHotkey, WinRestoreHotkey
    global WinMinRegHk, WinRestRegHk, WinMinWheelRegHk, WinRestWheelRegHk

    if (WinMinRegHk != "") {
        try Hotkey(WinMinRegHk, WinMinimizeHotkeyHandler, "Off")
        WinMinRegHk := ""
    }
    if (WinRestRegHk != "") {
        try Hotkey(WinRestRegHk, WinRestoreHotkeyHandler, "Off")
        WinRestRegHk := ""
    }
    if (WinMinWheelRegHk != "") {
        try Hotkey(WinMinWheelRegHk, WinMinimizeHotkeyHandler, "Off")
        WinMinWheelRegHk := ""
    }
    if (WinRestWheelRegHk != "") {
        try Hotkey(WinRestWheelRegHk, WinRestoreHotkeyHandler, "Off")
        WinRestWheelRegHk := ""
    }

    if (AllHotkeysEnabled && WinMinRestoreEnabled) {
        if (WinMinimizeHotkey != "") {
            try {
                Hotkey(WinMinimizeHotkey, WinMinimizeHotkeyHandler, "On")
                WinMinRegHk := WinMinimizeHotkey
            }
        }
        if (WinRestoreHotkey != "") {
            try {
                Hotkey(WinRestoreHotkey, WinRestoreHotkeyHandler, "On")
                WinRestRegHk := WinRestoreHotkey
            }
        }
        ; Hỗ trợ thêm Ctrl + Win + WheelDown / WheelUp để thu nhỏ / phục hồi nhanh
        try {
            Hotkey("^#WheelDown", WinMinimizeHotkeyHandler, "On")
            WinMinWheelRegHk := "^#WheelDown"
        }
        try {
            Hotkey("^#WheelUp", WinRestoreHotkeyHandler, "On")
            WinRestWheelRegHk := "^#WheelUp"
        }
    }
}

WinMinimizeHotkeyHandler(*) {
    MinimizeActiveWindow()
}

WinRestoreHotkeyHandler(*) {
    RestoreLastMinimizedWindow()
}

; ========================================================
; THEO DÕI SỰ KIỆN THU NHỎ BẰNG CHUỘT / HỆ THỐNG
; ========================================================
UpdateMinimizeRestoreHook() {
    global WinMinRestoreEnabled, WinMinRestoreTrackManual, hMinWinEventHook, pMinWinEventCb

    if (WinMinRestoreEnabled && WinMinRestoreTrackManual) {
        if (!pMinWinEventCb)
            pMinWinEventCb := CallbackCreate(MinRestoreWinEventProc, "F")
        if (!hMinWinEventHook && pMinWinEventCb) {
            ; EVENT_SYSTEM_MINIMIZESTART = 0x0016, WINEVENT_SKIPOWNPROCESS = 2
            hMinWinEventHook := DllCall("SetWinEventHook", "UInt", 0x0016, "UInt", 0x0016
                , "Ptr", 0, "Ptr", pMinWinEventCb, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
        }
    } else {
        CleanupMinimizeRestoreHook()
    }
}

CleanupMinimizeRestoreHook() {
    global hMinWinEventHook
    if (hMinWinEventHook) {
        DllCall("UnhookWinEvent", "Ptr", hMinWinEventHook)
        hMinWinEventHook := 0
    }
}

CleanupMinimizeRestore(*) {
    global pMinWinEventCb
    CleanupMinimizeRestoreHook()
    if (pMinWinEventCb) {
        CallbackFree(pMinWinEventCb)
        pMinWinEventCb := 0
    }
}

MinRestoreWinEventProc(hWinEventHook, event, hWnd, idObject, idChild, dwEventThread, dwmsEventTime) {
    ; Chỉ nhận sự kiện ở cấp cửa sổ (OBJID_WINDOW = 0)
    if (event != 0x0016 || !hWnd || idObject != 0 || idChild != 0)
        return
    if (!IsMinimizableWindow(hWnd, true))
        return
    PushMinimizedWindow(hWnd)
}

; ========================================================
; KIỂM TRA CỬA SỔ HỢP LỆ & QUẢN LÝ NGĂN XẾP LIFO
; ========================================================
IsMinimizableWindow(hwnd, allowIconic := false) {
    if (!hwnd || !DllCall("IsWindow", "Ptr", hwnd))
        return false

    if (!allowIconic && DllCall("IsIconic", "Ptr", hwnd))
        return false

    try {
        cls := WinGetClass(hwnd)
        if (cls = "Shell_TrayWnd" || cls = "Shell_SecondaryTrayWnd"
            || cls = "Progman" || cls = "WorkerW" || cls = "DV2ControlHost"
            || cls = "Windows.UI.Core.CoreWindow")
            return false

        style := WinGetStyle(hwnd)
        if (!(style & 0x10000000)) ; Bỏ qua cửa sổ không có WS_VISIBLE
            return false

        exStyle := WinGetExStyle(hwnd)
        ; Bỏ qua ToolWindow ẩn khỏi Taskbar (trừ khi có WS_EX_APPWINDOW)
        if ((exStyle & 0x00000080) && !(exStyle & 0x00040000))
            return false
    } catch {
        return false
    }

    return true
}

PushMinimizedWindow(hwnd) {
    global MinimizedWinStack
    static maxStack := 100

    if (!hwnd)
        return

    ; Nếu cửa sổ đã nằm trong stack thì xóa vị trí cũ để đưa lên đầu (tránh trùng)
    idx := MinimizedWinStack.Length
    while (idx >= 1) {
        if (MinimizedWinStack[idx] = hwnd)
            MinimizedWinStack.RemoveAt(idx)
        idx--
    }

    MinimizedWinStack.InsertAt(1, hwnd)
    while (MinimizedWinStack.Length > maxStack)
        MinimizedWinStack.Pop()
}

; ========================================================
; THU NHỎ CỬA SỔ ĐANG HOẠT ĐỘNG & PHỤC HỒI GẦN NHẤT
; ========================================================
MinimizeActiveWindow() {
    try activeID := WinGetID("A")
    catch
        return

    if (!IsMinimizableWindow(activeID, false))
        return

    ; Gửi WM_SYSCOMMAND -> SC_MINIMIZE để thu nhỏ ngay trong 1 bước (kể cả khi đang Maximized)
    try PostMessage(0x0112, 0xF020, 0, , activeID)

    ; Đợi ngắn để cửa sổ phản hồi; nếu chưa thu nhỏ thì dùng ShowWindow(SW_MINIMIZE) dự phòng
    Loop 6 {
        Sleep(15)
        if (DllCall("IsIconic", "Ptr", activeID)) {
            PushMinimizedWindow(activeID)
            return
        }
    }

    DllCall("ShowWindow", "Ptr", activeID, "Int", 6) ; SW_MINIMIZE
    if (DllCall("IsIconic", "Ptr", activeID))
        PushMinimizedWindow(activeID)
}

RestoreLastMinimizedWindow() {
    global MinimizedWinStack

    while (MinimizedWinStack.Length > 0) {
        hwnd := MinimizedWinStack.RemoveAt(1)
        if (!hwnd || !DllCall("IsWindow", "Ptr", hwnd))
            continue

        ; Bỏ qua nếu người dùng đã tự phục hồi cửa sổ này bằng Taskbar / Alt+Tab trước đó
        if (!DllCall("IsIconic", "Ptr", hwnd))
            continue

        ; SW_RESTORE (9) giữ đúng trạng thái Maximized trước khi thu nhỏ
        DllCall("ShowWindow", "Ptr", hwnd, "Int", 9)
        try WinActivate(hwnd)
        return
    }
}

FormatWinMinRestoreHotkeyText(hk) {
    if (IsSet(FormatHotkeyText) && FormatHotkeyText is Func)
        return FormatHotkeyText(hk)
    return hk
}
