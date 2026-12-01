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

global QT_OsdGui := ""
global QT_OsdHwnd := 0
global QT_OsdBitmap := 0
global QT_OsdAlpha := 255
global QT_OsdVisible := false
global QT_OsdX := 0
global QT_OsdY := 0
global QT_OsdW := 0
global QT_OsdH := 0

global SN_Gui := ""
global SN_Hwnd := 0
global SN_WV := ""
global SN_WebReady := false
global SN_IsVisible := false
global SN_Pinned := false
global SN_Collapsed := false
global SN_LastWidth := 340
global SN_LastExpandedH := 180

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
    global QT_OsdGui, QT_OsdHwnd, QT_OsdAlpha, QT_OsdVisible
    global QT_OsdX, QT_OsdY, QT_OsdW, QT_OsdH

    if (IsSet(EnsureMicGdip) && !EnsureMicGdip())
        return

    SetTimer(QTOsdHoldTimer, 0)
    SetTimer(QTOsdFadeTimer, 0)

    if (!QT_OsdHwnd) {
        QT_OsdGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x20 +E0x08000000")
        QT_OsdHwnd := QT_OsdGui.Hwnd
    }

    scale := A_ScreenDPI / 96.0
    txtW := IsSet(MeasureAudioOsdTextWidth) ? MeasureAudioOsdTextWidth(msgText, 9.5 * scale, 1) : (StrLen(msgText) * 8.0 * scale)
    osdW := Max(Round(210 * scale), Min(Round(440 * scale), Round(txtW + 36 * scale)))
    osdH := Round(36 * scale)

    MonitorGetWorkArea(1, &waL, &waT, &waR, &waB)
    osdX := Round(waL + (waR - waL - osdW) / 2)
    osdY := Round(waB - osdH - 28 * scale)

    QT_OsdW := osdW
    QT_OsdH := osdH
    QT_OsdX := osdX
    QT_OsdY := osdY

    if (!RenderQTOsdBitmap(osdW, osdH, scale, msgText))
        return

    QT_OsdAlpha := 255
    PresentQTOsdBitmap(255)
    DllCall("ShowWindow", "Ptr", QT_OsdHwnd, "Int", 8)
    DllCall("SetWindowPos", "Ptr", QT_OsdHwnd, "Ptr", -1, "Int", osdX, "Int", osdY, "Int", osdW, "Int", osdH, "UInt", 0x0053)
    QT_OsdVisible := true

    SetTimer(QTOsdHoldTimer, -1600)
}

RenderQTOsdBitmap(w, h, scale, msgText) {
    global QT_OsdBitmap

    if (QT_OsdBitmap) {
        DllCall("DeleteObject", "Ptr", QT_OsdBitmap)
        QT_OsdBitmap := 0
    }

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

    radius := h / 2.0
    pPath := CreateMicRoundedRectPath(1.0, 1.0, w - 2.0, h - 2.0, radius - 1.0)
    if (pPath) {
        pBgBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xEA181A1F, "Ptr*", &pBgBrush)
        if (pBgBrush) {
            DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBgBrush, "Ptr", pPath)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
        }
        pBorderPen := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", 0x5538BDF8, "Float", 1.1 * scale, "Int", 2, "Ptr*", &pBorderPen)
        if (pBorderPen) {
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pBorderPen, "Ptr", pPath)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pBorderPen)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }

    DrawQTCenteredText(pGraphics, msgText, 12.0 * scale, 0.0, w - 24.0 * scale, h, 9.5 * scale, 1, 0xFFF1F5F9)

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    if (!hBitmap)
        return false
    QT_OsdBitmap := hBitmap
    return true
}

PresentQTOsdBitmap(alpha := 255) {
    global QT_OsdHwnd, QT_OsdBitmap, QT_OsdX, QT_OsdY, QT_OsdW, QT_OsdH
    if (!QT_OsdHwnd || !QT_OsdBitmap)
        return
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", QT_OsdBitmap, "Ptr")

    ptDst := Buffer(8, 0), NumPut("Int", QT_OsdX, "Int", QT_OsdY, ptDst)
    sz := Buffer(8, 0), NumPut("Int", QT_OsdW, "Int", QT_OsdH, sz)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0)
    NumPut("UChar", 0, "UChar", 0, "UChar", alpha, "UChar", 1, blend)

    DllCall("UpdateLayeredWindow", "Ptr", QT_OsdHwnd, "Ptr", hdcScreen, "Ptr", ptDst.Ptr, "Ptr", sz.Ptr, "Ptr", hdcMem, "Ptr", ptSrc.Ptr, "UInt", 0, "Ptr", blend.Ptr, "UInt", 2)

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
}

QTOsdHoldTimer() {
    SetTimer(QTOsdFadeTimer, 16)
}

QTOsdFadeTimer() {
    global QT_OsdAlpha
    QT_OsdAlpha -= 24
    if (QT_OsdAlpha <= 0) {
        QT_OsdAlpha := 0
        SetTimer(QTOsdFadeTimer, 0)
        HideQuickTextOsd()
    } else {
        PresentQTOsdBitmap(QT_OsdAlpha)
    }
}

HideQuickTextOsd(*) {
    global QT_OsdHwnd, QT_OsdVisible, QT_OsdBitmap
    SetTimer(QTOsdHoldTimer, 0)
    SetTimer(QTOsdFadeTimer, 0)
    if (QT_OsdHwnd && QT_OsdVisible) {
        DllCall("ShowWindow", "Ptr", QT_OsdHwnd, "Int", 0)
        QT_OsdVisible := false
    }
    if (QT_OsdBitmap) {
        DllCall("DeleteObject", "Ptr", QT_OsdBitmap)
        QT_OsdBitmap := 0
    }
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
    global SN_Gui, SN_Hwnd, SN_WV, SN_WebReady, SN_IsVisible, SN_Pinned, SN_Collapsed, SN_LastWidth, SN_LastExpandedH

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    if (IsObject(SN_Gui) && SN_Hwnd && DllCall("IsWindow", "Ptr", SN_Hwnd)) {
        if (SN_Collapsed)
            SN_Collapsed := false
        if (IsObject(SN_WV))
            SN_WV.SetVisible(true)
        SN_Gui.Show()
        WinActivate("ahk_id " . SN_Hwnd)
        SN_IsVisible := true
        if (SN_WebReady)
            PushStickyNoteState()
        SetTimer(CheckStickyNoteFocus, 90)
        return
    }

    SN_WebReady := false
    SN_Collapsed := false
    g := Gui((SN_Pinned ? "+AlwaysOnTop " : "") . "-Caption +Resize +ToolWindow +MinSize260x34", L("SN_Title"))
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    SN_Gui := g
    SN_Hwnd := g.Hwnd

    g.OnEvent("Size", OnStickyNoteSize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    initW := SN_LastWidth
    initH := SN_LastExpandedH
    px := waL + ((waR - waL - initW) // 2)
    py := waT + ((waB - waT - initH) // 2)
    g.Show("x" . px . " y" . py . " w" . initW . " h" . initH)

    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    SN_IsVisible := true
    try {
        SN_WV := WebView2Host(g, "", OnStickyNoteWebReady, bgArgb)
        SN_WV.OnMessage := OnStickyNoteWebMessage
    }
    SetTimer(CheckStickyNoteFocus, 90)
}

OnStickyNoteWebReady(wv) {
    wv.NavigateToString(GetStickyNoteHtml())
}

OnStickyNoteWebMessage(jsonStr) {
    global SN_Gui, SN_Hwnd, SN_Pinned, SN_Collapsed, SN_LastWidth, SN_LastExpandedH, SN_WebReady

    action := JsonGetStr(jsonStr, "action")
    switch action {
        case "ready":
            SN_WebReady := true
            PushStickyNoteState()
        case "moveBy":
            if (SN_Hwnd) {
                dx := JsonGetInt(jsonStr, "dx", 0)
                dy := JsonGetInt(jsonStr, "dy", 0)
                if (dx != 0 || dy != 0) {
                    WinGetPos(&wx, &wy, , , "ahk_id " . SN_Hwnd)
                    WinMove(wx + dx, wy + dy, , , "ahk_id " . SN_Hwnd)
                }
            }
        case "save":
            txt := JsonGetStr(jsonStr, "text")
            txt := StrReplace(txt, "\r\n", "`r`n")
            txt := StrReplace(txt, "\n", "`r`n")
            txt := StrReplace(txt, "\r", "`r")
            txt := StrReplace(txt, "\t", "`t")
            SaveStickyNoteText(txt)
        case "copy":
            txt := LoadStickyNoteText()
            if (txt != "")
                A_Clipboard := txt
        case "togglePin":
            SN_Pinned := !SN_Pinned
            if (IsObject(SN_Gui))
                SN_Gui.Opt(SN_Pinned ? "+AlwaysOnTop" : "-AlwaysOnTop")
            PushStickyNoteState()
        case "toggleCollapse":
            SN_Collapsed := !SN_Collapsed
            if (IsObject(SN_Gui) && SN_Hwnd) {
                WinGetPos(, , &cw, &ch, "ahk_id " . SN_Hwnd)
                if (SN_Collapsed) {
                    SN_LastExpandedH := Max(120, ch)
                    WinMove(, , , 34, "ahk_id " . SN_Hwnd)
                } else {
                    WinMove(, , , Max(120, SN_LastExpandedH), "ahk_id " . SN_Hwnd)
                }
            }
            PushStickyNoteState()
        case "autoHeight":
            if (SN_Collapsed || !SN_Hwnd)
                return
            targetH := Clamp(JsonGetInt(jsonStr, "height", 160), 120, 420)
            SN_LastExpandedH := targetH
            WinGetPos(, , &cw, &ch, "ahk_id " . SN_Hwnd)
            if (Abs(ch - targetH) > 2)
                WinMove(, , , targetH, "ahk_id " . SN_Hwnd)
        case "close":
            HideStickyNote()
    }
}

PushStickyNoteState() {
    global SN_WV, SN_WebReady, SN_Pinned, SN_Collapsed
    if (!SN_WebReady || !IsObject(SN_WV))
        return
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    txt := LoadStickyNoteText()
    payload := '{"type":"state"'
        . ',"dark":' . (isDark ? "true" : "false")
        . ',"pinned":' . (SN_Pinned ? "true" : "false")
        . ',"collapsed":' . (SN_Collapsed ? "true" : "false")
        . ',"title":"' . EscapeJsonStr(L("SN_ShortTitle")) . '"'
        . ',"placeholder":"' . EscapeJsonStr(L("SN_Placeholder")) . '"'
        . ',"pinTip":"' . EscapeJsonStr(L("SN_PinTip")) . '"'
        . ',"copyTip":"' . EscapeJsonStr(L("SN_CopyTip")) . '"'
        . ',"collapseTip":"' . EscapeJsonStr(L("SN_CollapseTip")) . '"'
        . ',"closeTip":"' . EscapeJsonStr(L("SN_CloseTip")) . '"'
        . ',"text":"' . EscapeJsonStr(txt) . '"'
        . '}'
    SN_WV.PostWebMessageAsJson(payload)
}

OnStickyNoteSize(guiObj, minMax, width, height) {
    global SN_WV, SN_LastWidth
    if (minMax = -1)
        return
    if (width > 100)
        SN_LastWidth := width
    if (IsObject(SN_WV))
        SN_WV.Resize()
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
    if (IsObject(SN_WV))
        SN_WV.SetVisible(false)
    if (IsObject(SN_Gui))
        SN_Gui.Hide()
    SN_IsVisible := false
}

CleanupQuickTextTransform(*) {
    global SN_Gui, SN_WV, QT_OsdGui, QT_OsdHwnd
    CloseQuickTextBar()
    HideQuickTextOsd()
    if (IsObject(QT_OsdGui)) {
        try QT_OsdGui.Destroy()
        QT_OsdGui := ""
    }
    QT_OsdHwnd := 0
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
  --hdr: #f8fafc;
  --border: #e2e8f0;
  --text: #0f172a;
  --muted: #64748b;
  --hover: rgba(15, 23, 42, 0.07);
  --accent: #2563eb;
  --accent-bg: rgba(37, 99, 235, 0.12);
  --scroll: rgba(100, 116, 139, 0.35);
}
[data-theme="dark"] {
  --bg: #1e2028;
  --hdr: #252832;
  --border: #2e323f;
  --text: #f1f5f9;
  --muted: #94a3b8;
  --hover: rgba(255, 255, 255, 0.08);
  --accent: #38bdf8;
  --accent-bg: rgba(56, 189, 248, 0.16);
  --scroll: rgba(148, 163, 184, 0.35);
}
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
  height: 100%;
  background: var(--bg);
  color: var(--text);
  font-family: "Segoe UI", system-ui, sans-serif;
  overflow: hidden;
  user-select: none;
}
.shell {
  display: flex;
  flex-direction: column;
  height: 100%;
}
.hdr {
  height: 34px;
  min-height: 34px;
  background: var(--hdr);
  border-bottom: 1px solid var(--border);
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 8px 0 12px;
  cursor: grab;
}
.hdr.collapsed { border-bottom: none; }
.title {
  font-size: 12px;
  font-weight: 600;
  line-height: 1;
  color: var(--text);
  letter-spacing: -0.1px;
  display: flex;
  align-items: center;
}
.actions {
  display: flex;
  align-items: center;
  gap: 2px;
}
.icon-btn {
  width: 24px;
  height: 24px;
  border: none;
  border-radius: 6px;
  background: transparent;
  color: var(--muted);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: background-color 0.14s ease, color 0.14s ease;
}
.icon-btn:hover { background: var(--hover); color: var(--text); }
.icon-btn.active { background: var(--accent-bg); color: var(--accent); }
.icon-btn.close:hover { background: rgba(239, 68, 68, 0.14); color: #ef4444; }
.icon-btn svg { width: 13.5px; height: 13.5px; display: block; }
.body {
  flex: 1;
  padding: 8px 10px 10px 12px;
  display: flex;
  min-height: 0;
}
.body.hidden { display: none; }
textarea {
  width: 100%;
  height: 100%;
  border: none;
  outline: none;
  resize: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.45;
  overflow-y: hidden;
  user-select: text;
}
textarea.scrollable { overflow-y: auto; }
textarea::placeholder { color: var(--muted); opacity: 0.7; }
textarea::-webkit-scrollbar { width: 5px; }
textarea::-webkit-scrollbar-track { background: transparent; }
textarea::-webkit-scrollbar-thumb { background: var(--scroll); border-radius: 999px; }
</style>
</head>
<body>
<div class="shell">
  <div class="hdr" id="hdr">
    <span class="title" id="lblTitle">Notes</span>
    <div class="actions">
      <button class="icon-btn" id="btnPin" type="button">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 17v5"/><path d="M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z"/></svg>
      </button>
      <button class="icon-btn" id="btnCopy" type="button">
        <svg id="icoCopy" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2" ry="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>
      </button>
      <button class="icon-btn" id="btnCollapse" type="button">
        <svg id="icoCollapse" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="18 15 12 9 6 15"/></svg>
      </button>
      <button class="icon-btn close" id="btnClose" type="button">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>
      </button>
    </div>
  </div>
  <div class="body" id="bodyWrap">
    <textarea id="txtNote" spellcheck="false"></textarea>
  </div>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const txt = document.getElementById("txtNote");
const hdr = document.getElementById("hdr");
const bodyWrap = document.getElementById("bodyWrap");
const btnPin = document.getElementById("btnPin");
const btnCopy = document.getElementById("btnCopy");
const btnCollapse = document.getElementById("btnCollapse");
const btnClose = document.getElementById("btnClose");
const icoCollapse = document.getElementById("icoCollapse");
const icoCopy = document.getElementById("icoCopy");

let saveTimer = null;
let isCollapsed = false;
const MAX_CONTENT_H = 340;
const MIN_WIN_H = 120;

function syncAutoHeight() {
  if (isCollapsed) return;
  const prevScroll = txt.scrollTop;
  txt.style.height = "auto";
  const sh = txt.scrollHeight;
  const needScroll = sh > MAX_CONTENT_H;
  txt.classList.toggle("scrollable", needScroll);
  txt.style.height = "100%";
  txt.scrollTop = prevScroll;
  const desiredWinH = Math.max(MIN_WIN_H, Math.min(400, 34 + 18 + sh));
  post({ action: "autoHeight", height: desiredWinH });
}

let dragState = null;
hdr.addEventListener("mousedown", (e) => {
  if (e.button !== 0 || e.target.closest(".icon-btn")) return;
  dragState = { lastX: e.screenX, lastY: e.screenY, moved: false };
  hdr.style.cursor = "grabbing";
});
window.addEventListener("mousemove", (e) => {
  if (!dragState) return;
  const dx = e.screenX - dragState.lastX;
  const dy = e.screenY - dragState.lastY;
  if (!dragState.moved && Math.abs(dx) < 3 && Math.abs(dy) < 3) return;
  dragState.moved = true;
  dragState.lastX = e.screenX;
  dragState.lastY = e.screenY;
  if (dx !== 0 || dy !== 0) post({ action: "moveBy", dx, dy });
});
window.addEventListener("mouseup", () => {
  if (dragState) {
    dragState = null;
    hdr.style.cursor = "grab";
  }
});
hdr.addEventListener("dblclick", (e) => {
  if (e.target.closest(".icon-btn")) return;
  post({ action: "toggleCollapse" });
});

txt.addEventListener("input", () => {
  syncAutoHeight();
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => post({ action: "save", text: txt.value }), 220);
});

btnPin.addEventListener("click", () => post({ action: "togglePin" }));
btnCollapse.addEventListener("click", () => post({ action: "toggleCollapse" }));
btnClose.addEventListener("click", () => post({ action: "close" }));
btnCopy.addEventListener("click", () => {
  post({ action: "copy" });
  icoCopy.innerHTML = "<polyline points=\"20 6 9 17 4 12\"/>";
  btnCopy.classList.add("active");
  setTimeout(() => {
    icoCopy.innerHTML = "<rect x=\"9\" y=\"9\" width=\"13\" height=\"13\" rx=\"2\" ry=\"2\"/><path d=\"M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1\"/>";
    btnCopy.classList.remove("active");
  }, 1100);
});

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg || msg.type !== "state") return;
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  document.getElementById("lblTitle").textContent = msg.title || "Notes";
  txt.placeholder = msg.placeholder || "";
  btnPin.title = msg.pinTip || "";
  btnCopy.title = msg.copyTip || "";
  btnCollapse.title = msg.collapseTip || "";
  btnClose.title = msg.closeTip || "";
  btnPin.classList.toggle("active", !!msg.pinned);
  isCollapsed = !!msg.collapsed;
  hdr.classList.toggle("collapsed", isCollapsed);
  bodyWrap.classList.toggle("hidden", isCollapsed);
  icoCollapse.innerHTML = isCollapsed
    ? "<polyline points=\"6 9 12 15 18 9\"/>"
    : "<polyline points=\"18 15 12 9 6 15\"/>";
  if (typeof msg.text === "string" && txt.value !== msg.text) {
    txt.value = msg.text;
  }
  if (!isCollapsed) {
    requestAnimationFrame(syncAutoHeight);
  }
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}
