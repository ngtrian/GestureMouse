; EyeCare.ahk - Nhắc nghỉ mắt thông minh theo quy tắc 20-20-20 (AutoHotkey v2)
#Requires AutoHotkey v2.0

global EyeCareEnabled := 0
global EyeCareWorkMinutes := 20
global EyeCareBreakSeconds := 20
global EyeCareDimScreen := 0

global EyeCareWorkElapsedSec := 0
global EyeCareBreakRemaining := 0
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
    global EyeCareBreakSeconds, EyeCareBreakRemaining
    global EyeCareBannerGui, EyeCareBannerHwnd, EyeCareOsdHover, EyeCareOsdMsgHooked
    global EyeCareOsdW, EyeCareOsdH, EyeCareOsdX, EyeCareOsdY

    CloseEyeCareBreakUI()
    if (!EnsureEyeCareGdip())
        return

    EyeCareBreakRemaining := EyeCareBreakSeconds
    EyeCareOsdHover := ""

    if (!EyeCareOsdMsgHooked) {
        OnMessage(0x0200, OnEyeCareOsdMouseMove)
        OnMessage(0x0201, OnEyeCareOsdLButtonDown)
        OnMessage(0x02A3, OnEyeCareOsdMouseLeave)
        EyeCareOsdMsgHooked := true
    }

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x08000000 -DPIScale")
    EyeCareBannerGui := g
    EyeCareBannerHwnd := g.Hwnd

    RenderAndShowEyeCareOsd()
    SetTimer(EyeCareBreakCountdownTick, 1000)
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

RenderAndShowEyeCareOsd() {
    global EyeCareBannerGui, EyeCareBannerHwnd, EyeCareOsdBitmap
    global EyeCareOsdW, EyeCareOsdH, EyeCareOsdX, EyeCareOsdY
    global EyeCareBreakRemaining, EyeCareOsdHover, EyeCareOsdBtnRects

    if (!EyeCareBannerHwnd)
        return

    scale := A_ScreenDPI / 96.0
    labelTxt := Format(L("Eye_OsdLabel"), EyeCareBreakRemaining)
    nowTxt := L("Eye_BreakNowBtn")
    snoozeTxt := L("Eye_SnoozeBtn")

    ; Đo bề rộng text để kích thước Pill tự co giãn theo ngôn ngữ và DPI
    labelW := MeasureEyeCareTextWidth(labelTxt, 12.5 * scale, true)
    nowTextW := MeasureEyeCareTextWidth(nowTxt, 11.0 * scale, true)
    snoozeTextW := MeasureEyeCareTextWidth(snoozeTxt, 11.0 * scale, false)

    padX := 10.0 * scale
    gap := 8.0 * scale
    badgeSize := 26.0 * scale
    btnH := 26.0 * scale
    btnPadX := 12.0 * scale
    nowBtnW := Max(64.0 * scale, nowTextW + btnPadX * 2)
    snoozeBtnW := Max(72.0 * scale, snoozeTextW + btnPadX * 2)
    closeBtnSize := 24.0 * scale

    osdH := Round(44 * scale)
    osdW := Round(padX + badgeSize + gap + labelW + 12.0 * scale + nowBtnW + 6.0 * scale + snoozeBtnW + 8.0 * scale + closeBtnSize + padX)

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    maxW := Round((waR - waL) * 0.92)
    if (osdW > maxW)
        osdW := maxW
    osdX := Round(waL + (waR - waL - osdW) / 2)
    osdY := Round(waB - osdH - 28 * scale)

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

    ; Nền Pill tối + viền tinh tế đồng bộ Brightness/Volume OSD
    radius := osdH / 2.0
    pPath := EyeCareCreateRoundedRectPath(1.0, 1.0, osdW - 2.0, osdH - 2.0, radius - 1.0)
    if (pPath) {
        EyeCareFillPath(pGraphics, pPath, 0xEB1F2124)
        EyeCareStrokePath(pGraphics, pPath, 0x28FFFFFF, 1.2 * scale)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }

    ; Huy hiệu tròn + icon con mắt bên trái
    curX := padX
    badgeY := (osdH - badgeSize) / 2.0
    EyeCareFillEllipse(pGraphics, curX, badgeY, badgeSize, badgeSize, 0x14FFFFFF)
    DrawEyeCareIcon(pGraphics, curX + badgeSize / 2.0, osdH / 2.0, badgeSize * 0.34, accentColor, scale)
    curX += badgeSize + gap

    ; Nhãn đếm ngược ("Nghỉ mắt · 20s")
    DrawEyeCareText(pGraphics, labelTxt, curX, 0.0, labelW + 4.0 * scale, osdH, 12.5 * scale, true, 0xFFF1F5F9, 0)
    curX += labelW + 12.0 * scale

    ; Nút "Nghỉ ngay" / "Break Now"
    btnY := (osdH - btnH) / 2.0
    nowHover := (EyeCareOsdHover = "now")
    nowBg := (nowHover ? 0x58000000 : 0x36000000) | accentRgb
    nowBorder := (nowHover ? 0xAA000000 : 0x66000000) | accentRgb
    DrawEyeCarePillButton(pGraphics, curX, btnY, nowBtnW, btnH, nowTxt, 11.0 * scale, true, nowBg, nowBorder, 0xFFF0F9FF, scale)
    EyeCareOsdBtnRects["now"] := {x: curX, y: btnY, w: nowBtnW, h: btnH}
    curX += nowBtnW + 6.0 * scale

    ; Nút "Hoãn 5 phút" / "Snooze 5 min"
    snoozeHover := (EyeCareOsdHover = "snooze")
    snoozeBg := snoozeHover ? 0x2EFFFFFF : 0x18FFFFFF
    snoozeBorder := snoozeHover ? 0x45FFFFFF : 0x22FFFFFF
    DrawEyeCarePillButton(pGraphics, curX, btnY, snoozeBtnW, btnH, snoozeTxt, 11.0 * scale, false, snoozeBg, snoozeBorder, 0xFFE2E8F0, scale)
    EyeCareOsdBtnRects["snooze"] := {x: curX, y: btnY, w: snoozeBtnW, h: btnH}
    curX += snoozeBtnW + 8.0 * scale

    ; Nút đóng tròn ×
    closeY := (osdH - closeBtnSize) / 2.0
    closeHover := (EyeCareOsdHover = "close")
    closeBg := closeHover ? 0x36FFFFFF : 0x14FFFFFF
    EyeCareFillEllipse(pGraphics, curX, closeY, closeBtnSize, closeBtnSize, closeBg)
    DrawEyeCareCloseX(pGraphics, curX + closeBtnSize / 2.0, closeY + closeBtnSize / 2.0, closeBtnSize * 0.22, closeHover ? 0xFFFFFFFF : 0xCCCBD5E1, scale)
    EyeCareOsdBtnRects["close"] := {x: curX, y: closeY, w: closeBtnSize, h: closeBtnSize}

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    EyeCareOsdBitmap := hBitmap

    PresentEyeCareOsdBitmap(255)
    DllCall("ShowWindow", "Ptr", EyeCareBannerHwnd, "Int", 8) ; SW_SHOWNA
    DllCall("SetWindowPos", "Ptr", EyeCareBannerHwnd, "Ptr", -1, "Int", osdX, "Int", osdY, "Int", osdW, "Int", osdH, "UInt", 0x0053)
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
    global EyeCareBannerHwnd
    if (!EyeCareBannerHwnd || hWnd != EyeCareBannerHwnd)
        return

    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    if (x > 32767)
        x -= 65536
    if (y > 32767)
        y -= 65536

    hit := HitTestEyeCareOsd(x, y)
    if (hit = "now") {
        StartEyeCareBreakNow()
        return 0
    } else if (hit = "snooze") {
        SnoozeEyeCareBreak()
        return 0
    } else if (hit = "close") {
        CloseEyeCareBreakUI()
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

StartEyeCareBreakNow(*) {
    global EyeCareDimScreen, EyeCareBreakRemaining, EyeCareBannerGui, EyeCareBannerHwnd
    global EyeCareDimGui, EyeCareDimTxt

    if (!EyeCareDimScreen) {
        CloseEyeCareBreakUI()
        return
    }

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
    global EyeCareWorkMinutes, EyeCareWorkElapsedSec
    CloseEyeCareBreakUI()
    EyeCareWorkElapsedSec := Max(0, (EyeCareWorkMinutes * 60) - 300)
}

EyeCareBreakCountdownTick() {
    global EyeCareBreakRemaining, EyeCareBannerHwnd, EyeCareDimTxt
    EyeCareBreakRemaining -= 1
    if (EyeCareBreakRemaining <= 0) {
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
    global EyeCareDimGui, EyeCareDimTxt
    SetTimer(EyeCareBreakCountdownTick, 0)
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
