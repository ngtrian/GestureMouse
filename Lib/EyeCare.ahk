; EyeCare.ahk - Nhắc nghỉ mắt thông minh theo quy tắc 20-20-20 (AutoHotkey v2)
#Requires AutoHotkey v2.0

global EyeCareEnabled := 0
global EyeCareWorkMinutes := 20
global EyeCareBreakSeconds := 20
global EyeCareDimScreen := 0

global EyeCareWorkElapsedSec := 0
global EyeCareBreakRemaining := 0
global EyeCarePhase := ""
global EyeCareBannerGui := ""
global EyeCareBannerHwnd := 0
global EyeCareDimGui := ""
global EyeCareDimTxt := ""

global EyeCareGdipModule := 0
global EyeCareGdipToken := 0
global EyeCareOsdBitmap := 0
global EyeCareOsdW := 0
global EyeCareOsdH := 0
global EyeCareOsdX := 0
global EyeCareOsdY := 0
global EyeCareOsdHover := ""
global EyeCareOsdBtnRects := Map()
global EyeCareOsdMsgHooked := false
global EyeCareIsPreview := false
global EyeCareAnimTick := 0
global EyeCareAnimModeOffset := 0

InitEyeCare() {
    global EyeCareEnabled, EyeCareWorkMinutes, EyeCareBreakSeconds, EyeCareDimScreen

    EyeCareEnabled := 0
    EyeCareWorkMinutes := 20
    EyeCareBreakSeconds := 20
    EyeCareDimScreen := 0

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try {
        vEn := RegRead(regKey, "EyeCareEnabled")
        if (vEn != "")
            EyeCareEnabled := vEn ? 1 : 0
    }
    try {
        vWm := RegRead(regKey, "EyeCareWorkMinutes")
        if (vWm != "")
            EyeCareWorkMinutes := Max(1, Min(240, Integer(vWm)))
    }
    try {
        vBs := RegRead(regKey, "EyeCareBreakSeconds")
        if (vBs != "")
            EyeCareBreakSeconds := Max(5, Min(300, Integer(vBs)))
    }
    try {
        vDim := RegRead(regKey, "EyeCareDimScreen")
        if (vDim != "")
            EyeCareDimScreen := vDim ? 1 : 0
    }

    UpdateEyeCareTimerState()
    OnExit(CleanupEyeCare)
}

SaveEyeCareSettings() {
    global EyeCareEnabled, EyeCareWorkMinutes, EyeCareBreakSeconds, EyeCareDimScreen
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(EyeCareEnabled ? 1 : 0, "REG_DWORD", regKey, "EyeCareEnabled")
    try RegWrite(Integer(EyeCareWorkMinutes), "REG_DWORD", regKey, "EyeCareWorkMinutes")
    try RegWrite(Integer(EyeCareBreakSeconds), "REG_DWORD", regKey, "EyeCareBreakSeconds")
    try RegWrite(EyeCareDimScreen ? 1 : 0, "REG_DWORD", regKey, "EyeCareDimScreen")
}

UpdateEyeCareTimerState() {
    global EyeCareEnabled, EyeCareWorkElapsedSec
    if (EyeCareEnabled) {
        SetTimer(CheckEyeCareWorkTick, 5000)
    } else {
        SetTimer(CheckEyeCareWorkTick, 0)
        EyeCareWorkElapsedSec := 0
        CloseEyeCareBreakUI()
    }
}

CheckEyeCareWorkTick() {
    global EyeCareEnabled, EyeCareWorkMinutes, EyeCareWorkElapsedSec
    global EyeCareBannerGui, EyeCareDimGui, isLocked

    if (!EyeCareEnabled)
        return
    if (IsObject(EyeCareBannerGui) || IsObject(EyeCareDimGui))
        return

    if (isLocked || (IsSet(IsWindowsLockScreenActive) && IsWindowsLockScreenActive()))
        return
    if (IsSet(IsUserBusyWatchingVideo) && IsUserBusyWatchingVideo())
        return

    ; Tự đặt lại chu kỳ nếu người dùng đã rời máy (idle) >= 2 phút
    if (A_TimeIdlePhysical >= 120000) {
        EyeCareWorkElapsedSec := 0
        return
    }

    EyeCareWorkElapsedSec += 5
    if (EyeCareWorkElapsedSec >= EyeCareWorkMinutes * 60) {
        EyeCareWorkElapsedSec := 0
        ShowEyeCareBreakPrompt()
    }
}

ShowEyeCareBreakPrompt() {
    StartEyeCareOsdSession("pre", 8, false)
}

PreviewEyeCareOsd() {
    global EyeCareBreakSeconds
    StartEyeCareOsdSession("break", EyeCareBreakSeconds, true)
}

StartEyeCareOsdSession(phase, durationSec, isPreview) {
    global EyeCareBreakRemaining, EyeCarePhase, EyeCareIsPreview
    global EyeCareBannerGui, EyeCareBannerHwnd, EyeCareOsdHover, EyeCareOsdMsgHooked
    global EyeCareAnimTick, EyeCareAnimModeOffset

    CloseEyeCareBreakUI()
    if (!EnsureEyeCareGdip())
        return

    EyeCarePhase := phase
    EyeCareBreakRemaining := durationSec
    EyeCareIsPreview := isPreview
    EyeCareOsdHover := ""
    EyeCareAnimTick := 0
    EyeCareAnimModeOffset := 0

    if (!EyeCareOsdMsgHooked) {
        OnMessage(0x0200, OnEyeCareOsdMouseMove)
        OnMessage(0x0201, OnEyeCareOsdLButtonDown)
        OnMessage(0x02A3, OnEyeCareOsdMouseLeave)
        EyeCareOsdMsgHooked := true
    }

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x08000000 -DPIScale")
    EyeCareBannerGui := g
    EyeCareBannerHwnd := g.Hwnd

    RenderAndShowEyeCareOsd(true)
    SetTimer(EyeCareBreakCountdownTick, 1000)
    SetTimer(EyeCareOsdAnimTick, 33)
}

EyeCareOsdAnimTick() {
    global EyeCareBannerGui, EyeCareBannerHwnd, EyeCareAnimTick
    if (!EyeCareBannerHwnd || !IsObject(EyeCareBannerGui)) {
        SetTimer(EyeCareOsdAnimTick, 0)
        return
    }
    EyeCareAnimTick += 1
    RenderAndShowEyeCareOsd(false)
}

EnsureEyeCareGdip() {
    global EyeCareGdipModule, EyeCareGdipToken
    if (EyeCareGdipToken)
        return true
    if (!EyeCareGdipModule)
        EyeCareGdipModule := DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    if (!EyeCareGdipModule)
        return false
    si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
    NumPut("UInt", 1, si, 0)
    token := 0
    if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &token, "Ptr", si, "Ptr", 0) != 0)
        return false
    EyeCareGdipToken := token
    return true
}

RenderAndShowEyeCareOsd(isFirstShow := false) {
    global EyeCareBannerGui, EyeCareBannerHwnd, EyeCareOsdBitmap
    global EyeCareOsdW, EyeCareOsdH, EyeCareOsdX, EyeCareOsdY
    global EyeCareBreakRemaining, EyeCarePhase, EyeCareOsdHover, EyeCareOsdBtnRects
    global EyeCareAnimTick, EyeCareAnimModeOffset

    if (!EyeCareBannerHwnd)
        return

    prevW := EyeCareOsdW
    prevH := EyeCareOsdH
    EyeCareOsdBtnRects := Map()
    scale := A_ScreenDPI / 96.0
    labelTxt := (EyeCarePhase = "pre")
        ? Format(L("Eye_OsdPreLabel"), EyeCareBreakRemaining)
        : Format(L("Eye_OsdLabel"), EyeCareBreakRemaining)
    snoozeTxt := L("Eye_SnoozeBtn")

    ; Đo bề rộng text để khung OSD tự co giãn hợp lý theo ngôn ngữ và DPI
    labelW := MeasureEyeCareTextWidth(labelTxt, 13.5 * scale, true)
    snoozeTextW := MeasureEyeCareTextWidth(snoozeTxt, 11.0 * scale, false)

    snoozeBtnW := Max(96.0 * scale, snoozeTextW + 28.0 * scale)
    btnH := 28.0 * scale
    closeBtnSize := 24.0 * scale

    osdW := Round(Max(248.0 * scale, labelW + 64.0 * scale, snoozeBtnW + 64.0 * scale))
    osdH := Round(174.0 * scale)

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    maxW := Round((waR - waL) * 0.92)
    if (osdW > maxW)
        osdW := maxW
    osdX := Round(waL + (waR - waL - osdW) / 2)
    osdY := Round(waT + (waB - waT - osdH) / 2)

    EyeCareOsdW := osdW
    EyeCareOsdH := osdH
    EyeCareOsdX := osdX
    EyeCareOsdY := osdY

    if (EyeCareOsdBitmap) {
        DllCall("DeleteObject", "Ptr", EyeCareOsdBitmap)
        EyeCareOsdBitmap := 0
    }

    pBitmap := 0, pGraphics := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", osdW, "Int", osdH, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBitmap)
    if (!pBitmap)
        return
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics)
    if (!pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return
    }

    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", pGraphics, "Int", 2)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", 0x00000000)

    accentColor := IsSet(GetWindowsOsdAccentColor) ? GetWindowsOsdAccentColor() : 0xFF38BDF8
    accentRgb := accentColor & 0x00FFFFFF

    ; Nền thẻ tối dịu ở giữa màn hình + viền tinh tế đồng bộ OSD hệ thống
    radius := 20.0 * scale
    pPath := EyeCareCreateRoundedRectPath(1.0, 1.0, osdW - 2.0, osdH - 2.0, radius)
    if (pPath) {
        EyeCareFillPath(pGraphics, pPath, 0xEB1F2124)
        EyeCareStrokePath(pGraphics, pPath, 0x28FFFFFF, 1.2 * scale)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }

    ; Nút đóng tròn × ở góc trên bên phải
    closeX := osdW - 12.0 * scale - closeBtnSize
    closeY := 12.0 * scale
    closeHover := (EyeCareOsdHover = "close")
    closeBg := closeHover ? 0x36FFFFFF : 0x14FFFFFF
    EyeCareFillEllipse(pGraphics, closeX, closeY, closeBtnSize, closeBtnSize, closeBg)
    DrawEyeCareCloseX(pGraphics, closeX + closeBtnSize / 2.0, closeY + closeBtnSize / 2.0, closeBtnSize * 0.22, closeHover ? 0xFFFFFFFF : 0xCCCBD5E1, scale)
    EyeCareOsdBtnRects["close"] := {x: closeX, y: closeY, w: closeBtnSize, h: closeBtnSize}

    ; Vùng hình động thư giãn mắt (nhấn vào để đổi kiểu hình động, hoặc tự luân chuyển mỗi ~7 giây)
    animX := 24.0 * scale
    animY := 18.0 * scale
    animW := osdW - 48.0 * scale
    animH := 74.0 * scale
    animCx := osdW / 2.0
    animCy := animY + (animH - 8.0 * scale) / 2.0
    EyeCareOsdBtnRects["anim"] := {x: animX, y: animY, w: animW, h: animH}

    animIdx := Mod(Floor(EyeCareAnimTick / 210) + EyeCareAnimModeOffset, 3)
    if (animIdx = 0)
        DrawEyeCareAnimBlink(pGraphics, animCx, animCy, scale, accentRgb, EyeCareAnimTick)
    else if (animIdx = 1)
        DrawEyeCareAnimInfinity(pGraphics, animCx, animCy, scale, accentRgb, EyeCareAnimTick)
    else
        DrawEyeCareAnimHorizontal(pGraphics, animCx, animCy, scale, accentRgb, EyeCareAnimTick)

    ; 3 chấm nhỏ chỉ báo chế độ hình động
    dotSize := 4.0 * scale
    dotGap := 6.0 * scale
    dotsTotalW := dotSize * 3.0 + dotGap * 2.0
    dotStartX := animCx - dotsTotalW / 2.0
    dotY := animY + animH - dotSize - 1.0 * scale
    Loop 3 {
        idx := A_Index - 1
        dColor := (idx = animIdx) ? ((0xD0 << 24) | accentRgb) : 0x38FFFFFF
        EyeCareFillEllipse(pGraphics, dotStartX + idx * (dotSize + dotGap), dotY, dotSize, dotSize, dColor)
    }

    ; Nhãn đếm ngược đơn giản ("Nghỉ mắt · 20s")
    labelY := 98.0 * scale
    labelH := 24.0 * scale
    DrawEyeCareText(pGraphics, labelTxt, 16.0 * scale, labelY, osdW - 32.0 * scale, labelH, 13.5 * scale, true, 0xFFF1F5F9, 1)

    ; Nút "Hoãn 5 phút" / "Snooze 5 min" căn giữa bên dưới
    btnX := (osdW - snoozeBtnW) / 2.0
    btnY := osdH - 16.0 * scale - btnH
    snoozeHover := (EyeCareOsdHover = "snooze")
    snoozeBg := snoozeHover ? 0x2EFFFFFF : 0x18FFFFFF
    snoozeBorder := snoozeHover ? 0x45FFFFFF : 0x22FFFFFF
    DrawEyeCarePillButton(pGraphics, btnX, btnY, snoozeBtnW, btnH, snoozeTxt, 11.0 * scale, false, snoozeBg, snoozeBorder, 0xFFE2E8F0, scale)
    EyeCareOsdBtnRects["snooze"] := {x: btnX, y: btnY, w: snoozeBtnW, h: btnH}

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    EyeCareOsdBitmap := hBitmap

    PresentEyeCareOsdBitmap(255)
    if (isFirstShow) {
        DllCall("ShowWindow", "Ptr", EyeCareBannerHwnd, "Int", 8) ; SW_SHOWNA
        DllCall("SetWindowPos", "Ptr", EyeCareBannerHwnd, "Ptr", -1, "Int", osdX, "Int", osdY, "Int", osdW, "Int", osdH, "UInt", 0x0053)
    } else if (prevW != osdW || prevH != osdH) {
        DllCall("SetWindowPos", "Ptr", EyeCareBannerHwnd, "Ptr", -1, "Int", osdX, "Int", osdY, "Int", osdW, "Int", osdH, "UInt", 0x0053)
    }
}

PresentEyeCareOsdBitmap(alpha) {
    global EyeCareBannerHwnd, EyeCareOsdBitmap, EyeCareOsdW, EyeCareOsdH, EyeCareOsdX, EyeCareOsdY
    if (!EyeCareBannerHwnd || !EyeCareOsdBitmap)
        return

    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", EyeCareOsdBitmap, "Ptr")

    ptDst := Buffer(8, 0), NumPut("Int", EyeCareOsdX, ptDst, 0), NumPut("Int", EyeCareOsdY, ptDst, 4)
    sz := Buffer(8, 0), NumPut("Int", EyeCareOsdW, sz, 0), NumPut("Int", EyeCareOsdH, sz, 4)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0)
    NumPut("UChar", 0, blend, 0)
    NumPut("UChar", 0, blend, 1)
    NumPut("UChar", alpha, blend, 2)
    NumPut("UChar", 1, blend, 3)

    DllCall("UpdateLayeredWindow", "Ptr", EyeCareBannerHwnd, "Ptr", hdcScreen, "Ptr", ptDst, "Ptr", sz, "Ptr", hdcMem, "Ptr", ptSrc, "UInt", 0, "Ptr", blend, "UInt", 2)

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
}

HitTestEyeCareOsd(x, y) {
    global EyeCareOsdBtnRects
    for key, r in EyeCareOsdBtnRects {
        if (x >= r.x && x <= r.x + r.w && y >= r.y && y <= r.y + r.h)
            return key
    }
    return ""
}

OnEyeCareOsdMouseMove(wParam, lParam, msg, hWnd) {
    global EyeCareBannerHwnd, EyeCareOsdHover
    if (!EyeCareBannerHwnd || hWnd != EyeCareBannerHwnd)
        return

    tme := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
    NumPut("UInt", tme.Size, tme, 0)
    NumPut("UInt", 0x02, tme, 4) ; TME_LEAVE
    NumPut("Ptr", EyeCareBannerHwnd, tme, 8)
    DllCall("TrackMouseEvent", "Ptr", tme)

    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    if (x > 32767)
        x -= 65536
    if (y > 32767)
        y -= 65536

    hit := HitTestEyeCareOsd(x, y)
    if (hit != EyeCareOsdHover) {
        EyeCareOsdHover := hit
        RenderAndShowEyeCareOsd()
    }
}

OnEyeCareOsdMouseLeave(wParam, lParam, msg, hWnd) {
    global EyeCareBannerHwnd, EyeCareOsdHover
    if (!EyeCareBannerHwnd || hWnd != EyeCareBannerHwnd)
        return
    if (EyeCareOsdHover != "") {
        EyeCareOsdHover := ""
        RenderAndShowEyeCareOsd()
    }
}

OnEyeCareOsdLButtonDown(wParam, lParam, msg, hWnd) {
    global EyeCareBannerHwnd, EyeCareAnimModeOffset
    if (!EyeCareBannerHwnd || hWnd != EyeCareBannerHwnd)
        return

    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    if (x > 32767)
        x -= 65536
    if (y > 32767)
        y -= 65536

    hit := HitTestEyeCareOsd(x, y)
    if (hit = "snooze") {
        SnoozeEyeCareBreak()
        return 0
    } else if (hit = "close") {
        CloseEyeCareBreakUI()
        return 0
    } else if (hit = "anim") {
        EyeCareAnimModeOffset := Mod(EyeCareAnimModeOffset + 1, 3)
        RenderAndShowEyeCareOsd(false)
        return 0
    }
    return 0
}

EyeCareCreateRoundedRectPath(x, y, w, h, r) {
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    if (!pPath)
        return 0
    d := r * 2.0
    if (d > w)
        d := w
    if (d > h)
        d := h
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x, "Float", y, "Float", d, "Float", d, "Float", 180.0, "Float", 90.0)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x + w - d, "Float", y, "Float", d, "Float", d, "Float", 270.0, "Float", 90.0)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x + w - d, "Float", y + h - d, "Float", d, "Float", d, "Float", 0.0, "Float", 90.0)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x, "Float", y + h - d, "Float", d, "Float", d, "Float", 90.0, "Float", 90.0)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)
    return pPath
}

EyeCareFillPath(pGraphics, pPath, color) {
    pBrush := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &pBrush)
    if (pBrush) {
        DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBrush, "Ptr", pPath)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
    }
}

EyeCareStrokePath(pGraphics, pPath, color, width) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", width, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pPen, "Ptr", pPath)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

EyeCareFillEllipse(pGraphics, x, y, w, h, color) {
    pBrush := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &pBrush)
    if (pBrush) {
        DllCall("gdiplus\GdipFillEllipse", "Ptr", pGraphics, "Ptr", pBrush, "Float", x, "Float", y, "Float", w, "Float", h)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
    }
}

DrawEyeCarePillButton(pGraphics, x, y, w, h, text, fontSize, isBold, bgColor, borderColor, textColor, scale) {
    pPath := EyeCareCreateRoundedRectPath(x, y, w, h, h / 2.0)
    if (pPath) {
        EyeCareFillPath(pGraphics, pPath, bgColor)
        EyeCareStrokePath(pGraphics, pPath, borderColor, 1.0 * scale)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }
    DrawEyeCareText(pGraphics, text, x, y, w, h, fontSize, isBold, textColor, 1)
}

DrawEyeCareIcon(pGraphics, cx, cy, r, color, scale) {
    ; Vẽ viền mắt hình thoi cong + tròng mắt ở giữa
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    if (pPath) {
        rx := r * 1.15
        ry := r * 0.72
        DllCall("gdiplus\GdipAddPathBezier", "Ptr", pPath
            , "Float", cx - rx, "Float", cy
            , "Float", cx - rx * 0.45, "Float", cy - ry
            , "Float", cx + rx * 0.45, "Float", cy - ry
            , "Float", cx + rx, "Float", cy)
        DllCall("gdiplus\GdipAddPathBezier", "Ptr", pPath
            , "Float", cx + rx, "Float", cy
            , "Float", cx + rx * 0.45, "Float", cy + ry
            , "Float", cx - rx * 0.45, "Float", cy + ry
            , "Float", cx - rx, "Float", cy)
        DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)
        EyeCareStrokePath(pGraphics, pPath, color, 1.5 * scale)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }
    irisR := r * 0.36
    EyeCareFillEllipse(pGraphics, cx - irisR, cy - irisR, irisR * 2.0, irisR * 2.0, color)
}

DrawEyeCareCloseX(pGraphics, cx, cy, half, color, scale) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.5 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - half, "Float", cy - half, "Float", cx + half, "Float", cy + half)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx + half, "Float", cy - half, "Float", cx - half, "Float", cy + half)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

MeasureEyeCareTextWidth(text, fontSize, isBold) {
    pBmp := 0, pG := 0, pFamily := 0, pFont := 0, pFormat := 0
    width := StrLen(text) * fontSize * 0.6
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 1, "Int", 1, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBmp)
    if (!pBmp)
        return width
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBmp, "Ptr*", &pG)
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFamily)
    if (pG && pFamily) {
        DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", isBold ? 1 : 0, "Int", 3, "Ptr*", &pFont)
        DllCall("gdiplus\GdipCreateStringFormat", "Int", 0x1000, "UShort", 0, "Ptr*", &pFormat)
        if (pFont && pFormat) {
            layout := Buffer(16, 0)
            NumPut("Float", 2000.0, layout, 8), NumPut("Float", 200.0, layout, 12)
            bbox := Buffer(16, 0)
            DllCall("gdiplus\GdipMeasureString", "Ptr", pG, "WStr", text, "Int", -1, "Ptr", pFont, "Ptr", layout, "Ptr", pFormat, "Ptr", bbox, "Int*", 0, "Int*", 0)
            w := NumGet(bbox, 8, "Float")
            if (w > 0)
                width := w
        }
        if (pFormat)
            DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFormat)
        if (pFont)
            DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    }
    if (pFamily)
        DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFamily)
    if (pG)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pG)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
    return Ceil(width)
}

DrawEyeCareText(pGraphics, text, x, y, w, h, fontSize, isBold, color, align := 0) {
    pFamily := 0, pFont := 0, pFormat := 0, pBrush := 0
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFamily)
    if (!pFamily)
        return
    DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", isBold ? 1 : 0, "Int", 3, "Ptr*", &pFont)
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0x1000, "UShort", 0, "Ptr*", &pFormat)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &pBrush)

    if (pFont && pFormat && pBrush) {
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFormat, "Int", align)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFormat, "Int", 1)
        rectF := Buffer(16, 0)
        NumPut("Float", x, rectF, 0), NumPut("Float", y, rectF, 4)
        NumPut("Float", w, rectF, 8), NumPut("Float", h, rectF, 12)
        DllCall("gdiplus\GdipDrawString", "Ptr", pGraphics, "WStr", text, "Int", -1, "Ptr", pFont, "Ptr", rectF, "Ptr", pFormat, "Ptr", pBrush)
    }

    if (pBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
    if (pFormat)
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFormat)
    if (pFont)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFamily)
}

EyeCareStrokeEllipse(pGraphics, x, y, w, h, color, width) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", width, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipDrawEllipse", "Ptr", pGraphics, "Ptr", pPen, "Float", x, "Float", y, "Float", w, "Float", h)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

; Hình động 1: Chớp mắt dịu nhẹ + vòng thở thư giãn
DrawEyeCareAnimBlink(pGraphics, cx, cy, scale, accentRgb, tick) {
    breath := (Sin(tick * 0.055) + 1.0) * 0.5 ; 0..1
    outerR := (22.0 + breath * 8.0) * scale
    innerR := (15.0 + breath * 4.5) * scale

    outerAlpha := Round(36 - breath * 18)
    EyeCareStrokeEllipse(pGraphics, cx - outerR, cy - outerR, outerR * 2.0, outerR * 2.0, (outerAlpha << 24) | accentRgb, 1.4 * scale)
    EyeCareFillEllipse(pGraphics, cx - innerR, cy - innerR, innerR * 2.0, innerR * 2.0, (0x16 << 24) | accentRgb)

    ; Nhịp chớp mắt tự nhiên mỗi ~3.3 giây
    cycle := Mod(tick, 100)
    openness := 1.0
    if (cycle >= 84) {
        blinkPhase := (cycle - 84) / 16.0 ; 0..1
        openness := 1.0 - 0.88 * Sin(blinkPhase * 3.14159265)
    }

    rx := 15.0 * scale
    ry := 9.5 * scale * openness
    eyeColor := (0xF0 << 24) | accentRgb

    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    if (pPath) {
        DllCall("gdiplus\GdipAddPathBezier", "Ptr", pPath
            , "Float", cx - rx, "Float", cy
            , "Float", cx - rx * 0.45, "Float", cy - ry
            , "Float", cx + rx * 0.45, "Float", cy - ry
            , "Float", cx + rx, "Float", cy)
        DllCall("gdiplus\GdipAddPathBezier", "Ptr", pPath
            , "Float", cx + rx, "Float", cy
            , "Float", cx + rx * 0.45, "Float", cy + ry
            , "Float", cx - rx * 0.45, "Float", cy + ry
            , "Float", cx - rx, "Float", cy)
        DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)
        EyeCareStrokePath(pGraphics, pPath, eyeColor, 1.8 * scale)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }

    if (openness > 0.22) {
        irisRx := 4.8 * scale
        irisRy := 4.8 * scale * openness
        EyeCareFillEllipse(pGraphics, cx - irisRx, cy - irisRy, irisRx * 2.0, irisRy * 2.0, eyeColor)
    }
}

; Hình động 2: Nhìn theo điểm sáng chuyển động hình số 8 (∞)
DrawEyeCareAnimInfinity(pGraphics, cx, cy, scale, accentRgb, tick) {
    rx := 46.0 * scale
    ry := 20.0 * scale

    ; Vẽ đường dẫn ∞ mờ dịu
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    if (pPath) {
        steps := 48
        prevX := cx, prevY := cy
        Loop steps + 1 {
            ang := ((A_Index - 1) / steps) * 6.2831853
            px := cx + rx * Sin(ang)
            py := cy + ry * Sin(ang) * Cos(ang)
            if (A_Index > 1)
                DllCall("gdiplus\GdipAddPathLine", "Ptr", pPath, "Float", prevX, "Float", prevY, "Float", px, "Float", py)
            prevX := px, prevY := py
        }
        EyeCareStrokePath(pGraphics, pPath, 0x24FFFFFF, 1.6 * scale)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }

    ; Đuôi sáng mờ + hạt sáng chính lướt theo hình ∞
    theta := tick * 0.055
    Loop 3 {
        lag := (3 - A_Index) * 0.22
        t := theta - lag
        ox := cx + rx * Sin(t)
        oy := cy + ry * Sin(t) * Cos(t)
        if (A_Index = 3) {
            glowR := 10.5 * scale
            orbR := 5.2 * scale
            EyeCareFillEllipse(pGraphics, ox - glowR, oy - glowR, glowR * 2.0, glowR * 2.0, (0x28 << 24) | accentRgb)
            EyeCareFillEllipse(pGraphics, ox - orbR, oy - orbR, orbR * 2.0, orbR * 2.0, (0xFF << 24) | accentRgb)
        } else {
            trailR := (2.6 + A_Index * 0.9) * scale
            trailAlpha := (A_Index = 1) ? 0x26 : 0x55
            EyeCareFillEllipse(pGraphics, ox - trailR, oy - trailR, trailR * 2.0, trailR * 2.0, (trailAlpha << 24) | accentRgb)
        }
    }
}

; Hình động 3: Đảo mắt êm ái trái ↔ phải theo điểm sáng
DrawEyeCareAnimHorizontal(pGraphics, cx, cy, scale, accentRgb, tick) {
    halfW := 52.0 * scale

    ; Thanh dẫn ngang mờ dịu + 2 điểm mốc ở hai đầu
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0x26FFFFFF, "Float", 1.8 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - halfW, "Float", cy, "Float", cx + halfW, "Float", cy)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
    endR := 2.6 * scale
    EyeCareFillEllipse(pGraphics, cx - halfW - endR, cy - endR, endR * 2.0, endR * 2.0, 0x38FFFFFF)
    EyeCareFillEllipse(pGraphics, cx + halfW - endR, cy - endR, endR * 2.0, endR * 2.0, 0x38FFFFFF)

    ; Hạt sáng lướt qua lại nhịp nhàng
    theta := tick * 0.055
    Loop 3 {
        lag := (3 - A_Index) * 0.18
        pos := -Cos(theta - lag)
        ox := cx + halfW * pos
        if (A_Index = 3) {
            glowR := 11.0 * scale
            orbR := 5.5 * scale
            EyeCareFillEllipse(pGraphics, ox - glowR, cy - glowR, glowR * 2.0, glowR * 2.0, (0x2A << 24) | accentRgb)
            EyeCareFillEllipse(pGraphics, ox - orbR, cy - orbR, orbR * 2.0, orbR * 2.0, (0xFF << 24) | accentRgb)
        } else {
            trailR := (2.6 + A_Index * 0.9) * scale
            trailAlpha := (A_Index = 1) ? 0x24 : 0x50
            EyeCareFillEllipse(pGraphics, ox - trailR, cy - trailR, trailR * 2.0, trailR * 2.0, (trailAlpha << 24) | accentRgb)
        }
    }
}

StartEyeCareBreakNow(*) {
    global EyeCareDimScreen, EyeCareBreakSeconds, EyeCareBreakRemaining, EyeCarePhase
    global EyeCareBannerGui, EyeCareBannerHwnd, EyeCareDimGui, EyeCareDimTxt

    EyeCarePhase := "break"
    EyeCareBreakRemaining := EyeCareBreakSeconds

    if (!EyeCareDimScreen) {
        RenderAndShowEyeCareOsd(false)
        SetTimer(EyeCareOsdAnimTick, 33)
        return
    }

    SetTimer(EyeCareOsdAnimTick, 0)
    if (IsObject(EyeCareBannerGui)) {
        try EyeCareBannerGui.Destroy()
        EyeCareBannerGui := ""
        EyeCareBannerHwnd := 0
    }

    if (IsObject(EyeCareDimGui))
        return

    MonitorGet(, &mL, &mT, &mR, &mB)
    mw := mR - mL
    mh := mB - mT

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
    g.BackColor := "0F172A"
    g.MarginX := 24
    g.MarginY := 20

    cx := mw // 2
    cy := mh // 2
    g.SetFont("s18 Bold c38BDF8", "Segoe UI")
    g.AddText("x" . (cx - 220) . " y" . (cy - 55) . " w440 Center", "👁 " . L("Eye_BannerTitle"))
    g.SetFont("s13 cF8FAFC", "Segoe UI")
    EyeCareDimTxt := g.AddText("x" . (cx - 220) . " y" . (cy - 15) . " w440 Center", Format(L("Eye_BannerSub"), EyeCareBreakRemaining))
    g.SetFont("s10", "Segoe UI")
    btnSkip := g.AddButton("x" . (cx - 65) . " y" . (cy + 30) . " w130 h32", L("Eye_SkipBtn"))
    btnSkip.OnEvent("Click", (*) => CloseEyeCareBreakUI())

    g.Show("x" . mL . " y" . mT . " w" . mw . " h" . mh . " NoActivate")
    try WinSetTransparent(195, "ahk_id " . g.Hwnd)
    EyeCareDimGui := g
}

SnoozeEyeCareBreak(*) {
    global EyeCareWorkMinutes, EyeCareWorkElapsedSec, EyeCareIsPreview
    wasPreview := EyeCareIsPreview
    CloseEyeCareBreakUI()
    if (!wasPreview)
        EyeCareWorkElapsedSec := Max(0, (EyeCareWorkMinutes * 60) - 300)
}

EyeCareBreakCountdownTick() {
    global EyeCareBreakRemaining, EyeCarePhase, EyeCareBannerHwnd, EyeCareDimTxt
    EyeCareBreakRemaining -= 1
    if (EyeCareBreakRemaining <= 0) {
        if (EyeCarePhase = "pre") {
            StartEyeCareBreakNow()
            return
        }
        CloseEyeCareBreakUI()
        return
    }
    if (EyeCareBannerHwnd)
        RenderAndShowEyeCareOsd()
    if (IsObject(EyeCareDimTxt))
        try EyeCareDimTxt.Text := Format(L("Eye_BannerSub"), EyeCareBreakRemaining)
}

CloseEyeCareBreakUI(*) {
    global EyeCareBannerGui, EyeCareBannerHwnd, EyeCareOsdBitmap, EyeCareOsdHover, EyeCareOsdBtnRects
    global EyeCareDimGui, EyeCareDimTxt, EyeCarePhase, EyeCareIsPreview, EyeCareAnimTick, EyeCareAnimModeOffset
    SetTimer(EyeCareBreakCountdownTick, 0)
    SetTimer(EyeCareOsdAnimTick, 0)
    EyeCarePhase := ""
    EyeCareIsPreview := false
    EyeCareAnimTick := 0
    EyeCareAnimModeOffset := 0
    if (IsObject(EyeCareBannerGui)) {
        try EyeCareBannerGui.Destroy()
        EyeCareBannerGui := ""
    }
    EyeCareBannerHwnd := 0
    EyeCareOsdHover := ""
    EyeCareOsdBtnRects := Map()
    if (EyeCareOsdBitmap) {
        DllCall("DeleteObject", "Ptr", EyeCareOsdBitmap)
        EyeCareOsdBitmap := 0
    }
    if (IsObject(EyeCareDimGui)) {
        try EyeCareDimGui.Destroy()
        EyeCareDimGui := ""
    }
    EyeCareDimTxt := ""
}

CleanupEyeCare(*) {
    global EyeCareGdipToken
    SetTimer(CheckEyeCareWorkTick, 0)
    CloseEyeCareBreakUI()
    if (EyeCareGdipToken) {
        try DllCall("gdiplus\GdiplusShutdown", "Ptr", EyeCareGdipToken)
        EyeCareGdipToken := 0
    }
}
