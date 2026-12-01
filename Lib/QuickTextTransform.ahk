; QuickTextTransform.ahk - Thanh chữ nhanh (GDI+) & Ghi chú nổi hiện đại (WebView2) (AutoHotkey v2)
#Requires AutoHotkey v2.0

global QuickTextEnabled := 1
global QuickTextHotkey := "^!q"
global StickyNoteHotkey := "^!n"

global QT_BarGui := ""
global QT_BarHwnd := 0
global QT_BarVisible := false
global QT_BarBitmap := 0
global QT_BarX := 0
global QT_BarY := 0
global QT_BarW := 0
global QT_BarH := 0
global QT_BtnRects := []
global QT_HoverIdx := 0
global QT_CapturedText := ""
global QT_SavedClip := ""
global QT_TargetHwnd := 0

global SN_Gui := ""
global SN_Hwnd := 0
global SN_HeaderBgCtrl := ""
global SN_TitleCtrl := ""
global SN_PinBtn := ""
global SN_CopyBtn := ""
global SN_CollapseBtn := ""
global SN_CloseBtn := ""
global SN_BodyHost := ""
global SN_WV := ""
global SN_WebReady := false
global SN_IsVisible := false
global SN_Pinned := false
global SN_Collapsed := false
global SN_LastWidth := 340
global SN_LastExpandedH := 190
global SN_IsDark := false

InitQuickTextTransform() {
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey

    QuickTextEnabled := 1
    QuickTextHotkey := "^!q"
    StickyNoteHotkey := "^!n"

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try {
        vEn := RegRead(regKey, "QuickTextEnabled")
        if (vEn != "")
            QuickTextEnabled := vEn ? 1 : 0
    }
    try {
        vHk := RegRead(regKey, "QuickTextHotkey")
        QuickTextHotkey := vHk
    }
    try {
        vSnHk := RegRead(regKey, "StickyNoteHotkey")
        StickyNoteHotkey := vSnHk
    }

    ApplyQuickTextHotkeys()
    OnExit(CleanupQuickTextTransform)
}

SaveQuickTextSettings() {
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(QuickTextEnabled ? 1 : 0, "REG_DWORD", regKey, "QuickTextEnabled")
    try RegWrite(QuickTextHotkey, "REG_SZ", regKey, "QuickTextHotkey")
    try RegWrite(StickyNoteHotkey, "REG_SZ", regKey, "StickyNoteHotkey")
}

ApplyQuickTextHotkeys() {
    global AllHotkeysEnabled, QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey
    static regQtHk := ""
    static regSnHk := ""

    if (regQtHk != "") {
        try Hotkey(regQtHk, QuickTextHotkeyHandler, "Off")
        regQtHk := ""
    }
    if (regSnHk != "") {
        try Hotkey(regSnHk, StickyNoteHotkeyHandler, "Off")
        regSnHk := ""
    }

    if (AllHotkeysEnabled && QuickTextEnabled) {
        if (QuickTextHotkey != "") {
            try {
                Hotkey(QuickTextHotkey, QuickTextHotkeyHandler, "On")
                regQtHk := QuickTextHotkey
            }
        }
        if (StickyNoteHotkey != "") {
            try {
                Hotkey(StickyNoteHotkey, StickyNoteHotkeyHandler, "On")
                regSnHk := StickyNoteHotkey
            }
        }
    }
}

QuickTextHotkeyHandler(*) {
    global QuickTextHotkey
    Send("{Blind}{vkE8}")
    if (InStr(QuickTextHotkey, "^"))
        KeyWait("Ctrl")
    if (InStr(QuickTextHotkey, "!"))
        KeyWait("Alt")
    if (InStr(QuickTextHotkey, "+"))
        KeyWait("Shift")
    if (InStr(QuickTextHotkey, "#")) {
        KeyWait("LWin")
        KeyWait("RWin")
    }
    keyPart := RegExReplace(QuickTextHotkey, "^[*~$#!^+<>]+", "")
    if (keyPart != "")
        try KeyWait(keyPart)
    Sleep(30)
    TriggerQuickTextTransform()
}

StickyNoteHotkeyHandler(*) {
    Send("{Blind}{vkE8}")
    ToggleStickyNote()
}

TriggerQuickTextTransform() {
    global QuickTextEnabled, QT_CapturedText, QT_SavedClip, QT_TargetHwnd

    if (!QuickTextEnabled)
        return

    QT_TargetHwnd := Integer(WinExist("A"))
    QT_SavedClip := ClipboardAll()
    A_Clipboard := ""
    SendInput("^{vk43}")
    if (!ClipWait(0.5)) {
        A_Clipboard := QT_SavedClip
        QT_SavedClip := ""
        ToolTip(L("QT_NoSelection"))
        SetTimer(() => ToolTip(), -1200)
        return
    }
    txt := A_Clipboard
    A_Clipboard := QT_SavedClip
    if (txt = "") {
        QT_SavedClip := ""
        ToolTip(L("QT_NoSelection"))
        SetTimer(() => ToolTip(), -1200)
        return
    }
    QT_CapturedText := txt
    ShowQuickTextBar()
}

; ========================================================
; THANH ICON NỔI GDI+ (COMPACT FLOATING ACTION BAR)
; ========================================================
ShowQuickTextBar() {
    global QT_BarGui, QT_BarHwnd, QT_BarVisible
    global QT_BarX, QT_BarY, QT_BarW, QT_BarH, QT_BtnRects, QT_HoverIdx

    CloseQuickTextBar()
    if (IsSet(EnsureMicGdip) && !EnsureMicGdip())
        return

    scale := A_ScreenDPI / 96.0
    padX := Round(7 * scale)
    padY := Round(6 * scale)
    gap := Round(5 * scale)
    btnH := Round(38 * scale)

    items := [
        { key: "1", label: "AA",  w: Round(38 * scale), accent: false, isNote: false, tip: L("QT_TipUpper") },
        { key: "2", label: "aa",  w: Round(38 * scale), accent: false, isNote: false, tip: L("QT_TipLower") },
        { key: "3", label: "Aa",  w: Round(38 * scale), accent: false, isNote: false, tip: L("QT_TipTitle") },
        { key: "4", label: "A.",  w: Round(38 * scale), accent: false, isNote: false, tip: L("QT_TipSentence") },
        { key: "5", label: "Â→A", w: Round(46 * scale), accent: false, isNote: false, tip: L("QT_TipNoAccent") },
        { key: "6", label: "",    w: Round(40 * scale), accent: true,  isNote: true,  tip: L("QT_TipNote") }
    ]

    QT_BtnRects := []
    curX := padX
    for idx, it in items {
        QT_BtnRects.Push({ idx: idx, x: curX, y: padY, w: it.w, h: btnH, key: it.key, label: it.label, accent: it.accent, isNote: it.isNote, tip: it.tip })
        curX += it.w + gap
    }
    barW := curX - gap + padX
    barH := btnH + padY * 2

    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt.Ptr)
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    px := Min(Max(mx - (barW // 2), waL + 8), waR - barW - 8)
    py := my - barH - Round(30 * scale)
    if (py < waT + 8)
        py := Min(my + Round(24 * scale), waB - barH - 8)

    QT_BarX := px
    QT_BarY := py
    QT_BarW := barW
    QT_BarH := barH
    QT_HoverIdx := 0

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000", "QuickTextBar")
    g.OnEvent("Escape", (*) => CloseQuickTextBar())
    QT_BarGui := g
    QT_BarHwnd := g.Hwnd

    if (!RenderQuickTextBarBitmap(scale))
        return
    PresentQuickTextBarBitmap()
    DllCall("ShowWindow", "Ptr", QT_BarHwnd, "Int", 5)
    DllCall("SetWindowPos", "Ptr", QT_BarHwnd, "Ptr", -1, "Int", px, "Int", py, "Int", barW, "Int", barH, "UInt", 0x0043)
    WinActivate("ahk_id " . QT_BarHwnd)
    QT_BarVisible := true

    SetQuickTextBarHotkeys(true)
    OnMessage(0x0006, OnQTBarActivate)
    OnMessage(0x0200, OnQTBarMouseMove)
    OnMessage(0x0201, OnQTBarLButtonDown)
    OnMessage(0x02A3, OnQTBarMouseLeave)
}

RenderQuickTextBarBitmap(scale) {
    global QT_BarBitmap, QT_BarW, QT_BarH, QT_BtnRects, QT_HoverIdx

    if (QT_BarBitmap) {
        DllCall("DeleteObject", "Ptr", QT_BarBitmap)
        QT_BarBitmap := 0
    }

    w := QT_BarW, h := QT_BarH
    pBitmap := 0, pGraphics := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBitmap)
    if (!pBitmap)
        return false
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics)
    if (!pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return false
    }

    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", pGraphics, "Int", 2)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", 0x00000000)

    barPath := CreateMicRoundedRectPath(1.0, 1.0, w - 2.0, h - 2.0, 12.0 * scale)
    if (barPath) {
        pBgBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xEC1C1E22, "Ptr*", &pBgBrush)
        if (pBgBrush) {
            DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBgBrush, "Ptr", barPath)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
        }
        pBorderPen := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", 0x55FFFFFF, "Float", 1.1 * scale, "Int", 2, "Ptr*", &pBorderPen)
        if (pBorderPen) {
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pBorderPen, "Ptr", barPath)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pBorderPen)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", barPath)
    }

    for _, b in QT_BtnRects {
        isHover := (b.idx = QT_HoverIdx)
        btnFill := b.accent
            ? (isHover ? 0x6638BDF8 : 0x3838BDF8)
            : (isHover ? 0x44FFFFFF : 0x1EFFFFFF)
        btnBorder := b.accent ? 0x7738BDF8 : (isHover ? 0x55FFFFFF : 0x22FFFFFF)
        numCol := b.accent ? 0xFFBAE6FD : 0xFFE2E8F0
        lblCol := b.accent ? 0xFF7DD3FC : 0xFFF8FAFC

        bPath := CreateMicRoundedRectPath(b.x, b.y, b.w, b.h, 8.0 * scale)
        if (bPath) {
            pBBrush := 0
            DllCall("gdiplus\GdipCreateSolidFill", "UInt", btnFill, "Ptr*", &pBBrush)
            if (pBBrush) {
                DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBBrush, "Ptr", bPath)
                DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBBrush)
            }
            pBPen := 0
            DllCall("gdiplus\GdipCreatePen1", "UInt", btnBorder, "Float", 1.0 * scale, "Int", 2, "Ptr*", &pBPen)
            if (pBPen) {
                DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pBPen, "Ptr", bPath)
                DllCall("gdiplus\GdipDeletePen", "Ptr", pBPen)
            }
            DllCall("gdiplus\GdipDeletePath", "Ptr", bPath)
        }

        if (b.isNote) {
            DrawQTNotePlusVectorIcon(pGraphics, b.x + (b.w - 4.0 * scale) / 2.0, b.y + (b.h + 4.0 * scale) / 2.0, scale, lblCol)
        } else {
            DrawQTCenteredText(pGraphics, b.label, b.x, b.y + 5.0 * scale, b.w - 4.0 * scale, b.h - 6.0 * scale, 10.8 * scale, 1, lblCol)
        }
        DrawQTCenteredText(pGraphics, b.key, b.x + b.w - 13.0 * scale, b.y + 1.0 * scale, 12.0 * scale, 12.0 * scale, 7.6 * scale, 1, numCol)
    }

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    if (!hBitmap)
        return false
    QT_BarBitmap := hBitmap
    return true
}

DrawQTNotePlusVectorIcon(pGraphics, cx, cy, scale, color) {
    ; Khung trang ghi chú bo góc + dấu cộng ở góc phải dưới
    w := 12.0 * scale
    h := 14.0 * scale
    x := cx - w / 2.0
    y := cy - h / 2.0
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.5 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        pDoc := CreateMicRoundedRectPath(x, y, w, h, 2.2 * scale)
        if (pDoc) {
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pPen, "Ptr", pDoc)
            DllCall("gdiplus\GdipDeletePath", "Ptr", pDoc)
        }
        ; 2 dòng kẻ ngang trong ghi chú
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", x + 3.0 * scale, "Float", y + 4.5 * scale, "Float", x + w - 3.0 * scale, "Float", y + 4.5 * scale)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", x + 3.0 * scale, "Float", y + 8.0 * scale, "Float", x + w - 4.5 * scale, "Float", y + 8.0 * scale)
        ; Dấu + nhỏ bên phải dưới
        px := x + w + 2.5 * scale
        py := y + h - 2.0 * scale
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", px - 2.6 * scale, "Float", py, "Float", px + 2.6 * scale, "Float", py)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", px, "Float", py - 2.6 * scale, "Float", px, "Float", py + 2.6 * scale)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

DrawQTCenteredText(pGraphics, text, x, y, w, h, fontSize, isBold, argbColor) {
    pFamily := 0, pFont := 0, pFormat := 0, pBrush := 0
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFamily)
    if (!pFamily)
        return
    DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", isBold ? 1 : 0, "Int", 0, "Ptr*", &pFont)
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "Int", 0, "Ptr*", &pFormat)
    if (pFormat) {
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFormat, "Int", 1)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFormat, "Int", 1)
    }
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", argbColor, "Ptr*", &pBrush)
    if (pFont && pFormat && pBrush) {
        rc := Buffer(16, 0)
        NumPut("Float", x, rc, 0), NumPut("Float", y, rc, 4), NumPut("Float", w, rc, 8), NumPut("Float", h, rc, 12)
        DllCall("gdiplus\GdipDrawString", "Ptr", pGraphics, "WStr", text, "Int", -1, "Ptr", pFont, "Ptr", rc.Ptr, "Ptr", pFormat, "Ptr", pBrush)
    }
    if (pBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
    if (pFormat)
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFormat)
    if (pFont)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFamily)
}

PresentQuickTextBarBitmap() {
    global QT_BarHwnd, QT_BarBitmap, QT_BarX, QT_BarY, QT_BarW, QT_BarH
    if (!QT_BarHwnd || !QT_BarBitmap)
        return
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", QT_BarBitmap, "Ptr")

    ptDst := Buffer(8, 0), NumPut("Int", QT_BarX, "Int", QT_BarY, ptDst)
    sz := Buffer(8, 0), NumPut("Int", QT_BarW, "Int", QT_BarH, sz)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0)
    NumPut("UChar", 0, "UChar", 0, "UChar", 255, "UChar", 1, blend)

    DllCall("UpdateLayeredWindow", "Ptr", QT_BarHwnd, "Ptr", hdcScreen, "Ptr", ptDst.Ptr, "Ptr", sz.Ptr, "Ptr", hdcMem, "Ptr", ptSrc.Ptr, "UInt", 0, "Ptr", blend.Ptr, "UInt", 2)

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
}

HitTestQTBarButton(lx, ly) {
    global QT_BtnRects
    for _, b in QT_BtnRects {
        if (lx >= b.x && lx <= b.x + b.w && ly >= b.y && ly <= b.y + b.h)
            return b.idx
    }
    return 0
}

OnQTBarActivate(wParam, lParam, msg, hwnd) {
    global QT_BarHwnd, QT_BarVisible
    if (QT_BarVisible && hwnd = QT_BarHwnd && (wParam & 0xFFFF) = 0)
        SetTimer(CloseQuickTextBar, -10)
}

OnQTBarMouseMove(wParam, lParam, msg, hwnd) {
    global QT_BarVisible, QT_BarHwnd, QT_HoverIdx, QT_BtnRects
    if (!QT_BarVisible || hwnd != QT_BarHwnd)
        return
    tme := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
    NumPut("UInt", tme.Size, tme, 0)
    NumPut("UInt", 0x00000002, tme, 4) ; TME_LEAVE
    NumPut("Ptr", QT_BarHwnd, tme, 8)
    DllCall("TrackMouseEvent", "Ptr", tme.Ptr)

    lx := lParam & 0xFFFF
    ly := (lParam >> 16) & 0xFFFF
    hit := HitTestQTBarButton(lx, ly)
    if (hit != QT_HoverIdx) {
        QT_HoverIdx := hit
        if (RenderQuickTextBarBitmap(A_ScreenDPI / 96.0))
            PresentQuickTextBarBitmap()
        if (hit > 0 && hit <= QT_BtnRects.Length)
            ToolTip(QT_BtnRects[hit].tip)
        else
            ToolTip()
    }
}

OnQTBarMouseLeave(wParam, lParam, msg, hwnd) {
    global QT_BarVisible, QT_BarHwnd, QT_HoverIdx
    if (!QT_BarVisible || hwnd != QT_BarHwnd)
        return
    if (QT_HoverIdx != 0) {
        QT_HoverIdx := 0
        if (RenderQuickTextBarBitmap(A_ScreenDPI / 96.0))
            PresentQuickTextBarBitmap()
    }
    ToolTip()
}

OnQTBarLButtonDown(wParam, lParam, msg, hwnd) {
    global QT_BarVisible, QT_BarHwnd
    if (!QT_BarVisible || hwnd != QT_BarHwnd)
        return
    lx := lParam & 0xFFFF
    ly := (lParam >> 16) & 0xFFFF
    hit := HitTestQTBarButton(lx, ly)
    if (hit > 0)
        ExecuteQuickTextAction(hit)
}

SetQuickTextBarHotkeys(enable) {
    static active := false
    if (enable = active)
        return
    HotIf((*) => QT_BarVisible)
    for k in ["1", "2", "3", "4", "5", "6", "Numpad1", "Numpad2", "Numpad3", "Numpad4", "Numpad5", "Numpad6", "Escape"] {
        try Hotkey("*" . k, QTBarKeyHandler, enable ? "On" : "Off")
    }
    HotIf()
    active := enable
}

QTBarKeyHandler(ThisHotkey) {
    k := RegExReplace(ThisHotkey, "^\*?(?:Numpad)?")
    if (k = "Escape") {
        CloseQuickTextBar()
        return
    }
    idx := Integer(k)
    if (idx >= 1 && idx <= 6)
        ExecuteQuickTextAction(idx)
}

CloseQuickTextBar(*) {
    global QT_BarGui, QT_BarHwnd, QT_BarVisible, QT_BarBitmap, QT_HoverIdx
    SetQuickTextBarHotkeys(false)
    OnMessage(0x0006, OnQTBarActivate, 0)
    OnMessage(0x0200, OnQTBarMouseMove, 0)
    OnMessage(0x0201, OnQTBarLButtonDown, 0)
    OnMessage(0x02A3, OnQTBarMouseLeave, 0)
    QT_BarVisible := false
    QT_HoverIdx := 0
    ToolTip()
    if (QT_BarBitmap) {
        DllCall("DeleteObject", "Ptr", QT_BarBitmap)
        QT_BarBitmap := 0
    }
    if (IsObject(QT_BarGui)) {
        try QT_BarGui.Destroy()
        QT_BarGui := ""
    }
    QT_BarHwnd := 0
}

ExecuteQuickTextAction(mode) {
    global QT_CapturedText, QT_SavedClip, QT_TargetHwnd
    txt := QT_CapturedText
    savedClip := QT_SavedClip
    targetHwnd := QT_TargetHwnd

    QT_CapturedText := ""
    QT_SavedClip := ""
    CloseQuickTextBar()

    if (txt = "")
        return

    if (mode = 6) {
        AppendToStickyNote(txt)
        return
    }

    switch mode {
        case 1: out := StrUpper(txt)
        case 2: out := StrLower(txt)
        case 3: out := StrTitle(txt)
        case 4: out := QT_ToSentenceCase(txt)
        case 5: out := QT_RemoveVietnameseDiacritics(txt)
        default: return
    }

    if (targetHwnd && DllCall("IsWindow", "Ptr", targetHwnd)) {
        try WinActivate("ahk_id " . targetHwnd)
        Sleep(40)
    }

    A_Clipboard := out
    Sleep(30)
    Send("^v")
    if (savedClip != "")
        SetTimer(() => (A_Clipboard := savedClip), -220)
}

QT_ToSentenceCase(txt) {
    lower := StrLower(txt)
    out := ""
    capNext := true
    Loop Parse, lower {
        ch := A_LoopField
        if (capNext && RegExMatch(ch, "[[:alpha:]]")) {
            out .= StrUpper(ch)
            capNext := false
        } else {
            out .= ch
            if (ch = "." || ch = "!" || ch = "?" || ch = "`n")
                capNext := true
        }
    }
    return out
}

QT_RemoveVietnameseDiacritics(str) {
    static mapFrom := "àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ"
    static mapTo   := "aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyydAAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD"
    static charMap := ""
    if (!IsObject(charMap)) {
        charMap := Map()
        arrFrom := StrSplit(mapFrom)
        arrTo := StrSplit(mapTo)
        Loop arrFrom.Length
            charMap[arrFrom[A_Index]] := arrTo[A_Index]
    }
    out := ""
    Loop Parse, str {
        ch := A_LoopField
        out .= charMap.Has(ch) ? charMap[ch] : ch
    }
    return out
}

; ========================================================
; OSD THÔNG BÁO ĐÃ THÊM VÀO GHI CHÚ (GDI+ PILL)
; ========================================================
ShowQuickTextOsd(msgText) {
    if (IsSet(ShowToastBanner)) {
        ShowToastBanner(msgText, 1800)
        return
    }
    ToolTip(msgText)
    SetTimer(() => ToolTip(), -1500)
}

; ========================================================
; GHI CHÚ NỔI HIỆN ĐẠI (WEBVIEW2 STICKY NOTE)
; ========================================================
GetStickyNoteFilePath() {
    dir := A_AppData . "\GestureMouse"
    if (!DirExist(dir))
        try DirCreate(dir)
    return dir . "\stickynote.txt"
}

LoadStickyNoteText() {
    fp := GetStickyNoteFilePath()
    if (!FileExist(fp))
        return ""
    try return FileRead(fp, "UTF-8")
    return ""
}

SaveStickyNoteText(txt) {
    fp := GetStickyNoteFilePath()
    try {
        if (FileExist(fp))
            FileDelete(fp)
        FileAppend(txt, fp, "UTF-8")
    }
}

AppendToStickyNote(txt) {
    global SN_IsVisible, SN_WebReady, SN_WV, StickyNoteHotkey
    existing := Trim(LoadStickyNoteText(), " `t`r`n")
    updated := (existing != "") ? (existing . "`r`n──────────`r`n" . txt) : txt
    SaveStickyNoteText(updated)

    if (SN_IsVisible && SN_WebReady && IsObject(SN_WV))
        PushStickyNoteState()

    hkTxt := (StickyNoteHotkey != "" && IsSet(FormatHotkeyText)) ? FormatHotkeyText(StickyNoteHotkey) : StickyNoteHotkey
    ShowQuickTextOsd(Format(L("QT_AddedToNoteTitle"), hkTxt))
}

ToggleStickyNote() {
    global QuickTextEnabled, SN_Gui, SN_IsVisible
    if (!QuickTextEnabled)
        return
    if (SN_IsVisible && IsObject(SN_Gui))
        HideStickyNote()
    else
        ShowStickyNote()
}

ShowStickyNote() {
    global SN_Gui, SN_Hwnd, SN_HeaderBgCtrl, SN_TitleCtrl, SN_PinBtn, SN_CopyBtn, SN_CollapseBtn, SN_CloseBtn
    global SN_BodyHost, SN_WV, SN_WebReady, SN_IsVisible, SN_Pinned, SN_Collapsed, SN_LastWidth, SN_LastExpandedH, SN_IsDark

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    SN_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    if (IsObject(SN_Gui) && SN_Hwnd && DllCall("IsWindow", "Ptr", SN_Hwnd)) {
        if (SN_Collapsed)
            ToggleStickyNoteCollapse()
        UpdateStickyNoteNativeTheme()
        if (IsObject(SN_WV))
            SN_WV.SetVisible(true)
        SN_Gui.Show()
        WinActivate("ahk_id " . SN_Hwnd)
        SN_IsVisible := true
        OnMessage(0x0084, OnSNHitTest)
        OnMessage(0x00A3, OnSNHeaderDblClick)
        if (SN_WebReady)
            PushStickyNoteState()
        SetTimer(CheckStickyNoteFocus, 90)
        return
    }

    SN_WebReady := false
    SN_Collapsed := false
    g := Gui((SN_Pinned ? "+AlwaysOnTop " : "") . "-Caption +Resize +ToolWindow +MinSize260x34", L("SN_Title"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    SN_Gui := g
    SN_Hwnd := g.Hwnd

    hdrColor := isDark ? "252832" : "F1F5F9"
    txtColor := isDark ? "F1F5F9" : "0F172A"
    mutedColor := isDark ? "94A3B8" : "64748B"

    initW := SN_LastWidth
    initH := SN_LastExpandedH
    hdrH := 34

    ; Thanh tiêu đề native AHK -> Kéo thả bằng HTCAPTION (tốc độ gốc Windows, 0ms lag)
    SN_HeaderBgCtrl := g.AddText("x0 y0 w" . initW . " h" . hdrH . " Background" . hdrColor, "")
    g.SetFont("s9.5 w600 c" . txtColor, "Segoe UI")
    SN_TitleCtrl := g.AddText("x12 y8 w110 h18 Left Background" . hdrColor, L("SN_ShortTitle"))

    g.SetFont("s9.5 c" . mutedColor, "Segoe MDL2 Assets")
    SN_PinBtn := g.AddText("x" . (initW - 114) . " y5 w24 h24 Center +0x0200 Background" . hdrColor, Chr(0xE718))
    SN_PinBtn.OnEvent("Click", ToggleStickyNotePin)
    SN_CopyBtn := g.AddText("x" . (initW - 86) . " y5 w24 h24 Center +0x0200 Background" . hdrColor, Chr(0xE8C8))
    SN_CopyBtn.OnEvent("Click", CopyAllStickyNotes)
    SN_CollapseBtn := g.AddText("x" . (initW - 58) . " y5 w24 h24 Center +0x0200 Background" . hdrColor, Chr(0xE70E))
    SN_CollapseBtn.OnEvent("Click", ToggleStickyNoteCollapse)
    SN_CloseBtn := g.AddText("x" . (initW - 30) . " y5 w24 h24 Center +0x0200 Background" . hdrColor, Chr(0xE8BB))
    SN_CloseBtn.OnEvent("Click", (*) => HideStickyNote())

    for btn in [SN_PinBtn, SN_CopyBtn, SN_CollapseBtn, SN_CloseBtn]
        try DllCall("SetWindowRgn", "Ptr", btn.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", 25, "Int", 25, "Int", 7, "Int", 7, "Ptr"), "Int", 1)

    ; Host riêng cho WebView2 ở bên dưới header (y = 34)
    SN_BodyHost := g.AddText("x0 y34 w" . initW . " h" . Max(40, initH - hdrH) . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")

    g.OnEvent("Size", OnStickyNoteSize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    px := waL + ((waR - waL - initW) // 2)
    py := waT + ((waB - waT - initH) // 2)
    g.Show("x" . px . " y" . py . " w" . initW . " h" . initH)

    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    SN_IsVisible := true
    UpdateStickyNotePinVisual()
    OnMessage(0x0084, OnSNHitTest)
    OnMessage(0x00A3, OnSNHeaderDblClick)
    try {
        SN_WV := WebView2Host(SN_BodyHost, "", OnStickyNoteWebReady, bgArgb)
        SN_WV.OnMessage := OnStickyNoteWebMessage
    }
    SetTimer(CheckStickyNoteFocus, 90)
}

OnSNHitTest(wParam, lParam, msg, hwnd) {
    global SN_Hwnd, SN_IsVisible, SN_HeaderBgCtrl, SN_TitleCtrl
    if (!SN_IsVisible || !SN_Hwnd)
        return
    if (hwnd != SN_Hwnd && (!IsObject(SN_HeaderBgCtrl) || hwnd != SN_HeaderBgCtrl.Hwnd) && (!IsObject(SN_TitleCtrl) || hwnd != SN_TitleCtrl.Hwnd))
        return
    sx := (lParam & 0xFFFF) << 16 >> 16
    sy := ((lParam >> 16) & 0xFFFF) << 16 >> 16
    rc := Buffer(16, 0)
    if (!DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr))
        return
    wl := NumGet(rc, 0, "Int"), wt := NumGet(rc, 4, "Int")
    wr := NumGet(rc, 8, "Int"), wb := NumGet(rc, 12, "Int")
    lx := sx - wl, ly := sy - wt
    w := wr - wl, h := wb - wt

    ; Giữ nguyên vùng viền resize 6px
    if (lx < 6 || lx > w - 6 || ly < 6 || ly > h - 6)
        return
    ; Vùng header (trừ 4 nút bên phải) -> HTCAPTION (2) cho move mượt chuẩn Windows
    if (ly <= 34 && lx < w - 118)
        return 2
}

OnSNHeaderDblClick(wParam, lParam, msg, hwnd) {
    global SN_Hwnd, SN_IsVisible
    if (SN_IsVisible && hwnd = SN_Hwnd && wParam = 2) {
        ToggleStickyNoteCollapse()
        return 0
    }
}

UpdateStickyNoteNativeTheme() {
    global SN_Gui, SN_Hwnd, SN_HeaderBgCtrl, SN_TitleCtrl, SN_CopyBtn, SN_CollapseBtn, SN_CloseBtn, SN_BodyHost, SN_IsDark
    if (!IsObject(SN_Gui) || !SN_Hwnd)
        return
    isDark := SN_IsDark
    hdrColor := isDark ? "252832" : "F1F5F9"
    bodyColor := isDark ? "1E2028" : "FFFFFF"
    txtColor := isDark ? "F1F5F9" : "0F172A"
    mutedColor := isDark ? "94A3B8" : "64748B"

    SN_Gui.BackColor := bodyColor
    try SN_HeaderBgCtrl.Opt("Background" . hdrColor)
    try SN_TitleCtrl.Opt("Background" . hdrColor . " c" . txtColor)
    try SN_CopyBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_CollapseBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_CloseBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_BodyHost.Opt("Background" . bodyColor)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)
    UpdateStickyNotePinVisual()
}

UpdateStickyNotePinVisual() {
    global SN_PinBtn, SN_Pinned, SN_IsDark
    if (!IsObject(SN_PinBtn))
        return
    hdrColor := SN_IsDark ? "252832" : "F1F5F9"
    mutedColor := SN_IsDark ? "94A3B8" : "64748B"
    pinBg := SN_Pinned ? (SN_IsDark ? "1E3A5F" : "DBEAFE") : hdrColor
    pinCol := SN_Pinned ? (SN_IsDark ? "38BDF8" : "2563EB") : mutedColor
    try {
        SN_PinBtn.Opt("Background" . pinBg . " c" . pinCol)
        SN_PinBtn.Text := SN_Pinned ? Chr(0xE840) : Chr(0xE718)
        SN_PinBtn.Redraw()
    }
}

ToggleStickyNotePin(*) {
    global SN_Gui, SN_Pinned
    SN_Pinned := !SN_Pinned
    if (IsObject(SN_Gui))
        SN_Gui.Opt(SN_Pinned ? "+AlwaysOnTop" : "-AlwaysOnTop")
    UpdateStickyNotePinVisual()
}

CopyAllStickyNotes(*) {
    global SN_CopyBtn, SN_IsDark
    txt := LoadStickyNoteText()
    if (txt != "") {
        A_Clipboard := txt
        if (IsObject(SN_CopyBtn)) {
            SN_CopyBtn.Text := Chr(0xE73E)
            SN_CopyBtn.Opt("c" . (SN_IsDark ? "38BDF8" : "2563EB"))
            SetTimer(() => RestoreCopyBtnIcon(), -1000)
        }
    }
}

RestoreCopyBtnIcon() {
    global SN_CopyBtn, SN_IsDark
    if (IsObject(SN_CopyBtn)) {
        try {
            SN_CopyBtn.Text := Chr(0xE8C8)
            SN_CopyBtn.Opt("c" . (SN_IsDark ? "94A3B8" : "64748B"))
        }
    }
}

ToggleStickyNoteCollapse(*) {
    global SN_Gui, SN_Hwnd, SN_BodyHost, SN_WV, SN_CollapseBtn, SN_Collapsed, SN_LastExpandedH
    if (!IsObject(SN_Gui) || !SN_Hwnd)
        return
    SN_Collapsed := !SN_Collapsed
    rc := Buffer(16, 0)
    if (DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr)) {
        cw := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
        ch := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
        if (SN_Collapsed)
            SN_LastExpandedH := Max(120, ch)
        newH := SN_Collapsed ? 34 : Max(120, SN_LastExpandedH)
        if (IsObject(SN_BodyHost))
            SN_BodyHost.Visible := !SN_Collapsed
        if (IsObject(SN_WV))
            SN_WV.SetVisible(!SN_Collapsed)
        DllCall("SetWindowPos", "Ptr", SN_Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", cw, "Int", newH, "UInt", 0x0016)
    }
    if (IsObject(SN_CollapseBtn))
        try SN_CollapseBtn.Text := SN_Collapsed ? Chr(0xE70D) : Chr(0xE70E)
}

OnStickyNoteWebReady(wv) {
    wv.NavigateToString(GetStickyNoteHtml())
}

OnStickyNoteWebMessage(jsonStr) {
    global SN_Hwnd, SN_Collapsed, SN_LastExpandedH, SN_WebReady

    action := JsonGetStr(jsonStr, "action")
    switch action {
        case "ready":
            SN_WebReady := true
            PushStickyNoteState()
        case "save":
            txt := JsonGetStr(jsonStr, "text")
            txt := StrReplace(txt, "\r\n", "`r`n")
            txt := StrReplace(txt, "\n", "`r`n")
            txt := StrReplace(txt, "\r", "`r")
            txt := StrReplace(txt, "\t", "`t")
            SaveStickyNoteText(txt)
        case "copyItem":
            txt := JsonGetStr(jsonStr, "text")
            txt := StrReplace(txt, "\r\n", "`r`n")
            txt := StrReplace(txt, "\n", "`r`n")
            txt := StrReplace(txt, "\r", "`r")
            txt := StrReplace(txt, "\t", "`t")
            if (txt != "")
                A_Clipboard := txt
        case "autoHeight":
            if (SN_Collapsed || !SN_Hwnd)
                return
            targetH := Clamp(JsonGetInt(jsonStr, "height", 170), 120, 420)
            SN_LastExpandedH := targetH
            rc := Buffer(16, 0)
            if (DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr)) {
                cw := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
                ch := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
                if (Abs(ch - targetH) > 2)
                    DllCall("SetWindowPos", "Ptr", SN_Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", cw, "Int", targetH, "UInt", 0x0016)
            }
    }
}

PushStickyNoteState() {
    global SN_WV, SN_WebReady
    if (!SN_WebReady || !IsObject(SN_WV))
        return
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    txt := LoadStickyNoteText()
    payload := '{"type":"state"'
        . ',"dark":' . (isDark ? "true" : "false")
        . ',"placeholder":"' . EscapeJsonStr(L("SN_Placeholder")) . '"'
        . ',"cardCopy":"' . EscapeJsonStr(L("SN_CardCopy")) . '"'
        . ',"cardDelete":"' . EscapeJsonStr(L("SN_CardDelete")) . '"'
        . ',"text":"' . EscapeJsonStr(txt) . '"'
        . '}'
    SN_WV.PostWebMessageAsJson(payload)
}

OnStickyNoteSize(guiObj, minMax, width, height) {
    global SN_HeaderBgCtrl, SN_PinBtn, SN_CopyBtn, SN_CollapseBtn, SN_CloseBtn, SN_BodyHost, SN_WV, SN_LastWidth, SN_Collapsed
    if (minMax = -1)
        return
    if (width > 100)
        SN_LastWidth := width
    if (IsObject(SN_HeaderBgCtrl))
        SN_HeaderBgCtrl.Move(0, 0, width, 34)
    if (IsObject(SN_PinBtn))
        SN_PinBtn.Move(width - 114, 5, 24, 24)
    if (IsObject(SN_CopyBtn))
        SN_CopyBtn.Move(width - 86, 5, 24, 24)
    if (IsObject(SN_CollapseBtn))
        SN_CollapseBtn.Move(width - 58, 5, 24, 24)
    if (IsObject(SN_CloseBtn))
        SN_CloseBtn.Move(width - 30, 5, 24, 24)
    if (!SN_Collapsed && IsObject(SN_BodyHost)) {
        SN_BodyHost.Move(0, 34, width, Max(1, height - 34))
        if (IsObject(SN_WV))
            SN_WV.Resize()
    }
}

CheckStickyNoteFocus() {
    global SN_IsVisible, SN_Hwnd, SN_Pinned
    if (!SN_IsVisible || !SN_Hwnd) {
        SetTimer(CheckStickyNoteFocus, 0)
        return
    }
    if (SN_Pinned)
        return
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg != SN_Hwnd && !DllCall("IsChild", "Ptr", SN_Hwnd, "Ptr", fg))
        HideStickyNote()
}

HideStickyNote(*) {
    global SN_Gui, SN_WV, SN_IsVisible
    SetTimer(CheckStickyNoteFocus, 0)
    OnMessage(0x0084, OnSNHitTest, 0)
    OnMessage(0x00A3, OnSNHeaderDblClick, 0)
    if (IsObject(SN_WV))
        SN_WV.SetVisible(false)
    if (IsObject(SN_Gui))
        SN_Gui.Hide()
    SN_IsVisible := false
}

CleanupQuickTextTransform(*) {
    global SN_Gui, SN_WV
    CloseQuickTextBar()
    SetTimer(CheckStickyNoteFocus, 0)
    if (IsObject(SN_WV)) {
        try SN_WV.Dispose()
        SN_WV := ""
    }
    if (IsObject(SN_Gui)) {
        try SN_Gui.Destroy()
        SN_Gui := ""
    }
}

GetStickyNoteHtml() {
    return '
(
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<style>
:root {
  --bg: #ffffff;
  --menu-bg: #ffffff;
  --border: #e2e8f0;
  --text: #0f172a;
  --muted: #64748b;
  --hover: rgba(15, 23, 42, 0.08);
  --danger: #ef4444;
  --danger-bg: rgba(239, 68, 68, 0.10);
  --scroll: rgba(100, 116, 139, 0.35);
}
[data-theme="dark"] {
  --bg: #1e2028;
  --menu-bg: #262934;
  --border: #333846;
  --text: #f1f5f9;
  --muted: #94a3b8;
  --hover: rgba(255, 255, 255, 0.09);
  --danger: #f87171;
  --danger-bg: rgba(248, 113, 113, 0.14);
  --scroll: rgba(148, 163, 184, 0.35);
}
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
  height: 100%;
  background: var(--bg);
  color: var(--text);
  font-family: "Segoe UI", system-ui, sans-serif;
  overflow: hidden;
}
.body {
  height: 100%;
  padding: 8px 10px 10px 10px;
  display: flex;
  flex-direction: column;
  gap: 7px;
  overflow-y: hidden;
}
.body.scrollable { overflow-y: auto; }
.body::-webkit-scrollbar { width: 5px; }
.body::-webkit-scrollbar-track { background: transparent; }
.body::-webkit-scrollbar-thumb { background: var(--scroll); border-radius: 999px; }

.note-card {
  position: relative;
  border-radius: 9px;
  padding: 8px 28px 8px 10px;
  border: 1px solid var(--border);
  flex-shrink: 0;
}
.note-card.c0 { background: rgba(59, 130, 246, 0.08); border-color: rgba(59, 130, 246, 0.20); }
.note-card.c1 { background: rgba(16, 185, 129, 0.08); border-color: rgba(16, 185, 129, 0.20); }
.note-card.c2 { background: rgba(245, 158, 11, 0.08); border-color: rgba(245, 158, 11, 0.20); }
.note-card.c3 { background: rgba(168, 85, 247, 0.08); border-color: rgba(168, 85, 247, 0.20); }
[data-theme="dark"] .note-card.c0 { background: rgba(56, 189, 248, 0.11); border-color: rgba(56, 189, 248, 0.22); }
[data-theme="dark"] .note-card.c1 { background: rgba(52, 211, 153, 0.11); border-color: rgba(52, 211, 153, 0.22); }
[data-theme="dark"] .note-card.c2 { background: rgba(251, 191, 36, 0.11); border-color: rgba(251, 191, 36, 0.22); }
[data-theme="dark"] .note-card.c3 { background: rgba(192, 132, 252, 0.11); border-color: rgba(192, 132, 252, 0.22); }

.note-input {
  width: 100%;
  border: none;
  outline: none;
  resize: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.45;
  overflow: hidden;
  display: block;
}
.note-input::placeholder { color: var(--muted); opacity: 0.7; }

.card-more-btn {
  position: absolute;
  top: 5px;
  right: 5px;
  width: 22px;
  height: 22px;
  border: none;
  border-radius: 6px;
  background: transparent;
  color: var(--muted);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  opacity: 0.55;
  transition: opacity 0.12s ease, background-color 0.12s ease, color 0.12s ease;
}
.note-card:hover .card-more-btn,
.card-more-btn.open { opacity: 1; }
.card-more-btn:hover,
.card-more-btn.open { background: var(--hover); color: var(--text); }
.card-more-btn svg { width: 14px; height: 14px; }

.card-menu {
  position: absolute;
  top: 28px;
  right: 6px;
  min-width: 120px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  box-shadow: 0 8px 20px rgba(0, 0, 0, 0.18);
  padding: 4px;
  z-index: 50;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.card-menu-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  padding: 6px 8px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  gap: 7px;
  cursor: pointer;
  text-align: left;
}
.card-menu-item:hover { background: var(--hover); }
.card-menu-item.danger { color: var(--danger); }
.card-menu-item.danger:hover { background: var(--danger-bg); }
.card-menu-item svg { width: 13px; height: 13px; flex-shrink: 0; }
</style>
</head>
<body>
<div class="body" id="bodyWrap"></div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const bodyWrap = document.getElementById("bodyWrap");

const SEP = "\n──────────\n";
let saveTimer = null;
let currentPlaceholder = "";
let labelCopy = "Copy";
let labelDelete = "Delete";
let lastRawText = null;
let openMenuEl = null;
const MAX_BODY_H = 356;
const MIN_WIN_H = 120;

function closeCardMenu() {
  if (openMenuEl) {
    openMenuEl.remove();
    openMenuEl = null;
  }
  bodyWrap.querySelectorAll(".card-more-btn.open").forEach(b => b.classList.remove("open"));
}

document.addEventListener("click", (e) => {
  if (!e.target.closest(".card-menu") && !e.target.closest(".card-more-btn")) {
    closeCardMenu();
  }
});

function serializeNotes() {
  const inputs = Array.from(bodyWrap.querySelectorAll(".note-input"));
  return inputs.map(el => el.value).filter(v => v.trim() !== "").join(SEP);
}

function saveNow() {
  clearTimeout(saveTimer);
  const joined = serializeNotes();
  lastRawText = joined;
  post({ action: "save", text: joined });
}

function scheduleSave() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(saveNow, 200);
}

function resizeTextarea(ta) {
  ta.style.height = "1px";
  ta.style.height = ta.scrollHeight + "px";
}

function syncLayout(allowAutoHeight) {
  bodyWrap.querySelectorAll(".note-input").forEach(resizeTextarea);
  const needScroll = bodyWrap.scrollHeight > (allowAutoHeight ? MAX_BODY_H : bodyWrap.clientHeight + 2);
  bodyWrap.classList.toggle("scrollable", needScroll);
  if (allowAutoHeight) {
    const desiredWinH = Math.max(MIN_WIN_H, Math.min(400, 34 + bodyWrap.scrollHeight + 4));
    post({ action: "autoHeight", height: desiredWinH });
  }
}

function renderNotes(rawText) {
  closeCardMenu();
  const norm = (rawText || "").replace(/\r\n/g, "\n");
  let parts = norm.split(/\n?──────────\n?/).filter(s => s.trim() !== "");
  if (parts.length === 0) parts = [""];
  bodyWrap.innerHTML = "";
  parts.forEach((part, idx) => {
    const card = document.createElement("div");
    card.className = "note-card c" + (idx % 4);

    const ta = document.createElement("textarea");
    ta.className = "note-input";
    ta.rows = 1;
    ta.spellcheck = false;
    ta.placeholder = (idx === 0) ? currentPlaceholder : "";
    ta.value = part;
    ta.addEventListener("input", () => {
      resizeTextarea(ta);
      syncLayout(true);
      scheduleSave();
    });

    const moreBtn = document.createElement("button");
    moreBtn.type = "button";
    moreBtn.className = "card-more-btn";
    moreBtn.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"currentColor\"><circle cx=\"5\" cy=\"12\" r=\"2\"/><circle cx=\"12\" cy=\"12\" r=\"2\"/><circle cx=\"19\" cy=\"12\" r=\"2\"/></svg>";
    moreBtn.addEventListener("click", (e) => {
      e.stopPropagation();
      const wasOpen = moreBtn.classList.contains("open");
      closeCardMenu();
      if (wasOpen) return;
      moreBtn.classList.add("open");

      const menu = document.createElement("div");
      menu.className = "card-menu";

      const itemCopy = document.createElement("button");
      itemCopy.type = "button";
      itemCopy.className = "card-menu-item";
      itemCopy.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><rect x=\"9\" y=\"9\" width=\"13\" height=\"13\" rx=\"2\"/><path d=\"M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1\"/></svg><span></span>";
      itemCopy.querySelector("span").textContent = labelCopy;
      itemCopy.addEventListener("click", () => {
        post({ action: "copyItem", text: ta.value });
        closeCardMenu();
      });

      const itemDel = document.createElement("button");
      itemDel.type = "button";
      itemDel.className = "card-menu-item danger";
      itemDel.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><polyline points=\"3 6 5 6 21 6\"/><path d=\"M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6\"/><path d=\"M10 11v6\"/><path d=\"M14 11v6\"/></svg><span></span>";
      itemDel.querySelector("span").textContent = labelDelete;
      itemDel.addEventListener("click", () => {
        closeCardMenu();
        card.remove();
        saveNow();
        if (bodyWrap.children.length === 0) renderNotes("");
        syncLayout(true);
      });

      menu.appendChild(itemCopy);
      menu.appendChild(itemDel);
      card.appendChild(menu);
      openMenuEl = menu;
    });

    card.appendChild(ta);
    card.appendChild(moreBtn);
    bodyWrap.appendChild(card);
    resizeTextarea(ta);
  });
}

window.addEventListener("resize", () => {
  requestAnimationFrame(() => syncLayout(false));
});

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg || msg.type !== "state") return;
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  currentPlaceholder = msg.placeholder || "";
  labelCopy = msg.cardCopy || "Copy";
  labelDelete = msg.cardDelete || "Delete";
  const incoming = (msg.text || "").replace(/\r\n/g, "\n");
  if (lastRawText === null || incoming !== lastRawText.replace(/\r\n/g, "\n")) {
    lastRawText = incoming;
    renderNotes(incoming);
    requestAnimationFrame(() => syncLayout(true));
  } else {
    requestAnimationFrame(() => syncLayout(false));
  }
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}
