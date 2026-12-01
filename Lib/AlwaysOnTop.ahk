; AlwaysOnTop.ahk - Quản lý tính năng ghim cửa sổ luôn nổi (Always On Top) kèm viền GDI+ bo góc (AutoHotkey v2)
#Requires AutoHotkey v2.0

global AOTEnabled := 1
global AOTHotkey := "^!t"
global AOTBorderEnabled := 1
global AOTBorderAlpha := 165
global AOTBorderThickness := 1.3
global AOTDefaultOpacity := 100
global AOTAutoClickThrough := 0
global AOTClickThroughHotkey := "^!x"
global AOTOpacityUpHotkey := "^!Up"
global AOTOpacityDownHotkey := "^!Down"
global AOTPinnedWindows := Map()
global AOTBorderHwnds := Map()
global AOTWinEventHooks := []
global AOTWinEventCallback := 0
global AOTGdipModule := 0
global AOTGdipToken := 0
global AOTLastSyncTick := 0
global AOTSyncPending := false
global AOTCachedAccentRgb := -1

; Khởi tạo module Always On Top
InitAlwaysOnTop() {
    global AOTEnabled, AOTHotkey, AOTBorderEnabled, AOTBorderAlpha, AOTBorderThickness
    global AOTDefaultOpacity, AOTAutoClickThrough, AOTClickThroughHotkey, AOTOpacityUpHotkey, AOTOpacityDownHotkey
    global AOTPinnedWindows, AOTBorderHwnds, AOTWinEventHooks, AOTWinEventCallback
    global AOTGdipModule, AOTGdipToken, AOTLastSyncTick, AOTSyncPending, AOTCachedAccentRgb

    AOTEnabled := 1
    AOTHotkey := "^!t"
    AOTBorderEnabled := 1
    AOTBorderAlpha := 165
    AOTBorderThickness := 1.3
    AOTDefaultOpacity := 100
    AOTAutoClickThrough := 0
    AOTClickThroughHotkey := "^!x"
    AOTOpacityUpHotkey := "^!Up"
    AOTOpacityDownHotkey := "^!Down"
    AOTPinnedWindows := Map()
    AOTBorderHwnds := Map()
    AOTWinEventHooks := []
    AOTWinEventCallback := 0
    AOTGdipModule := 0
    AOTGdipToken := 0
    AOTLastSyncTick := 0
    AOTSyncPending := false
    AOTCachedAccentRgb := ReadWindowsAccentRgb()

    OnMessage(0x0320, OnAOTDwmColorChanged) ; WM_DWMCOLORIZATIONCOLORCHANGED

    try {
        valEnabled := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTEnabled")
        if (valEnabled != "")
            AOTEnabled := valEnabled ? 1 : 0
    }
    try {
        valHotkey := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTHotkey")
        if (valHotkey != "")
            AOTHotkey := valHotkey
    }
    try {
        valBorder := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTBorderEnabled")
        if (valBorder != "")
            AOTBorderEnabled := valBorder ? 1 : 0
    }
    try {
        valOpacity := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTDefaultOpacity")
        if (valOpacity != "")
            AOTDefaultOpacity := Max(20, Min(100, Integer(valOpacity)))
    }
    try {
        valAutoCt := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTAutoClickThrough")
        if (valAutoCt != "")
            AOTAutoClickThrough := valAutoCt ? 1 : 0
    }
    try {
        valCtHk := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTClickThroughHotkey")
        AOTClickThroughHotkey := valCtHk
    }
    try {
        valOpUpHk := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTOpacityUpHotkey")
        AOTOpacityUpHotkey := valOpUpHk
    }
    try {
        valOpDnHk := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTOpacityDownHotkey")
        AOTOpacityDownHotkey := valOpDnHk
    }

    ApplyAOTHotkey()
    OnMessage(0x0003, OnAOTOwnGuiMove) ; WM_MOVE
    OnMessage(0x0232, OnAOTOwnGuiExitSizeMove) ; WM_EXITSIZEMOVE
    OnExit(CleanupAlwaysOnTop)
}

OnAOTOwnGuiMove(wParam, lParam, msg, hwnd) {
    global AOTPinnedWindows
    hwnd := Integer(hwnd)
    if (AOTPinnedWindows.Has(hwnd))
        TryFastMoveAOTBorder(hwnd)
}

OnAOTOwnGuiExitSizeMove(wParam, lParam, msg, hwnd) {
    global AOTPinnedWindows
    hwnd := Integer(hwnd)
    if (AOTPinnedWindows.Has(hwnd))
        ScheduleAOTSync(15)
}

GetWindowsAccentRgb() {
    global AOTCachedAccentRgb
    if (AOTCachedAccentRgb < 0)
        AOTCachedAccentRgb := ReadWindowsAccentRgb()
    return AOTCachedAccentRgb
}

OnAOTDwmColorChanged(wParam, lParam, msg, hwnd) {
    global AOTCachedAccentRgb, AOTPinnedWindows
    AOTCachedAccentRgb := ReadWindowsAccentRgb()
    if (AOTPinnedWindows.Count > 0)
        ScheduleAOTSync(30)
}

ReadWindowsAccentRgb() {
    try {
        accentAbgr := RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\DWM", "AccentColor")
        if (accentAbgr != "") {
            accentAbgr := Integer(accentAbgr)
            r := accentAbgr & 0xFF
            g := (accentAbgr >> 8) & 0xFF
            b := (accentAbgr >> 16) & 0xFF
            return (r << 16) | (g << 8) | b
        }
    }
    try {
        colorArgb := RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\DWM", "ColorizationColor")
        if (colorArgb != "")
            return Integer(colorArgb) & 0xFFFFFF
    }
    return 0xFFB900
}

EnsureAOTGdip() {
    global AOTGdipModule, AOTGdipToken
    if (AOTGdipToken)
        return true
    return GdipBeginSession(&AOTGdipModule, &AOTGdipToken)
}

ReleaseAOTGdip() {
    global AOTGdipModule, AOTGdipToken
    if (AOTGdipToken || AOTGdipModule) {
        GdipEndSession(AOTGdipModule, AOTGdipToken)
        AOTGdipModule := 0
        AOTGdipToken := 0
    }
}

ApplyAOTHotkey() {
    global AllHotkeysEnabled, AOTEnabled, AOTHotkey, AOTClickThroughHotkey, AOTOpacityUpHotkey, AOTOpacityDownHotkey
    static registeredHotkey := ""
    static registeredCtHotkey := ""
    static registeredOpUpHotkey := ""
    static registeredOpDnHotkey := ""
    static wheelRegistered := false

    if (registeredHotkey != "") {
        try Hotkey(registeredHotkey, ToggleAlwaysOnTopHotkey, "Off")
        registeredHotkey := ""
    }
    if (registeredCtHotkey != "") {
        try Hotkey(registeredCtHotkey, ToggleAOTClickThroughHotkey, "Off")
        registeredCtHotkey := ""
    }
    if (registeredOpUpHotkey != "") {
        try Hotkey(registeredOpUpHotkey, AOTOpacityUpHotkeyHandler, "Off")
        registeredOpUpHotkey := ""
    }
    if (registeredOpDnHotkey != "") {
        try Hotkey(registeredOpDnHotkey, AOTOpacityDownHotkeyHandler, "Off")
        registeredOpDnHotkey := ""
    }
    if (wheelRegistered) {
        HotIf(AOTWheelHotIf)
        try Hotkey("^!WheelUp", AOTOpacityWheelUp, "Off")
        try Hotkey("^!WheelDown", AOTOpacityWheelDown, "Off")
        HotIf()
        wheelRegistered := false
    }

    if (AllHotkeysEnabled && AOTEnabled) {
        if (AOTHotkey != "") {
            try {
                Hotkey(AOTHotkey, ToggleAlwaysOnTopHotkey, "On")
                registeredHotkey := AOTHotkey
            }
        }
        if (AOTClickThroughHotkey != "") {
            try {
                Hotkey(AOTClickThroughHotkey, ToggleAOTClickThroughHotkey, "On")
                registeredCtHotkey := AOTClickThroughHotkey
            }
        }
        if (AOTOpacityUpHotkey != "") {
            try {
                Hotkey(AOTOpacityUpHotkey, AOTOpacityUpHotkeyHandler, "On")
                registeredOpUpHotkey := AOTOpacityUpHotkey
            }
        }
        if (AOTOpacityDownHotkey != "") {
            try {
                Hotkey(AOTOpacityDownHotkey, AOTOpacityDownHotkeyHandler, "On")
                registeredOpDnHotkey := AOTOpacityDownHotkey
            }
        }
        HotIf(AOTWheelHotIf)
        try {
            Hotkey("^!WheelUp", AOTOpacityWheelUp, "On")
            Hotkey("^!WheelDown", AOTOpacityWheelDown, "On")
            wheelRegistered := true
        }
        HotIf()
    }
}

AOTWheelHotIf(*) {
    global AllHotkeysEnabled, AOTEnabled, AOTPinnedWindows
    return (AllHotkeysEnabled && AOTEnabled && AOTPinnedWindows.Count > 0)
}

ToggleAlwaysOnTopHotkey(*) {
    Send("{Blind}{vkE8}")
    ToggleAlwaysOnTop()
}

ToggleAOTClickThroughHotkey(*) {
    Send("{Blind}{vkE8}")
    ToggleAOTClickThrough()
}

AOTOpacityUpHotkeyHandler(*) {
    Send("{Blind}{vkE8}")
    AdjustAOTOpacity(5)
}

AOTOpacityDownHotkeyHandler(*) {
    Send("{Blind}{vkE8}")
    AdjustAOTOpacity(-5)
}

AOTOpacityWheelUp(*) {
    if (!AdjustAOTOpacityAtCursor(5))
        Send("{Blind}{WheelUp}")
}

AOTOpacityWheelDown(*) {
    if (!AdjustAOTOpacityAtCursor(-5))
        Send("{Blind}{WheelDown}")
}

ToggleAlwaysOnTop(hWnd := 0) {
    global AOTEnabled, AOTPinnedWindows, AOTDefaultOpacity, AOTAutoClickThrough

    if (!AOTEnabled)
        return

    if (!hWnd) {
        hCursorPinned := GetAOTPinnedWindowAtCursor()
        hActive := WinExist("A")
        hWnd := (hActive && AOTPinnedWindows.Has(Integer(hActive))) ? hActive : (hCursorPinned ? hCursorPinned : hActive)
    }
    hWnd := Integer(hWnd)
    if (!hWnd || !IsAOTAllowedWindow(hWnd))
        return

    exStyle := GetWindowLongPtrCompat(hWnd, -20)
    isTopmost := (exStyle & 0x8) != 0

    if (AOTPinnedWindows.Has(hWnd) && isTopmost) {
        UnpinAlwaysOnTopWindow(hWnd)
    } else {
        hadLayered := (exStyle & 0x80000) != 0
        hadTransparent := (exStyle & 0x20) != 0
        origAlpha := ""
        if (hadLayered) {
            try origAlpha := WinGetTransparent("ahk_id " . hWnd)
        }

        DllCall("SetWindowPos", "Ptr", hWnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
        exStyleAfter := GetWindowLongPtrCompat(hWnd, -20)
        if (!(exStyleAfter & 0x8)) {
            ShowAOTFeedback(L("AOT_AdminError"))
            return
        }

        if (!AOTPinnedWindows.Has(hWnd)) {
            AOTPinnedWindows[hWnd] := {
                borderGui: "", borderHwnd: 0, x: -99999, y: -99999, w: 0, h: 0,
                visible: false, clipKey: "", accentRgb: -1, forceZ: false, dashed: false,
                opacity: AOTDefaultOpacity,
                clickThrough: AOTAutoClickThrough ? true : false,
                hadLayered: hadLayered,
                hadTransparent: hadTransparent,
                origAlpha: origAlpha
            }
        }
        ApplyAOTWindowEffects(hWnd)
        StartAOTTracking()
        SyncAllAOTBorders()
    }

    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
}

GetAOTPinnedWindowAtCursor() {
    global AOTPinnedWindows
    if (AOTPinnedWindows.Count = 0)
        return 0
    pt := Buffer(8, 0)
    if (!DllCall("GetCursorPos", "Ptr", pt.Ptr))
        return 0
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")

    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    bestHwnd := 0
    curHwnd := DllCall("GetTopWindow", "Ptr", 0, "Ptr")
    while (curHwnd) {
        hInt := Integer(curHwnd)
        if (AOTPinnedWindows.Has(hInt) && DllCall("IsWindowVisible", "Ptr", hInt) && !DllCall("IsIconic", "Ptr", hInt)) {
            if (GetAOTWindowBounds(hInt, &wx, &wy, &ww, &wh)) {
                if (mx >= wx && mx < wx + ww && my >= wy && my < wy + wh) {
                    bestHwnd := hInt
                    break
                }
            }
        }
        curHwnd := DllCall("GetWindow", "Ptr", curHwnd, "UInt", 2, "Ptr")
    }
    DetectHiddenWindows(dhw)
    return bestHwnd
}

SetAOTWindowOpacity(hWnd, alpha) {
    exStyle := GetWindowLongPtrCompat(hWnd, -20)
    if (!(exStyle & 0x80000))
        SetWindowLongPtrCompat(hWnd, -20, exStyle | 0x80000)
    if (!DllCall("SetLayeredWindowAttributes", "Ptr", hWnd, "UInt", 0, "UChar", alpha, "UInt", 2))
        try WinSetTransparent(alpha, "ahk_id " . hWnd)
}

ApplyAOTWindowEffects(hWnd) {
    global AOTPinnedWindows
    hWnd := Integer(hWnd)
    if (!AOTPinnedWindows.Has(hWnd) || !DllCall("IsWindow", "Ptr", hWnd))
        return
    info := AOTPinnedWindows[hWnd]
    opacity := Max(20, Min(100, Integer(info.opacity)))
    alpha := Round(opacity * 255 / 100)
    exStyle := GetWindowLongPtrCompat(hWnd, -20)

    if (info.clickThrough) {
        if (!(exStyle & 0x80000) || !(exStyle & 0x20))
            SetWindowLongPtrCompat(hWnd, -20, exStyle | 0x80000 | 0x20)
        SetAOTWindowOpacity(hWnd, alpha)
    } else {
        if (!info.hadTransparent && (exStyle & 0x20))
            SetWindowLongPtrCompat(hWnd, -20, exStyle & ~0x20)
        if (opacity < 100) {
            SetAOTWindowOpacity(hWnd, alpha)
        } else if (info.hadLayered) {
            if (info.origAlpha != "") {
                SetAOTWindowOpacity(hWnd, Integer(info.origAlpha))
            } else {
                SetAOTWindowOpacity(hWnd, 255)
            }
        } else {
            try WinSetTransparent("Off", "ahk_id " . hWnd)
        }
    }
}

RestoreAOTWindowEffects(hWnd, info) {
    hWnd := Integer(hWnd)
    if (!DllCall("IsWindow", "Ptr", hWnd))
        return
    exStyle := GetWindowLongPtrCompat(hWnd, -20)
    if (!info.hadTransparent && (exStyle & 0x20))
        SetWindowLongPtrCompat(hWnd, -20, exStyle & ~0x20)
    if (!info.hadLayered) {
        try WinSetTransparent("Off", "ahk_id " . hWnd)
    } else if (info.origAlpha != "") {
        try WinSetTransparent(info.origAlpha, "ahk_id " . hWnd)
    }
}

ToggleAOTClickThrough(hWnd := 0) {
    global AOTEnabled, AOTPinnedWindows
    if (!AOTEnabled)
        return
    if (!hWnd) {
        hWnd := GetAOTPinnedWindowAtCursor()
        if (!hWnd) {
            hActive := Integer(WinExist("A"))
            if (hActive && AOTPinnedWindows.Has(hActive))
                hWnd := hActive
            else if (AOTPinnedWindows.Count = 1) {
                for k in AOTPinnedWindows
                    hWnd := Integer(k)
            }
        }
    }
    hWnd := Integer(hWnd)
    if (!hWnd || !AOTPinnedWindows.Has(hWnd)) {
        ShowAOTFeedback(L("AOT_ClickThroughNeedPin"))
        return
    }
    info := AOTPinnedWindows[hWnd]
    info.clickThrough := !info.clickThrough
    ApplyAOTWindowEffects(hWnd)
    SyncAllAOTBorders()
}

AdjustAOTOpacity(delta) {
    global AOTEnabled, AOTPinnedWindows
    if (!AOTEnabled || AOTPinnedWindows.Count = 0)
        return false
    hWnd := GetAOTPinnedWindowAtCursor()
    if (!hWnd) {
        hActive := Integer(WinExist("A"))
        if (hActive && AOTPinnedWindows.Has(hActive))
            hWnd := hActive
        else if (AOTPinnedWindows.Count = 1) {
            for k in AOTPinnedWindows
                hWnd := Integer(k)
        }
    }
    if (!hWnd || !AOTPinnedWindows.Has(hWnd))
        return false
    return ApplyAOTOpacityDelta(hWnd, delta)
}

AdjustAOTOpacityAtCursor(delta) {
    global AOTEnabled, AOTPinnedWindows
    if (!AOTEnabled || AOTPinnedWindows.Count = 0)
        return false
    hWnd := GetAOTPinnedWindowAtCursor()
    if (!hWnd || !AOTPinnedWindows.Has(hWnd))
        return false
    return ApplyAOTOpacityDelta(hWnd, delta)
}

ApplyAOTOpacityDelta(hWnd, delta) {
    global AOTPinnedWindows
    info := AOTPinnedWindows[hWnd]
    newOpacity := Max(20, Min(100, Integer(info.opacity) + delta))
    if (newOpacity != info.opacity) {
        info.opacity := newOpacity
        ApplyAOTWindowEffects(hWnd)
    }
    ShowAOTFeedback(L("AOT_OpacityOsd") . info.opacity . "%")
    return true
}

ApplyDefaultOpacityToPinnedWindows() {
    global AOTPinnedWindows, AOTDefaultOpacity
    for hWnd, info in AOTPinnedWindows {
        info.opacity := AOTDefaultOpacity
        ApplyAOTWindowEffects(hWnd)
    }
}

SetWindowLongPtrCompat(hWnd, idx, val) {
    if (A_PtrSize = 8)
        return DllCall("SetWindowLongPtr", "Ptr", hWnd, "Int", idx, "Ptr", val, "Ptr")
    return DllCall("SetWindowLong", "Ptr", hWnd, "Int", idx, "Int", val, "Int")
}

GetWindowLongPtrCompat(hWnd, idx) {
    if (A_PtrSize = 8)
        return DllCall("GetWindowLongPtr", "Ptr", hWnd, "Int", idx, "Ptr")
    return DllCall("GetWindowLong", "Ptr", hWnd, "Int", idx, "Int")
}

IsAOTAllowedWindow(hWnd) {
    global AOTBorderHwnds
    if (!hWnd || !DllCall("IsWindow", "Ptr", hWnd))
        return false

    if (AOTBorderHwnds.Has(Integer(hWnd)))
        return false

    if (GetWindowLongPtrCompat(hWnd, -16) & 0x40000000)
        return false

    winClass := ""
    try winClass := WinGetClass("ahk_id " . hWnd)
    static blockedClasses := Map(
        "Progman", 1,
        "WorkerW", 1,
        "Shell_TrayWnd", 1,
        "Shell_SecondaryTrayWnd", 1,
        "Windows.UI.Core.CoreWindow", 1,
        "MultitaskingViewFrame", 1,
        "TaskListThumbnailWnd", 1,
        "NotifyIconOverflowWindow", 1,
        "#32768", 1,
        "tooltips_class32", 1
    )

    if (blockedClasses.Has(winClass))
        return false

    if (!GetAOTWindowBounds(hWnd, &wx, &wy, &ww, &wh) || ww <= 0 || wh <= 0)
        return false

    return true
}

StartAOTTracking() {
    global AOTWinEventHooks, AOTWinEventCallback

    if (!AOTWinEventCallback)
        AOTWinEventCallback := CallbackCreate(AOTWinEventProc, "Fast", 7)

    if (AOTWinEventHooks.Length = 0 && AOTWinEventCallback) {
        h1 := DllCall("SetWinEventHook", "UInt", 0x0003, "UInt", 0x0003, "Ptr", 0, "Ptr", AOTWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
        h2 := DllCall("SetWinEventHook", "UInt", 0x0016, "UInt", 0x0017, "Ptr", 0, "Ptr", AOTWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
        h3 := DllCall("SetWinEventHook", "UInt", 0x8001, "UInt", 0x8004, "Ptr", 0, "Ptr", AOTWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
        h4 := DllCall("SetWinEventHook", "UInt", 0x800B, "UInt", 0x800B, "Ptr", 0, "Ptr", AOTWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
        h5 := DllCall("SetWinEventHook", "UInt", 0x8017, "UInt", 0x8018, "Ptr", 0, "Ptr", AOTWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
        for hHook in [h1, h2, h3, h4, h5] {
            if (hHook)
                AOTWinEventHooks.Push(hHook)
        }
    }
}

StopAOTTracking() {
    global AOTWinEventHooks, AOTSyncPending
    SetTimer(AOTSyncSoonTimer, 0)
    AOTSyncPending := false
    for hHook in AOTWinEventHooks {
        if (hHook)
            DllCall("UnhookWinEvent", "Ptr", hHook)
    }
    AOTWinEventHooks := []
}

AOTWinEventProc(hWinEventHook, event, hWnd, idObject, idChild, dwEventThread, dwmsEventTime) {
    global AOTPinnedWindows, AOTBorderHwnds

    if (event >= 0x8000 && idObject != 0)
        return
    if (AOTPinnedWindows.Count = 0)
        return

    if (event = 0x0003 || event = 0x0016 || event = 0x0017 || event = 0x8004) {
        ScheduleAOTSync(15)
        return
    }

    hWnd := Integer(hWnd)
    if (AOTPinnedWindows.Has(hWnd)) {
        if (event = 0x800B) {
            movedOnly := TryFastMoveAOTBorder(hWnd)
            if (!movedOnly || AOTPinnedWindows.Count > 1)
                ScheduleAOTSync(30)
        } else if (event = 0x8001 || event = 0x8002 || event = 0x8003 || event = 0x8017 || event = 0x8018) {
            ScheduleAOTSync(10)
        }
    } else if (!AOTBorderHwnds.Has(hWnd) && (GetWindowLongPtrCompat(hWnd, -20) & 0x8)) {
        if (event = 0x800B || event = 0x8002 || event = 0x8003 || event = 0x8017 || event = 0x8018)
            ScheduleAOTSync(30)
    }
}

ScheduleAOTSync(delayMs) {
    global AOTSyncPending
    if (AOTSyncPending)
        return
    AOTSyncPending := true
    SetTimer(AOTSyncSoonTimer, -delayMs)
}

AOTSyncSoonTimer() {
    global AOTSyncPending
    AOTSyncPending := false
    SyncAllAOTBorders()
}

TryFastMoveAOTBorder(hWnd) {
    global AOTPinnedWindows, AOTBorderEnabled
    if (!AOTBorderEnabled || !AOTPinnedWindows.Has(hWnd))
        return false
    info := AOTPinnedWindows[hWnd]
    if (!info || !info.visible || !info.borderHwnd || !DllCall("IsWindow", "Ptr", info.borderHwnd))
        return false
    if (!GetAOTWindowBounds(hWnd, &wx, &wy, &ww, &wh) || ww <= 0 || wh <= 0)
        return false
    pad := 1
    bx := wx - pad
    by := wy - pad
    bw := ww + (pad * 2)
    bh := wh + (pad * 2)
    if (bw != info.w || bh != info.h)
        return false
    if (bx != info.x || by != info.y) {
        DllCall("SetWindowPos", "Ptr", info.borderHwnd, "Ptr", 0, "Int", bx, "Int", by, "Int", 0, "Int", 0, "UInt", 0x0055)
        info.x := bx
        info.y := by
    }
    return true
}

UnpinAlwaysOnTopWindow(hWnd) {
    global AOTPinnedWindows
    hWnd := Integer(hWnd)
    if (AOTPinnedWindows.Has(hWnd)) {
        RestoreAOTWindowEffects(hWnd, AOTPinnedWindows[hWnd])
        DestroyAOTBorderGui(AOTPinnedWindows[hWnd])
        AOTPinnedWindows.Delete(hWnd)
    }
    if (DllCall("IsWindow", "Ptr", hWnd))
        DllCall("SetWindowPos", "Ptr", hWnd, "Ptr", -2, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
    if (AOTPinnedWindows.Count = 0) {
        StopAOTTracking()
        ReleaseAOTGdip()
    } else {
        SyncAllAOTBorders()
    }
}

UnpinAllAlwaysOnTop(*) {
    global AOTPinnedWindows
    keys := []
    for hWnd in AOTPinnedWindows
        keys.Push(hWnd)
    for hWnd in keys {
        hWnd := Integer(hWnd)
        if (AOTPinnedWindows.Has(hWnd)) {
            RestoreAOTWindowEffects(hWnd, AOTPinnedWindows[hWnd])
            DestroyAOTBorderGui(AOTPinnedWindows[hWnd])
            AOTPinnedWindows.Delete(hWnd)
        }
        if (DllCall("IsWindow", "Ptr", hWnd))
            DllCall("SetWindowPos", "Ptr", hWnd, "Ptr", -2, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
    }
    StopAOTTracking()
    ReleaseAOTGdip()
    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
}

CleanupAlwaysOnTop(*) {
    global AOTWinEventCallback
    UnpinAllAlwaysOnTop()
    if (AOTWinEventCallback) {
        CallbackFree(AOTWinEventCallback)
        AOTWinEventCallback := 0
    }
    return 0
}

SyncAllAOTBorders() {
    global AOTPinnedWindows, AOTLastSyncTick, AOTSyncPending
    AOTSyncPending := false
    AOTLastSyncTick := A_TickCount

    if (AOTPinnedWindows.Count = 0) {
        StopAOTTracking()
        return
    }

    toRemove := []
    for hWnd, info in AOTPinnedWindows {
        if (!DllCall("IsWindow", "Ptr", hWnd)) {
            toRemove.Push(hWnd)
            continue
        }
        if (!(GetWindowLongPtrCompat(hWnd, -20) & 0x8)) {
            DllCall("SetWindowPos", "Ptr", hWnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
            info.forceZ := true
        }
    }

    for hWnd in toRemove {
        if (AOTPinnedWindows.Has(hWnd)) {
            DestroyAOTBorderGui(AOTPinnedWindows[hWnd])
            AOTPinnedWindows.Delete(hWnd)
        }
    }

    if (AOTPinnedWindows.Count = 0) {
        StopAOTTracking()
        ReleaseAOTGdip()
        if (IsSet(UpdateTrayTip))
            UpdateTrayTip()
        return
    }

    belowNormalList := []
    topmostOccluders := Map()
    zRanks := GetAOTPinnedZOrderRanks(&belowNormalList, &topmostOccluders)
    hMenu := WinExist("ahk_class #32768")
    menuOpen := (hMenu && DllCall("IsWindowVisible", "Ptr", hMenu)) ? true : false
    shellOverlay := IsAOTShellOverlayActive()

    if (!menuOpen && !shellOverlay && belowNormalList.Length > 0) {
        for hTarget in belowNormalList {
            DllCall("SetWindowPos", "Ptr", hTarget, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
            if (AOTPinnedWindows.Has(hTarget))
                AOTPinnedWindows[hTarget].forceZ := true
        }
        zRanks := GetAOTPinnedZOrderRanks(&belowNormalList, &topmostOccluders)
    }

    if (shellOverlay) {
        for _, info in AOTPinnedWindows
            HideAOTBorderGui(info)
        return
    }

    accentRgb := GetWindowsAccentRgb()
    for hWnd in AOTPinnedWindows
        UpdateAOTBorderForWindow(hWnd, zRanks, accentRgb, topmostOccluders.Has(hWnd) ? topmostOccluders[hWnd] : [])
}

IsAOTShellOverlayActive() {
    hFg := DllCall("GetForegroundWindow", "Ptr")
    if (!hFg)
        return false
    fgProc := ""
    fgClass := ""
    try fgProc := StrLower(WinGetProcessName("ahk_id " . hFg))
    if (fgProc = "startmenuexperiencehost.exe" || fgProc = "searchhost.exe" || fgProc = "shellexperiencehost.exe" || fgProc = "searchapp.exe")
        return true
    try fgClass := WinGetClass("ahk_id " . hFg)
    if (fgClass = "Windows.UI.Core.CoreWindow")
        return true
    return false
}

GetAOTPinnedZOrderRanks(&belowNormalList := "", &topmostOccluders := "") {
    global AOTPinnedWindows, AOTBorderHwnds
    ranks := Map()
    belowNormalList := []
    topmostOccluders := Map()
    total := AOTPinnedWindows.Count
    if (!total)
        return ranks

    curr := DllCall("GetTopWindow", "Ptr", 0, "Ptr")
    rank := 0
    sawNormalWindow := false
    topmostAbove := []
    while (curr) {
        currInt := Integer(curr)
        if (AOTPinnedWindows.Has(currInt)) {
            rank++
            ranks[currInt] := rank
            occCopy := []
            for hOcc in topmostAbove
                occCopy.Push(hOcc)
            topmostOccluders[currInt] := occCopy

            if (sawNormalWindow || !(GetWindowLongPtrCompat(currInt, -20) & 0x8))
                belowNormalList.Push(currInt)
            topmostAbove.Push(currInt)
            if (rank >= total)
                break
        } else if (!AOTBorderHwnds.Has(currInt) && DllCall("IsWindowVisible", "Ptr", curr)) {
            if (GetWindowLongPtrCompat(curr, -20) & 0x8) {
                cls := ""
                try cls := WinGetClass("ahk_id " . curr)
                if (cls != "Shell_TrayWnd" && cls != "Shell_SecondaryTrayWnd")
                    topmostAbove.Push(currInt)
            } else {
                sawNormalWindow := true
            }
        }
        curr := DllCall("GetWindow", "Ptr", curr, "UInt", 2, "Ptr")
    }
    return ranks
}

UpdateAOTBorderForWindow(hWnd, zRanks := "", accentRgb := -1, occList := "") {
    global AOTPinnedWindows, AOTBorderHwnds, AOTBorderEnabled, AOTBorderAlpha, AOTBorderThickness

    if (!AOTPinnedWindows.Has(hWnd))
        return
    info := AOTPinnedWindows[hWnd]

    if (!AOTBorderEnabled) {
        HideAOTBorderGui(info)
        return
    }

    minMax := 0
    try minMax := WinGetMinMax("ahk_id " . hWnd)
    if (minMax = -1 || !DllCall("IsWindowVisible", "Ptr", hWnd)) {
        HideAOTBorderGui(info)
        return
    }
    cloaked := 0
    DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hWnd, "UInt", 14, "UInt*", &cloaked, "UInt", 4)
    if (cloaked) {
        HideAOTBorderGui(info)
        return
    }

    if (!GetAOTWindowBounds(hWnd, &wx, &wy, &ww, &wh) || ww <= 0 || wh <= 0) {
        HideAOTBorderGui(info)
        return
    }

    if (IsAOTWindowFullscreen(hWnd, wx, wy, ww, wh)) {
        HideAOTBorderGui(info)
        return
    }

    pad := 1
    bx := wx - pad
    by := wy - pad
    bw := ww + (pad * 2)
    bh := wh + (pad * 2)

    if (accentRgb < 0)
        accentRgb := GetWindowsAccentRgb()

    if (!IsObject(occList)) {
        GetAOTPinnedZOrderRanks(&dummyBelow, &topmostOccluders)
        occList := topmostOccluders.Has(hWnd) ? topmostOccluders[hWnd] : []
    }
    occluders := []
    clipKey := ""
    for otherHwnd in occList {
        if (otherHwnd = hWnd)
            continue
        oMinMax := 0
        try oMinMax := WinGetMinMax("ahk_id " . otherHwnd)
        if (oMinMax = -1 || !DllCall("IsWindowVisible", "Ptr", otherHwnd))
            continue
        oCloaked := 0
        DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", otherHwnd, "UInt", 14, "UInt*", &oCloaked, "UInt", 4)
        if (oCloaked)
            continue
        if (!GetAOTWindowBounds(otherHwnd, &ox, &oy, &ow, &oh) || ow <= 0 || oh <= 0)
            continue

        rl := ox - bx
        rt := oy - by
        if (rl + ow > 0 && rt + oh > 0 && rl < bw && rt < bh) {
            occluders.Push({ l: rl, t: rt, w: ow, h: oh })
            clipKey .= rl . "," . rt . "," . ow . "," . oh . ";"
        }
    }

    if (!info.borderHwnd || !DllCall("IsWindow", "Ptr", info.borderHwnd)) {
        bGui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20 +E0x80000 +E0x08000000")
        bGui.Show("NoActivate Hide x" . bx . " y" . by . " w" . bw . " h" . bh)
        info.borderGui := bGui
        info.borderHwnd := bGui.Hwnd
        AOTBorderHwnds[Integer(bGui.Hwnd)] := 1
        info.x := -99999
        info.y := -99999
        info.w := 0
        info.h := 0
        info.visible := false
        info.clipKey := "__init__"
        info.accentRgb := -1
        info.forceZ := true
    }

    hBorder := info.borderHwnd
    isDashed := info.HasOwnProp("clickThrough") ? !!info.clickThrough : false
    sizeChanged := (bw != info.w || bh != info.h)
    clipChanged := (clipKey != info.clipKey)
    colorChanged := (accentRgb != info.accentRgb)
    dashChanged := (!info.HasOwnProp("dashed") || isDashed != info.dashed)
    posChanged := (bx != info.x || by != info.y)

    if (sizeChanged || clipChanged || colorChanged || dashChanged || !info.visible) {
        radius := GetAOTWindowCornerRadius(hWnd)
        borderColor := isDashed ? 0xFF6D00 : (accentRgb & 0xFFFFFF)
        borderAlpha := isDashed ? 240 : AOTBorderAlpha
        borderThick := isDashed ? (AOTBorderThickness * 2.0) : AOTBorderThickness
        argb := ((borderAlpha & 0xFF) << 24) | borderColor
        if (DrawAOTBorderGdip(hBorder, bx, by, bw, bh, radius, borderThick, argb, occluders, isDashed)) {
            info.x := bx
            info.y := by
            info.w := bw
            info.h := bh
            info.clipKey := clipKey
            info.accentRgb := accentRgb
            info.dashed := isDashed
            if (!info.visible || info.forceZ) {
                DllCall("SetWindowPos", "Ptr", hBorder, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0053)
                info.visible := true
                info.forceZ := false
            }
        }
    } else if (posChanged || info.forceZ) {
        if (info.forceZ) {
            DllCall("SetWindowPos", "Ptr", hBorder, "Ptr", -1, "Int", bx, "Int", by, "Int", 0, "Int", 0, "UInt", 0x0051)
            info.forceZ := false
        } else {
            DllCall("SetWindowPos", "Ptr", hBorder, "Ptr", 0, "Int", bx, "Int", by, "Int", 0, "Int", 0, "UInt", 0x0055)
        }
        info.x := bx
        info.y := by
    }
}

GetAOTWindowCornerRadius(hWnd) {
    if (A_OSVersion != "" && SubStr(A_OSVersion, 1, 3) = "10.") {
        ver := StrSplit(A_OSVersion, ".")
        if (ver.Length >= 3 && Integer(ver[3]) < 22000)
            return 0
    }
    cornerPref := 0
    hr := DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hWnd, "UInt", 33, "UInt*", &cornerPref, "UInt", 4)
    if (hr != 0)
        return 0
    if (cornerPref = 1)
        return 0
    if (cornerPref = 3)
        return 4 * (A_ScreenDPI / 96)
    return 8 * (A_ScreenDPI / 96)
}

DrawAOTBorderGdip(hBorder, bx, by, bw, bh, radius, penWidth, argb, occluders, isDashed := false) {
    if (!EnsureAOTGdip() || bw <= 2 || bh <= 2)
        return false

    pBitmap := 0, pGraphics := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", bw, "Int", bh, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBitmap)
    if (!pBitmap)
        return false
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics)
    if (!pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return false
    }
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", pGraphics, "Int", 2)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", 0x00000000)

    for occ in occluders {
        DllCall("gdiplus\GdipSetClipRect", "Ptr", pGraphics, "Float", occ.l, "Float", occ.t, "Float", occ.w, "Float", occ.h, "Int", 4)
    }

    rx := 0.5
    ry := 0.5
    rw := bw - 1.0
    rh := bh - 1.0
    maxR := (rw < rh ? rw : rh) / 2.0
    if (radius > maxR)
        radius := maxR

    pPath := 0, pPen := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    if (pPath) {
        if (radius > 0.5) {
            d := radius * 2.0
            DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", rx, "Float", ry, "Float", d, "Float", d, "Float", 180.0, "Float", 90.0)
            DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", rx + rw - d, "Float", ry, "Float", d, "Float", d, "Float", 270.0, "Float", 90.0)
            DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", rx + rw - d, "Float", ry + rh - d, "Float", d, "Float", d, "Float", 0.0, "Float", 90.0)
            DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", rx, "Float", ry + rh - d, "Float", d, "Float", d, "Float", 90.0, "Float", 90.0)
            DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)
        } else {
            DllCall("gdiplus\GdipAddPathRectangle", "Ptr", pPath, "Float", rx, "Float", ry, "Float", rw, "Float", rh)
        }

        DllCall("gdiplus\GdipCreatePen1", "UInt", argb, "Float", penWidth, "Int", 2, "Ptr*", &pPen)
        if (pPen) {
            if (isDashed) {
                dashArr := Buffer(8, 0)
                NumPut("Float", 6.0, dashArr, 0)
                NumPut("Float", 4.0, dashArr, 4)
                DllCall("gdiplus\GdipSetPenDashArray", "Ptr", pPen, "Ptr", dashArr.Ptr, "Int", 2)
            }
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pPen, "Ptr", pPath)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    GdipReleaseCanvas(pBitmap, pGraphics)
    if (!hBitmap)
        return false

    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hBitmap, "Ptr")

    ptDst := Buffer(8, 0), NumPut("Int", bx, "Int", by, ptDst)
    sz := Buffer(8, 0), NumPut("Int", bw, "Int", bh, sz)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0), NumPut("UChar", 0, "UChar", 0, "UChar", 255, "UChar", 1, blend)

    ok := DllCall("UpdateLayeredWindow", "Ptr", hBorder, "Ptr", hdcScreen, "Ptr", ptDst.Ptr, "Ptr", sz.Ptr, "Ptr", hdcMem, "Ptr", ptSrc.Ptr, "UInt", 0, "Ptr", blend.Ptr, "UInt", 2)

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteObject", "Ptr", hBitmap)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    return ok ? true : false
}

GetAOTWindowBounds(hWnd, &x, &y, &w, &h) {
    rect := Buffer(16, 0)
    hr := DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hWnd, "UInt", 9, "Ptr", rect.Ptr, "UInt", 16)
    if (hr != 0) {
        if (!DllCall("GetWindowRect", "Ptr", hWnd, "Ptr", rect.Ptr))
            return false
    }
    left := NumGet(rect, 0, "Int")
    top := NumGet(rect, 4, "Int")
    right := NumGet(rect, 8, "Int")
    bottom := NumGet(rect, 12, "Int")
    x := left
    y := top
    w := right - left
    h := bottom - top
    return true
}

IsAOTWindowFullscreen(hWnd, bx, by, bw, bh) {
    hMon := DllCall("MonitorFromWindow", "Ptr", hWnd, "UInt", 2, "Ptr")
    if (!hMon)
        return false

    mi := Buffer(40, 0)
    NumPut("UInt", 40, mi, 0)
    if (!DllCall("GetMonitorInfo", "Ptr", hMon, "Ptr", mi.Ptr))
        return false

    monLeft   := NumGet(mi, 4, "Int")
    monTop    := NumGet(mi, 8, "Int")
    monRight  := NumGet(mi, 12, "Int")
    monBottom := NumGet(mi, 16, "Int")

    return (bx <= monLeft + 1 && by <= monTop + 1 && (bx + bw) >= monRight - 1 && (by + bh) >= monBottom - 1)
}

HideAOTBorderGui(info) {
    if (info && info.visible && info.borderHwnd) {
        DllCall("ShowWindow", "Ptr", info.borderHwnd, "Int", 0)
        info.visible := false
    }
}

DestroyAOTBorderGui(info) {
    global AOTBorderHwnds
    if (info && info.borderHwnd) {
        AOTBorderHwnds.Delete(Integer(info.borderHwnd))
        if (IsObject(info.borderGui))
            try info.borderGui.Destroy()
        info.borderGui := ""
        info.borderHwnd := 0
        info.visible := false
        info.clipKey := ""
        info.accentRgb := -1
        info.forceZ := false
    }
}

RefreshAllAOTBorders() {
    SyncAllAOTBorders()
}

FormatAOTHotkeyText(hk) {
    if (IsSet(FormatHotkeyText))
        return FormatHotkeyText(hk)
    return hk
}

ShowAOTFeedback(msg) {
    ToolTip(msg)
    SetTimer(() => ToolTip(), -1200)
}
