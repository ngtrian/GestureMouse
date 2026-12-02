; QuickTextTransform.ahk - Thanh chữ nhanh (GDI+) & Ghi chú nổi hiện đại (WebView2) (AutoHotkey v2)
#Requires AutoHotkey v2.0

global QuickTextEnabled := 1
global QuickTextHotkey := "^!q"
global StickyNoteHotkey := "^!n"
global QuickTextButtons := "upper,lower,title,sentence,noaccent,clean,search,translate,note,context"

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

global TR_Gui := ""
global TR_Hwnd := 0
global TR_WV := ""
global TR_WebReady := false
global TR_IsVisible := false
global TR_SourceText := ""
global TR_TargetLang := "vi"
global TR_IsDark := false

global SN_Gui := ""
global SN_Hwnd := 0
global SN_HeaderBgCtrl := ""
global SN_TitleCtrl := ""
global SN_PinBtn := ""
global SN_ViewBtn := ""
global SN_TrashBtn := ""
global SN_CopyBtn := ""
global SN_CollapseBtn := ""
global SN_CloseBtn := ""
global SN_BodyHost := ""
global SN_WV := ""
global SN_WebReady := false
global SN_IsVisible := false
global SN_Pinned := false
global SN_ViewMode := "list"
global SN_TrashOpen := false
global SN_Collapsed := false
global SN_LastX := -1
global SN_LastY := -1
global SN_LastWidth := 360
global SN_LastExpandedH := 240
global SN_IsDark := false

InitQuickTextTransform() {
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey
    global QuickTextButtons
    global SN_Pinned, SN_ViewMode, SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH

    QuickTextEnabled := 1
    QuickTextHotkey := "^!q"
    StickyNoteHotkey := "^!n"
    QuickTextButtons := "upper,lower,title,sentence,noaccent,clean,search,translate,note,context"

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try {
        vEn := RegRead(regKey, "QuickTextEnabled")
        if (vEn != "")
            QuickTextEnabled := vEn ? 1 : 0
    }
    try QuickTextHotkey := RegRead(regKey, "QuickTextHotkey")
    try StickyNoteHotkey := RegRead(regKey, "StickyNoteHotkey")
    try {
        vBtns := RegRead(regKey, "QuickTextButtons")
        if (vBtns != "")
            QuickTextButtons := vBtns
    }
    try SN_Pinned := RegRead(regKey, "SN_Pinned") ? true : false
    try {
        vVm := RegRead(regKey, "SN_ViewMode")
        if (vVm = "list" || vVm = "card")
            SN_ViewMode := vVm
    }
    try SN_LastX := Integer(RegRead(regKey, "SN_X"))
    try SN_LastY := Integer(RegRead(regKey, "SN_Y"))
    try {
        vW := Integer(RegRead(regKey, "SN_W"))
        if (vW >= 260)
            SN_LastWidth := vW
    }
    try {
        vH := Integer(RegRead(regKey, "SN_H"))
        if (vH >= 120)
            SN_LastExpandedH := vH
    }

    ApplyQuickTextHotkeys()
    OnExit(CleanupQuickTextTransform)

    if (QuickTextEnabled && SN_Pinned)
        SetTimer(() => ShowStickyNote(true), -450)
}

SaveQuickTextSettings() {
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey, QuickTextButtons
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(QuickTextEnabled ? 1 : 0, "REG_DWORD", regKey, "QuickTextEnabled")
    try RegWrite(QuickTextHotkey, "REG_SZ", regKey, "QuickTextHotkey")
    try RegWrite(StickyNoteHotkey, "REG_SZ", regKey, "StickyNoteHotkey")
    try RegWrite(QuickTextButtons, "REG_SZ", regKey, "QuickTextButtons")
}

SaveStickyNoteWinState() {
    global SN_Pinned, SN_ViewMode, SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(SN_Pinned ? 1 : 0, "REG_DWORD", regKey, "SN_Pinned")
    try RegWrite(SN_ViewMode, "REG_SZ", regKey, "SN_ViewMode")
    try RegWrite(SN_LastX, "REG_DWORD", regKey, "SN_X")
    try RegWrite(SN_LastY, "REG_DWORD", regKey, "SN_Y")
    try RegWrite(SN_LastWidth, "REG_DWORD", regKey, "SN_W")
    try RegWrite(SN_LastExpandedH, "REG_DWORD", regKey, "SN_H")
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
QT_IsButtonEnabled(id) {
    global QuickTextButtons
    return InStr("," . QuickTextButtons . ",", "," . id . ",") > 0
}

QT_DetectContext(txt) {
    t := Trim(txt, " `t`r`n")
    if (t = "" || InStr(t, "`n") || InStr(t, "`r"))
        return ""
    if RegExMatch(t, "i)^(?:https?://|www\.)\S+$")
        return "url"
    if RegExMatch(t, '^(?:[A-Za-z]:\\|\\\\)[^\r\n<>:"/|?*]+$') && (FileExist(t) || DirExist(t))
        return "path"
    if RegExMatch(t, "^[^\s@]+@[^\s@]+\.[^\s@]{2,}$")
        return "email"
    if RegExMatch(t, "^\+?\d[\d\s().\-]{7,18}\d$")
        return "phone"
    return ""
}

ShowQuickTextBar() {
    global QT_BarGui, QT_BarHwnd, QT_BarVisible, QT_CapturedText
    global QT_BarX, QT_BarY, QT_BarW, QT_BarH, QT_BtnRects, QT_HoverIdx

    CloseQuickTextBar()
    if (IsSet(EnsureMicGdip) && !EnsureMicGdip())
        return

    scale := A_ScreenDPI / 96.0
    padX := Round(7 * scale)
    padY := Round(6 * scale)
    gap := Round(5 * scale)
    btnH := Round(38 * scale)

    ctx := QT_DetectContext(QT_CapturedText)
    items := []

    if (ctx = "url" && QT_IsButtonEnabled("context"))
        items.Push({ id: "openUrl", icon: "link", label: "", w: Round(40 * scale), accent: true, tip: L("QT_TipOpenUrl") })
    else if (ctx = "path" && QT_IsButtonEnabled("context"))
        items.Push({ id: "openPath", icon: "folder", label: "", w: Round(40 * scale), accent: true, tip: L("QT_TipOpenPath") })
    else if (ctx = "email" && QT_IsButtonEnabled("context"))
        items.Push({ id: "copyEmail", icon: "", label: "@", w: Round(40 * scale), accent: true, tip: L("QT_TipCopyEmail") })
    else if (ctx = "phone" && QT_IsButtonEnabled("context"))
        items.Push({ id: "copyPhone", icon: "phone", label: "", w: Round(40 * scale), accent: true, tip: L("QT_TipCopyPhone") })

    if (QT_IsButtonEnabled("upper"))
        items.Push({ id: "upper", icon: "", label: "AA", w: Round(38 * scale), accent: false, tip: L("QT_TipUpper") })
    if (QT_IsButtonEnabled("lower"))
        items.Push({ id: "lower", icon: "", label: "aa", w: Round(38 * scale), accent: false, tip: L("QT_TipLower") })
    if (QT_IsButtonEnabled("title"))
        items.Push({ id: "title", icon: "", label: "Aa", w: Round(38 * scale), accent: false, tip: L("QT_TipTitle") })
    if (QT_IsButtonEnabled("sentence"))
        items.Push({ id: "sentence", icon: "", label: "A.", w: Round(38 * scale), accent: false, tip: L("QT_TipSentence") })
    if (QT_IsButtonEnabled("noaccent"))
        items.Push({ id: "noaccent", icon: "", label: "Â→A", w: Round(46 * scale), accent: false, tip: L("QT_TipNoAccent") })
    if (QT_IsButtonEnabled("clean"))
        items.Push({ id: "clean", icon: "clean", label: "", w: Round(38 * scale), accent: false, tip: L("QT_TipClean") })
    if (QT_IsButtonEnabled("search"))
        items.Push({ id: "search", icon: "search", label: "", w: Round(38 * scale), accent: false, tip: L("QT_TipSearch") })
    if (QT_IsButtonEnabled("translate"))
        items.Push({ id: "translate", icon: "", label: "文A", w: Round(40 * scale), accent: false, tip: L("QT_TipTranslate") })
    if (QT_IsButtonEnabled("note"))
        items.Push({ id: "note", icon: "note", label: "", w: Round(40 * scale), accent: true, tip: L("QT_TipNote") })

    if (items.Length = 0)
        items.Push({ id: "note", icon: "note", label: "", w: Round(40 * scale), accent: true, tip: L("QT_TipNote") })

    QT_BtnRects := []
    curX := padX
    for idx, it in items {
        keyLbl := (idx <= 9) ? String(idx) : ""
        QT_BtnRects.Push({ idx: idx, id: it.id, icon: it.icon, x: curX, y: padY, w: it.w, h: btnH, key: keyLbl, label: it.label, accent: it.accent, tip: it.tip })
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

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x08000000", "QuickTextBar")
    QT_BarGui := g
    QT_BarHwnd := g.Hwnd

    if (!RenderQuickTextBarBitmap(scale))
        return
    PresentQuickTextBarBitmap()
    DllCall("ShowWindow", "Ptr", QT_BarHwnd, "Int", 4) ; SW_SHOWNOACTIVATE
    DllCall("SetWindowPos", "Ptr", QT_BarHwnd, "Ptr", -1, "Int", px, "Int", py, "Int", barW, "Int", barH, "UInt", 0x0053)
    QT_BarVisible := true

    SetQuickTextBarHotkeys(true)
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

        icX := b.x + (b.w - 4.0 * scale) / 2.0
        icY := b.y + (b.h + 4.0 * scale) / 2.0
        if (b.icon = "note") {
            DrawQTNotePlusVectorIcon(pGraphics, icX, icY, scale, lblCol)
        } else if (b.icon = "search") {
            DrawQTSearchVectorIcon(pGraphics, icX, icY, scale, lblCol)
        } else if (b.icon = "clean") {
            DrawQTCleanVectorIcon(pGraphics, icX, icY, scale, lblCol)
        } else if (b.icon = "link") {
            DrawQTLinkVectorIcon(pGraphics, icX, icY, scale, lblCol)
        } else if (b.icon = "folder") {
            DrawQTFolderVectorIcon(pGraphics, icX, icY, scale, lblCol)
        } else if (b.icon = "phone") {
            DrawQTPhoneVectorIcon(pGraphics, icX, icY, scale, lblCol)
        } else {
            DrawQTCenteredText(pGraphics, b.label, b.x, b.y + 5.0 * scale, b.w - 4.0 * scale, b.h - 6.0 * scale, 10.8 * scale, 1, lblCol)
        }
        if (b.key != "")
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

DrawQTSearchVectorIcon(pGraphics, cx, cy, scale, color) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.6 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        r := 4.8 * scale
        DllCall("gdiplus\GdipDrawEllipse", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - r - 1.5 * scale, "Float", cy - r - 1.5 * scale, "Float", r * 2, "Float", r * 2)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx + 2.0 * scale, "Float", cy + 2.0 * scale, "Float", cx + 6.2 * scale, "Float", cy + 6.2 * scale)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

DrawQTCleanVectorIcon(pGraphics, cx, cy, scale, color) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.5 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        ; 3 dòng căn gọn + đường quét
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - 6.0 * scale, "Float", cy - 4.0 * scale, "Float", cx + 6.0 * scale, "Float", cy - 4.0 * scale)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - 6.0 * scale, "Float", cy, "Float", cx + 4.0 * scale, "Float", cy)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - 6.0 * scale, "Float", cy + 4.0 * scale, "Float", cx + 6.0 * scale, "Float", cy + 4.0 * scale)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

DrawQTLinkVectorIcon(pGraphics, cx, cy, scale, color) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.6 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        ; Mũi tên mở ngoài góc phải trên
        x0 := cx - 5.5 * scale, y0 := cy + 5.5 * scale
        x1 := cx + 5.5 * scale, y1 := cy - 5.5 * scale
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", x0, "Float", y0, "Float", x1, "Float", y1)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", x1 - 5.0 * scale, "Float", y1, "Float", x1, "Float", y1)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", x1, "Float", y1, "Float", x1, "Float", y1 + 5.0 * scale)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

DrawQTFolderVectorIcon(pGraphics, cx, cy, scale, color) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.5 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        w := 13.0 * scale, h := 10.0 * scale
        x := cx - w / 2.0, y := cy - h / 2.0 + 1.0 * scale
        pRect := CreateMicRoundedRectPath(x, y, w, h, 2.0 * scale)
        if (pRect) {
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pPen, "Ptr", pRect)
            DllCall("gdiplus\GdipDeletePath", "Ptr", pRect)
        }
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", x + 1.5 * scale, "Float", y - 2.0 * scale, "Float", x + 6.0 * scale, "Float", y - 2.0 * scale)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

DrawQTPhoneVectorIcon(pGraphics, cx, cy, scale, color) {
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.5 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        w := 9.0 * scale, h := 14.0 * scale
        x := cx - w / 2.0, y := cy - h / 2.0
        pRect := CreateMicRoundedRectPath(x, y, w, h, 2.0 * scale)
        if (pRect) {
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pPen, "Ptr", pRect)
            DllCall("gdiplus\GdipDeletePath", "Ptr", pRect)
        }
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - 1.5 * scale, "Float", y + h - 2.5 * scale, "Float", cx + 1.5 * scale, "Float", y + h - 2.5 * scale)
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
    for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Numpad1", "Numpad2", "Numpad3", "Numpad4", "Numpad5", "Numpad6", "Numpad7", "Numpad8", "Numpad9", "Escape"] {
        try Hotkey("*" . k, QTBarKeyHandler, enable ? "On" : "Off")
    }
    try Hotkey("~*LButton", QTBarOutsideClickHandler, enable ? "On" : "Off")
    HotIf()
    active := enable
}

QTBarOutsideClickHandler(*) {
    global QT_BarVisible, QT_BarHwnd
    if (!QT_BarVisible)
        return
    MouseGetPos(, , &mWin)
    if (mWin != QT_BarHwnd)
        SetTimer(CloseQuickTextBar, -10)
}

QTBarKeyHandler(ThisHotkey) {
    global QT_BtnRects
    k := RegExReplace(ThisHotkey, "^\*?(?:Numpad)?")
    if (k = "Escape") {
        CloseQuickTextBar()
        return
    }
    idx := Integer(k)
    if (idx >= 1 && idx <= QT_BtnRects.Length)
        ExecuteQuickTextAction(idx)
}

CloseQuickTextBar(*) {
    global QT_BarGui, QT_BarHwnd, QT_BarVisible, QT_BarBitmap, QT_HoverIdx
    SetQuickTextBarHotkeys(false)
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

ExecuteQuickTextAction(idx) {
    global QT_CapturedText, QT_SavedClip, QT_TargetHwnd, QT_BtnRects

    if (idx < 1 || idx > QT_BtnRects.Length)
        return
    actionId := QT_BtnRects[idx].id

    txt := QT_CapturedText
    savedClip := QT_SavedClip
    targetHwnd := QT_TargetHwnd

    QT_CapturedText := ""
    QT_SavedClip := ""
    CloseQuickTextBar()

    if (txt = "")
        return

    if (actionId = "note") {
        AppendToStickyNote(txt)
        return
    }
    if (actionId = "openUrl") {
        u := Trim(txt, " `t`r`n")
        if (SubStr(u, 1, 4) = "www.")
            u := "https://" . u
        try Run(u)
        return
    }
    if (actionId = "openPath") {
        p := Trim(txt, " `t`r`n")
        try {
            if (DirExist(p))
                Run('explorer.exe "' . p . '"')
            else
                Run('explorer.exe /select,"' . p . '"')
        }
        return
    }
    if (actionId = "copyEmail") {
        A_Clipboard := Trim(txt, " `t`r`n")
        ShowQuickTextOsd(L("QT_CopiedEmail"))
        return
    }
    if (actionId = "copyPhone") {
        A_Clipboard := RegExReplace(Trim(txt, " `t`r`n"), "[^\d+]", "")
        ShowQuickTextOsd(L("QT_CopiedPhone"))
        return
    }
    if (actionId = "search") {
        q := QT_UrlEncode(Trim(txt, " `t`r`n"))
        try Run("https://www.google.com/search?q=" . q)
        return
    }
    if (actionId = "translate") {
        ShowQuickTranslatePopup(Trim(txt, " `t`r`n"))
        return
    }

    switch actionId {
        case "upper":    out := StrUpper(txt)
        case "lower":    out := StrLower(txt)
        case "title":    out := StrTitle(txt)
        case "sentence": out := QT_ToSentenceCase(txt)
        case "noaccent": out := QT_RemoveVietnameseDiacritics(txt)
        case "clean":    out := QT_CleanWhitespace(txt)
        default: return
    }

    if (targetHwnd && DllCall("IsWindow", "Ptr", targetHwnd) && WinExist("A") != targetHwnd) {
        try WinActivate("ahk_id " . targetHwnd)
        Sleep(30)
    }

    A_Clipboard := out
    Sleep(30)
    Send("^v")
    if (savedClip != "")
        SetTimer(() => (A_Clipboard := savedClip), -220)
}

QT_CleanWhitespace(str) {
    str := StrReplace(str, "`r`n", "`n")
    str := StrReplace(str, "`r", "`n")
    lines := StrSplit(str, "`n")
    outLines := []
    prevBlank := false
    for _, ln in lines {
        cleaned := Trim(RegExReplace(ln, "[ \t]+", " "))
        if (cleaned = "") {
            if (!prevBlank && outLines.Length > 0)
                outLines.Push("")
            prevBlank := true
        } else {
            outLines.Push(cleaned)
            prevBlank := false
        }
    }
    while (outLines.Length > 0 && outLines[outLines.Length] = "")
        outLines.Pop()
    res := ""
    for i, ln in outLines
        res .= (i > 1 ? "`r`n" : "") . ln
    return res
}

QT_UrlEncode(str) {
    buf := Buffer(StrPut(str, "UTF-8"), 0)
    len := StrPut(str, buf, "UTF-8") - 1
    out := ""
    Loop len {
        b := NumGet(buf, A_Index - 1, "UChar")
        if ((b >= 0x30 && b <= 0x39) || (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A) || b = 0x2D || b = 0x5F || b = 0x2E || b = 0x7E)
            out .= Chr(b)
        else if (b = 0x20)
            out .= "+"
        else
            out .= Format("%{:02X}", b)
    }
    return out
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
; POPUP DỊCH NHANH MINI (WEBVIEW2 + GOOGLE TRANSLATE)
; ========================================================
ShowQuickTranslatePopup(srcText) {
    global TR_Gui, TR_Hwnd, TR_WV, TR_WebReady, TR_IsVisible, TR_SourceText, TR_TargetLang, TR_IsDark

    TR_SourceText := srcText
    hasViDiacritics := RegExMatch(srcText, "[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ]")
    TR_TargetLang := hasViDiacritics ? "en" : "vi"

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    TR_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    w := 370
    h := 230
    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt.Ptr)
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    px := Min(Max(mx - (w // 2), waL + 10), waR - w - 10)
    py := my + 18
    if (py + h > waB - 10)
        py := Max(waT + 10, my - h - 18)

    if (IsObject(TR_Gui) && TR_Hwnd && DllCall("IsWindow", "Ptr", TR_Hwnd)) {
        TR_Gui.BackColor := isDark ? "1E2028" : "FFFFFF"
        try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)
        if (IsObject(TR_WV))
            TR_WV.SetVisible(true)
        TR_Gui.Show("x" . px . " y" . py . " w" . w . " h" . h)
        WinActivate("ahk_id " . TR_Hwnd)
        TR_IsVisible := true
        SetTimer(CheckTranslatePopupFocus, 90)
        if (TR_WebReady)
            RunQuickTranslateAndPush()
        return
    }

    TR_WebReady := false
    g := Gui("+AlwaysOnTop -Caption +ToolWindow", L("QT_TransTitle"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    g.OnEvent("Close", (*) => HideQuickTranslatePopup())
    g.OnEvent("Escape", (*) => HideQuickTranslatePopup())
    TR_Gui := g
    TR_Hwnd := g.Hwnd

    host := g.AddText("x0 y0 w" . w . " h" . h . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")
    g.Show("x" . px . " y" . py . " w" . w . " h" . h)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    TR_IsVisible := true
    try {
        TR_WV := WebView2Host(host, "", OnTranslateWebReady, bgArgb)
        TR_WV.OnMessage := OnTranslateWebMessage
    }
    SetTimer(CheckTranslatePopupFocus, 90)
}

OnTranslateWebReady(wv) {
    wv.NavigateToString(GetTranslatePopupHtml())
}

OnTranslateWebMessage(jsonStr) {
    global TR_WebReady, TR_TargetLang, TR_SourceText
    action := JsonGetStr(jsonStr, "action")
    switch action {
        case "ready":
            TR_WebReady := true
            RunQuickTranslateAndPush()
        case "swapLang":
            TR_TargetLang := (TR_TargetLang = "vi") ? "en" : "vi"
            RunQuickTranslateAndPush()
        case "copyTrans":
            txt := JsonGetStr(jsonStr, "text")
            txt := StrReplace(txt, '\"', '"')
            txt := StrReplace(txt, "\\", "\")
            txt := SN_UnescapeJsonStr(txt)
            if (txt != "")
                A_Clipboard := txt
        case "openWeb":
            q := QT_UrlEncode(TR_SourceText)
            try Run("https://translate.google.com/?sl=auto&tl=" . TR_TargetLang . "&text=" . q . "&op=translate")
            HideQuickTranslatePopup()
        case "close":
            HideQuickTranslatePopup()
    }
}

RunQuickTranslateAndPush() {
    global TR_WV, TR_WebReady, TR_SourceText, TR_TargetLang, TR_IsDark
    if (!TR_WebReady || !IsObject(TR_WV))
        return

    loadingPayload := '{"type":"trans"'
        . ',"dark":' . (TR_IsDark ? "true" : "false")
        . ',"title":"' . EscapeJsonStr(L("QT_TransTitle")) . '"'
        . ',"tl":"' . EscapeJsonStr(TR_TargetLang) . '"'
        . ',"source":"' . EscapeJsonStr(TR_SourceText) . '"'
        . ',"translated":"' . EscapeJsonStr(L("QT_TransLoading")) . '"'
        . ',"loading":true'
        . ',"openWebLabel":"' . EscapeJsonStr(L("QT_TransOpenWeb")) . '"'
        . ',"copiedLabel":"' . EscapeJsonStr(L("QT_TransCopied")) . '"'
        . '}'
    TR_WV.PostWebMessageAsJson(loadingPayload)

    res := FetchGoogleTranslate(TR_SourceText, TR_TargetLang)
    resPayload := '{"type":"trans"'
        . ',"dark":' . (TR_IsDark ? "true" : "false")
        . ',"title":"' . EscapeJsonStr(L("QT_TransTitle")) . '"'
        . ',"tl":"' . EscapeJsonStr(TR_TargetLang) . '"'
        . ',"source":"' . EscapeJsonStr(TR_SourceText) . '"'
        . ',"translated":"' . EscapeJsonStr(res.ok ? res.text : L("QT_TransError")) . '"'
        . ',"loading":false'
        . ',"error":' . (res.ok ? "false" : "true")
        . ',"openWebLabel":"' . EscapeJsonStr(L("QT_TransOpenWeb")) . '"'
        . ',"copiedLabel":"' . EscapeJsonStr(L("QT_TransCopied")) . '"'
        . '}'
    TR_WV.PostWebMessageAsJson(resPayload)
}

FetchGoogleTranslate(srcText, targetLang) {
    url := "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=" . targetLang . "&dt=t&q=" . QT_UrlEncode(srcText)
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.Open("GET", url, false)
        req.SetTimeouts(4000, 4000, 4000, 6000)
        req.SetRequestHeader("User-Agent", "Mozilla/5.0")
        req.Send()
        if (req.Status != 200)
            return { ok: false, text: "" }

        stream := ComObject("ADODB.Stream")
        stream.Type := 1
        stream.Open()
        stream.Write(req.ResponseBody)
        stream.Position := 0
        stream.Type := 2
        stream.Charset := "utf-8"
        rawJson := stream.ReadText()
        stream.Close()

        parsed := QT_ParseTranslateResponse(rawJson)
        if (parsed != "")
            return { ok: true, text: parsed }
    }
    return { ok: false, text: "" }
}

QT_ParseTranslateResponse(rawJson) {
    out := ""
    depth := 0
    inStr := false
    esc := false
    gotFirstInPair := false
    curSeg := ""
    readingFirst := false
    len := StrLen(rawJson)
    i := 1
    while (i <= len) {
        ch := SubStr(rawJson, i, 1)
        if (inStr) {
            if (esc) {
                switch ch {
                    case "n": curSeg .= "`n"
                    case "r": curSeg .= "`r"
                    case "t": curSeg .= "`t"
                    case '"': curSeg .= '"'
                    case "\": curSeg .= "\"
                    case "/": curSeg .= "/"
                    case "u":
                        hex := SubStr(rawJson, i + 1, 4)
                        if (StrLen(hex) = 4 && RegExMatch(hex, "i)^[0-9a-f]{4}$")) {
                            curSeg .= Chr(Integer("0x" . hex))
                            i += 4
                        }
                    default: curSeg .= ch
                }
                esc := false
            } else if (ch = "\") {
                esc := true
            } else if (ch = '"') {
                inStr := false
                if (readingFirst) {
                    out .= curSeg
                    readingFirst := false
                    gotFirstInPair := true
                }
            } else if (readingFirst) {
                curSeg .= ch
            }
        } else {
            if (ch = "[") {
                depth += 1
                if (depth = 3)
                    gotFirstInPair := false
            } else if (ch = "]") {
                if (depth = 2)
                    break
                depth -= 1
            } else if (ch = '"') {
                inStr := true
                if (depth = 3 && !gotFirstInPair) {
                    readingFirst := true
                    curSeg := ""
                }
            }
        }
        i += 1
    }
    return out
}

CheckTranslatePopupFocus() {
    global TR_IsVisible, TR_Hwnd
    if (!TR_IsVisible || !TR_Hwnd) {
        SetTimer(CheckTranslatePopupFocus, 0)
        return
    }
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg != TR_Hwnd && !DllCall("IsChild", "Ptr", TR_Hwnd, "Ptr", fg))
        HideQuickTranslatePopup()
}

HideQuickTranslatePopup(*) {
    global TR_Gui, TR_WV, TR_IsVisible
    SetTimer(CheckTranslatePopupFocus, 0)
    if (IsObject(TR_WV))
        TR_WV.SetVisible(false)
    if (IsObject(TR_Gui))
        TR_Gui.Hide()
    TR_IsVisible := false
}

GetTranslatePopupHtml() {
    return '
(
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<style>
:root {
  --bg: #ffffff;
  --card: #f8fafc;
  --border: #e2e8f0;
  --text: #0f172a;
  --muted: #64748b;
  --accent: #2563eb;
  --accent-bg: rgba(37, 99, 235, 0.10);
  --hover: rgba(15, 23, 42, 0.08);
  --danger: #ef4444;
}
[data-theme="dark"] {
  --bg: #1e2028;
  --card: #252834;
  --border: #333846;
  --text: #f1f5f9;
  --muted: #94a3b8;
  --accent: #38bdf8;
  --accent-bg: rgba(56, 189, 248, 0.14);
  --hover: rgba(255, 255, 255, 0.09);
  --danger: #f87171;
}
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
  height: 100%;
  background: var(--bg);
  color: var(--text);
  font-family: "Segoe UI", system-ui, sans-serif;
  overflow: hidden;
}
.wrap {
  height: 100%;
  display: flex;
  flex-direction: column;
  padding: 10px 12px;
  gap: 8px;
}
.hdr {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  flex-shrink: 0;
}
.hdr-left {
  display: flex;
  align-items: center;
  gap: 7px;
  font-size: 12px;
  font-weight: 600;
}
.lang-btn {
  border: 1px solid var(--border);
  background: var(--accent-bg);
  color: var(--accent);
  font-family: inherit;
  font-size: 11px;
  font-weight: 600;
  padding: 2px 8px;
  border-radius: 999px;
  cursor: pointer;
}
.lang-btn:hover { opacity: 0.88; }
.hdr-actions {
  display: flex;
  align-items: center;
  gap: 4px;
}
.icon-btn {
  border: none;
  background: transparent;
  color: var(--muted);
  height: 24px;
  padding: 0 7px;
  border-radius: 6px;
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-family: inherit;
  font-size: 11px;
  cursor: pointer;
}
.icon-btn:hover { background: var(--hover); color: var(--text); }
.icon-btn svg { width: 13px; height: 13px; }
.box {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 8px;
  padding: 8px 10px;
  font-size: 12px;
  line-height: 1.45;
  overflow-y: auto;
  word-break: break-word;
  white-space: pre-wrap;
}
.src-box {
  max-height: 58px;
  color: var(--muted);
  flex-shrink: 0;
}
.dst-box {
  flex: 1;
  min-height: 0;
  color: var(--text);
  font-size: 13px;
}
.dst-box.loading { color: var(--muted); font-style: italic; }
.dst-box.error { color: var(--danger); }
</style>
</head>
<body>
<div class="wrap">
  <div class="hdr">
    <div class="hdr-left">
      <span id="lblTitle">Translate</span>
      <button type="button" class="lang-btn" id="btnLang">AUTO → VI</button>
    </div>
    <div class="hdr-actions">
      <button type="button" class="icon-btn" id="btnCopy">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>
        <span id="lblCopy"></span>
      </button>
      <button type="button" class="icon-btn" id="btnWeb">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/></svg>
        <span id="lblWeb">Web</span>
      </button>
      <button type="button" class="icon-btn" id="btnClose">&times;</button>
    </div>
  </div>
  <div class="box src-box" id="srcBox"></div>
  <div class="box dst-box" id="dstBox"></div>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const lblTitle = document.getElementById("lblTitle");
const btnLang = document.getElementById("btnLang");
const btnCopy = document.getElementById("btnCopy");
const lblCopy = document.getElementById("lblCopy");
const btnWeb = document.getElementById("btnWeb");
const lblWeb = document.getElementById("lblWeb");
const btnClose = document.getElementById("btnClose");
const srcBox = document.getElementById("srcBox");
const dstBox = document.getElementById("dstBox");

let curTranslated = "";
let copiedLabel = "Copied";

btnLang.addEventListener("click", () => post({ action: "swapLang" }));
btnWeb.addEventListener("click", () => post({ action: "openWeb" }));
btnClose.addEventListener("click", () => post({ action: "close" }));
btnCopy.addEventListener("click", () => {
  if (!curTranslated) return;
  post({ action: "copyTrans", text: curTranslated });
  lblCopy.textContent = copiedLabel;
  setTimeout(() => { lblCopy.textContent = ""; }, 1200);
});
document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") post({ action: "close" });
});

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg || msg.type !== "trans") return;
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  lblTitle.textContent = msg.title || "Translate";
  btnLang.textContent = "AUTO → " + (msg.tl || "vi").toUpperCase();
  lblWeb.textContent = msg.openWebLabel || "Web";
  copiedLabel = msg.copiedLabel || "Copied";
  srcBox.textContent = msg.source || "";
  dstBox.textContent = msg.translated || "";
  dstBox.className = "box dst-box" + (msg.loading ? " loading" : (msg.error ? " error" : ""));
  curTranslated = (!msg.loading && !msg.error) ? (msg.translated || "") : "";
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}

; ========================================================
; GHI CHÚ NỔI HIỆN ĐẠI (WEBVIEW2 STICKY NOTE)
; ========================================================
GetStickyNoteDataDir() {
    dir := A_AppData . "\GestureMouse"
    if (!DirExist(dir))
        try DirCreate(dir)
    return dir
}

GetStickyNoteFilePath() {
    return GetStickyNoteDataDir() . "\stickynote.txt"
}

GetStickyNoteJsonPath() {
    return GetStickyNoteDataDir() . "\notes.json"
}

SN_UnescapeJsonStr(s) {
    s := StrReplace(s, "\r\n", "`r`n")
    s := StrReplace(s, "\n", "`n")
    s := StrReplace(s, "\r", "`r")
    s := StrReplace(s, "\t", "`t")
    return s
}

LoadStickyNoteDataJson() {
    jsonPath := GetStickyNoteJsonPath()
    if (FileExist(jsonPath)) {
        try {
            raw := Trim(FileRead(jsonPath, "UTF-8"), " `t`r`n")
            if (SubStr(raw, 1, 1) = "{")
                return raw
            if (SubStr(raw, 1, 1) = "[") {
                migrated := '{"notes":' . raw . ',"trash":[]}'
                SaveStickyNoteDataJson(migrated)
                return migrated
            }
        }
    }
    ; Tự động migrate từ stickynote.txt cũ nếu có
    txtPath := GetStickyNoteFilePath()
    if (FileExist(txtPath)) {
        try {
            oldTxt := FileRead(txtPath, "UTF-8")
            oldNorm := StrReplace(oldTxt, "`r`n", "`n")
            parts := StrSplit(oldNorm, "──────────")
            arrJson := "["
            first := true
            idx := 0
            for _, p in parts {
                trimmed := Trim(p, " `t`r`n")
                if (trimmed = "")
                    continue
                if (!first)
                    arrJson .= ","
                first := false
                arrJson .= '{"id":"n' . A_TickCount . '_' . idx . '","text":"' . EscapeJsonStr(trimmed) . '","color":' . Mod(idx, 4) . '}'
                idx += 1
            }
            arrJson .= "]"
            migrated := '{"notes":' . arrJson . ',"trash":[]}'
            SaveStickyNoteDataJson(migrated)
            return migrated
        }
    }
    return '{"notes":[],"trash":[]}'
}

SaveStickyNoteDataJson(jsonObjStr) {
    fp := GetStickyNoteJsonPath()
    try {
        if (FileExist(fp))
            FileDelete(fp)
        FileAppend(jsonObjStr, fp, "UTF-8")
    }
}

SN_ExtractNotesArrayFromData(dataJson) {
    if RegExMatch(dataJson, 's)"notes"\s*:\s*(\[.*?\])\s*,\s*"trash"\s*:', &m)
        return m[1]
    if RegExMatch(dataJson, 's)"notes"\s*:\s*(\[.*\])', &m)
        return m[1]
    return "[]"
}

LoadStickyNoteText() {
    dataJson := LoadStickyNoteDataJson()
    notesArr := SN_ExtractNotesArrayFromData(dataJson)
    if (notesArr = "[]")
        return ""
    out := ""
    pos := 1
    while (pos := RegExMatch(notesArr, '"text"\s*:\s*"((?:[^"\\]|\\.)*)"', &m, pos)) {
        t := m[1]
        t := StrReplace(t, '\"', '"')
        t := StrReplace(t, "\\", "\")
        t := SN_UnescapeJsonStr(t)
        if (t != "")
            out .= (out != "" ? "`r`n──────────`r`n" : "") . t
        pos += StrLen(m[0])
    }
    return out
}

AppendToStickyNote(txt) {
    global SN_IsVisible, SN_WebReady, SN_WV, StickyNoteHotkey
    trimmed := Trim(txt, " `t`r`n")
    if (trimmed = "")
        return

    dataJson := Trim(LoadStickyNoteDataJson(), " `t`r`n")
    notesArr := SN_ExtractNotesArrayFromData(dataJson)
    trashArr := "[]"
    if RegExMatch(dataJson, 's)"trash"\s*:\s*(\[.*\])\s*\}$', &tm)
        trashArr := tm[1]

    colorIdx := 0
    if RegExMatch(notesArr, '"color"\s*:\s*(\d+)', &cm)
        colorIdx := Mod(Integer(cm[1]) + 1, 4)
    newItem := '{"id":"n' . A_TickCount . '","text":"' . EscapeJsonStr(trimmed) . '","color":' . colorIdx . '}'
    if (notesArr = "" || notesArr = "[]")
        updatedNotes := "[" . newItem . "]"
    else
        updatedNotes := "[" . newItem . "," . SubStr(notesArr, 2)

    SaveStickyNoteDataJson('{"notes":' . updatedNotes . ',"trash":' . trashArr . '}')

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

ShowStickyNote(noActivate := false) {
    global SN_Gui, SN_Hwnd, SN_HeaderBgCtrl, SN_TitleCtrl, SN_PinBtn, SN_ViewBtn, SN_TrashBtn, SN_CopyBtn, SN_CollapseBtn, SN_CloseBtn
    global SN_BodyHost, SN_WV, SN_WebReady, SN_IsVisible, SN_Pinned, SN_ViewMode, SN_TrashOpen, SN_Collapsed
    global SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH, SN_IsDark

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    SN_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    if (IsObject(SN_Gui) && SN_Hwnd && DllCall("IsWindow", "Ptr", SN_Hwnd)) {
        if (SN_Collapsed)
            ToggleStickyNoteCollapse()
        UpdateStickyNoteNativeTheme()
        if (IsObject(SN_WV))
            SN_WV.SetVisible(true)
        SN_Gui.Show(noActivate ? "NoActivate" : "")
        if (!noActivate)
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
    SN_TrashOpen := false
    g := Gui((SN_Pinned ? "+AlwaysOnTop " : "") . "-Caption +Resize +ToolWindow +MinSize300x34", L("SN_Title"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    SN_Gui := g
    SN_Hwnd := g.Hwnd

    hdrColor := isDark ? "252832" : "F1F5F9"
    txtColor := isDark ? "F1F5F9" : "0F172A"
    mutedColor := isDark ? "94A3B8" : "64748B"

    initW := Max(300, SN_LastWidth)
    initH := Max(160, SN_LastExpandedH)
    hdrH := 34

    ; Thanh tiêu đề native AHK (6 nút bên phải = 168px)
    g.SetFont("s9.5 w600 c" . txtColor, "Segoe UI")
    SN_TitleCtrl := g.AddText("x0 y0 w" . (initW - 168) . " h" . hdrH . " Left +0x0200 Background" . hdrColor, "   " . L("SN_ShortTitle"))

    g.SetFont("s9.5 c" . mutedColor, "Segoe MDL2 Assets")
    SN_PinBtn := g.AddText("x" . (initW - 168) . " y0 w28 h34 Center +0x0200 Background" . hdrColor, Chr(0xE718))
    SN_PinBtn.OnEvent("Click", ToggleStickyNotePin)
    SN_ViewBtn := g.AddText("x" . (initW - 140) . " y0 w28 h34 Center +0x0200 Background" . hdrColor, (SN_ViewMode = "card") ? Chr(0xE8FD) : Chr(0xF0E2))
    SN_ViewBtn.OnEvent("Click", ToggleStickyNoteView)
    SN_TrashBtn := g.AddText("x" . (initW - 112) . " y0 w28 h34 Center +0x0200 Background" . hdrColor, Chr(0xE74D))
    SN_TrashBtn.OnEvent("Click", ToggleStickyNoteTrash)
    SN_CopyBtn := g.AddText("x" . (initW - 84) . " y0 w28 h34 Center +0x0200 Background" . hdrColor, Chr(0xE8C8))
    SN_CopyBtn.OnEvent("Click", CopyAllStickyNotes)
    SN_CollapseBtn := g.AddText("x" . (initW - 56) . " y0 w28 h34 Center +0x0200 Background" . hdrColor, Chr(0xE70E))
    SN_CollapseBtn.OnEvent("Click", ToggleStickyNoteCollapse)
    SN_CloseBtn := g.AddText("x" . (initW - 28) . " y0 w28 h34 Center +0x0200 Background" . hdrColor, Chr(0xE8BB))
    SN_CloseBtn.OnEvent("Click", (*) => HideStickyNote())

    ; Host riêng cho WebView2 ở bên dưới header (y = 34)
    SN_BodyHost := g.AddText("x0 y34 w" . initW . " h" . Max(40, initH - hdrH) . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")

    g.OnEvent("Size", OnStickyNoteSize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    if (SN_LastX >= waL && SN_LastX <= waR - 80 && SN_LastY >= waT && SN_LastY <= waB - 60) {
        px := SN_LastX
        py := SN_LastY
    } else {
        px := waL + ((waR - waL - initW) // 2)
        py := waT + ((waB - waT - initH) // 2)
    }
    g.Show((noActivate ? "NoActivate " : "") . "x" . px . " y" . py . " w" . initW . " h" . initH)

    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    SN_IsVisible := true
    UpdateStickyNotePinVisual()
    UpdateStickyNoteViewVisual()
    UpdateStickyNoteTrashVisual()
    OnMessage(0x0084, OnSNHitTest)
    OnMessage(0x00A3, OnSNHeaderDblClick)
    try {
        SN_WV := WebView2Host(SN_BodyHost, "", OnStickyNoteWebReady, bgArgb)
        SN_WV.OnMessage := OnStickyNoteWebMessage
    }
    SetTimer(CheckStickyNoteFocus, 90)
}

CaptureStickyNoteGeometry() {
    global SN_Hwnd, SN_Collapsed, SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH
    if (!SN_Hwnd || !DllCall("IsWindow", "Ptr", SN_Hwnd))
        return
    rc := Buffer(16, 0)
    if (DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr)) {
        wl := NumGet(rc, 0, "Int"), wt := NumGet(rc, 4, "Int")
        wr := NumGet(rc, 8, "Int"), wb := NumGet(rc, 12, "Int")
        SN_LastX := wl
        SN_LastY := wt
        if (wr - wl >= 260)
            SN_LastWidth := wr - wl
        if (!SN_Collapsed && (wb - wt >= 120))
            SN_LastExpandedH := wb - wt
    }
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
    ; Vùng header (trừ 6 nút bên phải = 168px) -> HTCAPTION (2)
    if (ly <= 34 && lx < w - 168)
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
    global SN_Gui, SN_Hwnd, SN_HeaderBgCtrl, SN_TitleCtrl, SN_ViewBtn, SN_TrashBtn, SN_CopyBtn, SN_CollapseBtn, SN_CloseBtn, SN_BodyHost, SN_IsDark
    if (!IsObject(SN_Gui) || !SN_Hwnd)
        return
    isDark := SN_IsDark
    hdrColor := isDark ? "252832" : "F1F5F9"
    bodyColor := isDark ? "1E2028" : "FFFFFF"
    txtColor := isDark ? "F1F5F9" : "0F172A"
    mutedColor := isDark ? "94A3B8" : "64748B"

    SN_Gui.BackColor := bodyColor
    try SN_TitleCtrl.Opt("Background" . hdrColor . " c" . txtColor)
    try SN_ViewBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_TrashBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_CopyBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_CollapseBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_CloseBtn.Opt("Background" . hdrColor . " c" . mutedColor)
    try SN_BodyHost.Opt("Background" . bodyColor)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)
    UpdateStickyNotePinVisual()
    UpdateStickyNoteViewVisual()
    UpdateStickyNoteTrashVisual()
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

UpdateStickyNoteViewVisual() {
    global SN_ViewBtn, SN_ViewMode, SN_IsDark
    if (!IsObject(SN_ViewBtn))
        return
    hdrColor := SN_IsDark ? "252832" : "F1F5F9"
    mutedColor := SN_IsDark ? "94A3B8" : "64748B"
    isCard := (SN_ViewMode = "card")
    vBg := isCard ? (SN_IsDark ? "1E3A5F" : "DBEAFE") : hdrColor
    vCol := isCard ? (SN_IsDark ? "38BDF8" : "2563EB") : mutedColor
    try {
        SN_ViewBtn.Opt("Background" . vBg . " c" . vCol)
        SN_ViewBtn.Text := isCard ? Chr(0xE8FD) : Chr(0xF0E2)
        SN_ViewBtn.Redraw()
    }
}

UpdateStickyNoteTrashVisual() {
    global SN_TrashBtn, SN_TrashOpen, SN_IsDark
    if (!IsObject(SN_TrashBtn))
        return
    hdrColor := SN_IsDark ? "252832" : "F1F5F9"
    mutedColor := SN_IsDark ? "94A3B8" : "64748B"
    tBg := SN_TrashOpen ? (SN_IsDark ? "451A1A" : "FEE2E2") : hdrColor
    tCol := SN_TrashOpen ? (SN_IsDark ? "F87171" : "DC2626") : mutedColor
    try {
        SN_TrashBtn.Opt("Background" . tBg . " c" . tCol)
        SN_TrashBtn.Redraw()
    }
}

ToggleStickyNotePin(*) {
    global SN_Gui, SN_Pinned
    SN_Pinned := !SN_Pinned
    if (IsObject(SN_Gui))
        SN_Gui.Opt(SN_Pinned ? "+AlwaysOnTop" : "-AlwaysOnTop")
    UpdateStickyNotePinVisual()
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
}

ToggleStickyNoteView(*) {
    global SN_ViewMode, SN_Hwnd, SN_LastWidth, SN_TrashOpen
    SN_TrashOpen := false
    UpdateStickyNoteTrashVisual()
    SN_ViewMode := (SN_ViewMode = "card") ? "list" : "card"
    UpdateStickyNoteViewVisual()
    if (SN_ViewMode = "card" && SN_LastWidth < 440 && SN_Hwnd) {
        rc := Buffer(16, 0)
        if (DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr)) {
            ch := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
            SN_LastWidth := 460
            DllCall("SetWindowPos", "Ptr", SN_Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", 460, "Int", ch, "UInt", 0x0016)
        }
    }
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    PushStickyNoteState()
}

ToggleStickyNoteTrash(*) {
    global SN_TrashOpen
    SN_TrashOpen := !SN_TrashOpen
    UpdateStickyNoteTrashVisual()
    PushStickyNoteState()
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
            SN_LastExpandedH := Max(160, ch)
        newH := SN_Collapsed ? 34 : Max(160, SN_LastExpandedH)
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
    global SN_Hwnd, SN_Collapsed, SN_LastExpandedH, SN_WebReady, SN_TrashOpen

    action := JsonGetStr(jsonStr, "action")
    switch action {
        case "ready":
            SN_WebReady := true
            PushStickyNoteState()
        case "saveData":
            dj := JsonGetStr(jsonStr, "dataJson")
            dj := StrReplace(dj, '\"', '"')
            dj := StrReplace(dj, "\\", "\")
            dj := SN_UnescapeJsonStr(dj)
            dj := Trim(dj, " `t`r`n")
            if (SubStr(dj, 1, 1) = "{")
                SaveStickyNoteDataJson(dj)
        case "closeTrash":
            SN_TrashOpen := false
            UpdateStickyNoteTrashVisual()
        case "copyItem":
            txt := JsonGetStr(jsonStr, "text")
            txt := StrReplace(txt, '\"', '"')
            txt := StrReplace(txt, "\\", "\")
            txt := SN_UnescapeJsonStr(txt)
            if (txt != "")
                A_Clipboard := txt
        case "openUrl":
            u := JsonGetStr(jsonStr, "url")
            if (u != "")
                try Run(u)
        case "autoHeight":
            if (SN_Collapsed || !SN_Hwnd)
                return
            targetH := Clamp(JsonGetInt(jsonStr, "height", 220), 160, 480)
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
    global SN_WV, SN_WebReady, SN_ViewMode, SN_TrashOpen
    if (!SN_WebReady || !IsObject(SN_WV))
        return
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    dataJson := LoadStickyNoteDataJson()
    payload := '{"type":"state"'
        . ',"dark":' . (isDark ? "true" : "false")
        . ',"viewMode":"' . EscapeJsonStr(SN_ViewMode) . '"'
        . ',"trashMode":' . (SN_TrashOpen ? "true" : "false")
        . ',"placeholder":"' . EscapeJsonStr(L("SN_Placeholder")) . '"'
        . ',"searchPlaceholder":"' . EscapeJsonStr(L("SN_SearchPlaceholder")) . '"'
        . ',"cardCopy":"' . EscapeJsonStr(L("SN_CardCopy")) . '"'
        . ',"cardDelete":"' . EscapeJsonStr(L("SN_CardDelete")) . '"'
        . ',"deletedToast":"' . EscapeJsonStr(L("SN_DeletedToast")) . '"'
        . ',"undoLabel":"' . EscapeJsonStr(L("SN_Undo")) . '"'
        . ',"emptySearch":"' . EscapeJsonStr(L("SN_EmptySearch")) . '"'
        . ',"trashTitle":"' . EscapeJsonStr(L("SN_TrashTitle")) . '"'
        . ',"trashEmpty":"' . EscapeJsonStr(L("SN_TrashEmpty")) . '"'
        . ',"trashRestore":"' . EscapeJsonStr(L("SN_TrashRestore")) . '"'
        . ',"trashDeletePerm":"' . EscapeJsonStr(L("SN_TrashDeletePerm")) . '"'
        . ',"trashClearAll":"' . EscapeJsonStr(L("SN_TrashClearAll")) . '"'
        . ',"trashBack":"' . EscapeJsonStr(L("SN_TrashBack")) . '"'
        . ',"data":' . dataJson
        . '}'
    SN_WV.PostWebMessageAsJson(payload)
}

OnStickyNoteSize(guiObj, minMax, width, height) {
    global SN_TitleCtrl, SN_PinBtn, SN_ViewBtn, SN_TrashBtn, SN_CopyBtn, SN_CollapseBtn, SN_CloseBtn, SN_BodyHost, SN_WV, SN_LastWidth, SN_Collapsed
    if (minMax = -1)
        return
    if (width > 100)
        SN_LastWidth := width
    if (IsObject(SN_TitleCtrl)) {
        SN_TitleCtrl.Move(0, 0, Max(1, width - 168), 34)
        SN_TitleCtrl.Redraw()
    }
    if (IsObject(SN_PinBtn)) {
        SN_PinBtn.Move(width - 168, 0, 28, 34)
        SN_PinBtn.Redraw()
    }
    if (IsObject(SN_ViewBtn)) {
        SN_ViewBtn.Move(width - 140, 0, 28, 34)
        SN_ViewBtn.Redraw()
    }
    if (IsObject(SN_TrashBtn)) {
        SN_TrashBtn.Move(width - 112, 0, 28, 34)
        SN_TrashBtn.Redraw()
    }
    if (IsObject(SN_CopyBtn)) {
        SN_CopyBtn.Move(width - 84, 0, 28, 34)
        SN_CopyBtn.Redraw()
    }
    if (IsObject(SN_CollapseBtn)) {
        SN_CollapseBtn.Move(width - 56, 0, 28, 34)
        SN_CollapseBtn.Redraw()
    }
    if (IsObject(SN_CloseBtn)) {
        SN_CloseBtn.Move(width - 28, 0, 28, 34)
        SN_CloseBtn.Redraw()
    }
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
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    OnMessage(0x0084, OnSNHitTest, 0)
    OnMessage(0x00A3, OnSNHeaderDblClick, 0)
    if (IsObject(SN_WV))
        SN_WV.SetVisible(false)
    if (IsObject(SN_Gui))
        SN_Gui.Hide()
    SN_IsVisible := false
}

CleanupQuickTextTransform(*) {
    global SN_Gui, SN_WV, TR_Gui, TR_WV
    CloseQuickTextBar()
    SetTimer(CheckStickyNoteFocus, 0)
    SetTimer(CheckTranslatePopupFocus, 0)
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    if (IsObject(TR_WV)) {
        try TR_WV.Dispose()
        TR_WV := ""
    }
    if (IsObject(TR_Gui)) {
        try TR_Gui.Destroy()
        TR_Gui := ""
    }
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
  --composer-bg: #f8fafc;
  --border: #e2e8f0;
  --text: #0f172a;
  --muted: #64748b;
  --accent: #2563eb;
  --accent-bg: rgba(37, 99, 235, 0.10);
  --hover: rgba(15, 23, 42, 0.08);
  --danger: #ef4444;
  --danger-bg: rgba(239, 68, 68, 0.10);
  --scroll: rgba(100, 116, 139, 0.35);
}
[data-theme="dark"] {
  --bg: #1e2028;
  --menu-bg: #262934;
  --composer-bg: #252834;
  --border: #333846;
  --text: #f1f5f9;
  --muted: #94a3b8;
  --accent: #38bdf8;
  --accent-bg: rgba(56, 189, 248, 0.14);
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
.app {
  height: 100%;
  display: flex;
  flex-direction: column;
  padding: 8px 10px 10px 10px;
  gap: 7px;
  position: relative;
}
.search-bar {
  display: none;
  align-items: center;
  gap: 6px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  padding: 4px 8px;
  flex-shrink: 0;
}
.search-bar.open { display: flex; }
.search-bar svg { width: 13px; height: 13px; color: var(--muted); flex-shrink: 0; }
.search-input {
  flex: 1;
  border: none;
  outline: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
}
.search-input::placeholder { color: var(--muted); opacity: 0.75; }
.search-clear {
  border: none;
  background: transparent;
  color: var(--muted);
  cursor: pointer;
  font-size: 13px;
  line-height: 1;
  padding: 2px 4px;
  border-radius: 4px;
}
.search-clear:hover { background: var(--hover); color: var(--text); }

.composer {
  display: flex;
  align-items: flex-end;
  gap: 6px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 7px 8px 7px 10px;
  flex-shrink: 0;
  transition: border-color 0.15s ease;
}
.composer:focus-within { border-color: var(--accent); }
.composer-input {
  flex: 1;
  border: none;
  outline: none;
  resize: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.45;
  overflow: hidden;
}
.trash-bar {
  display: none;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 6px 10px;
  flex-shrink: 0;
  font-size: 12px;
  font-weight: 600;
}
.trash-bar.open { display: flex; }
.trash-bar-actions { display: flex; align-items: center; gap: 6px; }
.trash-pill-btn {
  border: none;
  background: var(--hover);
  color: var(--text);
  font-family: inherit;
  font-size: 11px;
  font-weight: 600;
  padding: 4px 8px;
  border-radius: 6px;
  cursor: pointer;
}
.trash-pill-btn:hover { opacity: 0.85; }
.trash-pill-btn.danger { background: var(--danger-bg); color: var(--danger); }
.trash-card-actions {
  display: flex;
  gap: 6px;
  margin-top: 7px;
}
.trash-card-btn {
  border: none;
  background: var(--accent-bg);
  color: var(--accent);
  font-family: inherit;
  font-size: 11px;
  font-weight: 600;
  padding: 3px 8px;
  border-radius: 5px;
  cursor: pointer;
}
.trash-card-btn.danger { background: var(--danger-bg); color: var(--danger); }
.trash-card-btn:hover { opacity: 0.86; }
.composer-input::placeholder { color: var(--muted); opacity: 0.72; }
.composer-add-btn {
  width: 24px;
  height: 24px;
  border: none;
  border-radius: 6px;
  background: var(--accent-bg);
  color: var(--accent);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  flex-shrink: 0;
  transition: opacity 0.12s ease, transform 0.1s ease;
}
.composer-add-btn:hover { opacity: 0.9; }
.composer-add-btn:active { transform: scale(0.94); }
.composer-add-btn svg { width: 14px; height: 14px; }

.notes-scroll {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding-right: 2px;
}
.notes-scroll::-webkit-scrollbar { width: 5px; }
.notes-scroll::-webkit-scrollbar-track { background: transparent; }
.notes-scroll::-webkit-scrollbar-thumb { background: var(--scroll); border-radius: 999px; }

.notes-wrap.list {
  display: flex;
  flex-direction: column;
  gap: 7px;
}
.notes-wrap.card {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(170px, 1fr));
  gap: 8px;
  align-items: start;
}

.note-card {
  position: relative;
  border-radius: 9px;
  padding: 8px 28px 8px 10px;
  border: 1px solid var(--border);
  flex-shrink: 0;
  min-height: 36px;
  cursor: text;
}
.notes-wrap.card .note-card {
  min-height: 68px;
}
.note-card.c0 { background: rgba(59, 130, 246, 0.08); border-color: rgba(59, 130, 246, 0.20); }
.note-card.c1 { background: rgba(16, 185, 129, 0.08); border-color: rgba(16, 185, 129, 0.20); }
.note-card.c2 { background: rgba(245, 158, 11, 0.08); border-color: rgba(245, 158, 11, 0.20); }
.note-card.c3 { background: rgba(168, 85, 247, 0.08); border-color: rgba(168, 85, 247, 0.20); }
[data-theme="dark"] .note-card.c0 { background: rgba(56, 189, 248, 0.11); border-color: rgba(56, 189, 248, 0.22); }
[data-theme="dark"] .note-card.c1 { background: rgba(52, 211, 153, 0.11); border-color: rgba(52, 211, 153, 0.22); }
[data-theme="dark"] .note-card.c2 { background: rgba(251, 191, 36, 0.11); border-color: rgba(251, 191, 36, 0.22); }
[data-theme="dark"] .note-card.c3 { background: rgba(192, 132, 252, 0.11); border-color: rgba(192, 132, 252, 0.22); }

.note-view {
  font-size: 12px;
  line-height: 1.48;
  word-break: break-word;
  white-space: pre-wrap;
}
.note-line {
  min-height: 17px;
}
.note-check-row {
  display: flex;
  align-items: flex-start;
  gap: 6px;
}
.note-check {
  margin-top: 3px;
  width: 13px;
  height: 13px;
  accent-color: var(--accent);
  cursor: pointer;
  flex-shrink: 0;
}
.note-check-text.done {
  text-decoration: line-through;
  opacity: 0.55;
}
.note-link {
  color: var(--accent);
  text-decoration: underline;
  cursor: pointer;
}
.note-link:hover { opacity: 0.82; }

.note-input {
  width: 100%;
  border: none;
  outline: none;
  resize: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.48;
  overflow: hidden;
  display: block;
}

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

.empty-state {
  text-align: center;
  color: var(--muted);
  font-size: 12px;
  padding: 18px 8px;
  opacity: 0.75;
}

.undo-toast {
  position: absolute;
  left: 12px;
  right: 12px;
  bottom: 10px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  padding: 7px 10px;
  display: none;
  align-items: center;
  justify-content: space-between;
  font-size: 12px;
  box-shadow: 0 8px 20px rgba(0, 0, 0, 0.20);
  z-index: 60;
}
.undo-toast.show { display: flex; }
.undo-btn {
  border: none;
  background: var(--accent-bg);
  color: var(--accent);
  font-family: inherit;
  font-size: 11.5px;
  font-weight: 600;
  padding: 3px 9px;
  border-radius: 6px;
  cursor: pointer;
}
.undo-btn:hover { opacity: 0.88; }
</style>
</head>
<body>
<div class="app">
  <div class="trash-bar" id="trashBar">
    <span id="trashTitle">Trash</span>
    <div class="trash-bar-actions">
      <button type="button" class="trash-pill-btn danger" id="btnTrashClear">Empty</button>
      <button type="button" class="trash-pill-btn" id="btnTrashBack">Back</button>
    </div>
  </div>
  <div class="search-bar" id="searchBar">
    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>
    <input type="text" class="search-input" id="searchInput" />
    <button type="button" class="search-clear" id="searchClear">&times;</button>
  </div>
  <div class="composer" id="composerBox">
    <textarea class="composer-input" id="composerInput" rows="1" spellcheck="false"></textarea>
    <button type="button" class="composer-add-btn" id="composerAddBtn" title="Enter">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>
    </button>
  </div>
  <div class="notes-scroll" id="notesScroll">
    <div class="notes-wrap list" id="notesWrap"></div>
  </div>
  <div class="undo-toast" id="undoToast">
    <span id="undoMsg">Note deleted</span>
    <button type="button" class="undo-btn" id="undoBtn">Undo</button>
  </div>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const trashBar = document.getElementById("trashBar");
const trashTitle = document.getElementById("trashTitle");
const btnTrashClear = document.getElementById("btnTrashClear");
const btnTrashBack = document.getElementById("btnTrashBack");
const searchBar = document.getElementById("searchBar");
const searchInput = document.getElementById("searchInput");
const searchClear = document.getElementById("searchClear");
const composerBox = document.getElementById("composerBox");
const composerInput = document.getElementById("composerInput");
const composerAddBtn = document.getElementById("composerAddBtn");
const notesScroll = document.getElementById("notesScroll");
const notesWrap = document.getElementById("notesWrap");
const undoToast = document.getElementById("undoToast");
const undoMsg = document.getElementById("undoMsg");
const undoBtn = document.getElementById("undoBtn");

const BATCH_SIZE = 40;
let notes = [];
let trash = [];
let viewMode = "list";
let trashMode = false;
let searchQuery = "";
let labelCopy = "Copy";
let labelDelete = "Delete";
let labelDeletedToast = "Moved to Trash";
let labelUndo = "Undo";
let labelEmptySearch = "No matching notes";
let labelTrashEmpty = "Trash is empty";
let labelTrashRestore = "Restore";
let labelTrashDeletePerm = "Delete permanently";
let openMenuEl = null;
let saveTimer = null;
let undoTimer = null;
let lastDeleted = null;
let lastSerialized = "";
let currentFiltered = [];
let renderedCount = 0;

function closeCardMenu() {
  if (openMenuEl) {
    openMenuEl.remove();
    openMenuEl = null;
  }
  notesWrap.querySelectorAll(".card-more-btn.open").forEach(b => b.classList.remove("open"));
}

document.addEventListener("click", (e) => {
  if (!e.target.closest(".card-menu") && !e.target.closest(".card-more-btn")) {
    closeCardMenu();
  }
});

function insertChecklistInTextarea(ta) {
  const start = ta.selectionStart ?? ta.value.length;
  const end = ta.selectionEnd ?? ta.value.length;
  const lineStart = ta.value.lastIndexOf("\n", Math.max(0, start - 1)) + 1;
  const beforeLine = ta.value.slice(0, lineStart);
  const afterLine = ta.value.slice(lineStart);
  if (/^\s*(?:-\s*)?\[[ xX]\]\s/.test(afterLine)) return;
  ta.value = beforeLine + "- [ ] " + afterLine;
  const newPos = start + 6;
  ta.selectionStart = ta.selectionEnd = newPos;
  ta.dispatchEvent(new Event("input", { bubbles: true }));
}

document.addEventListener("keydown", (e) => {
  const mod = e.ctrlKey || e.metaKey;
  if (mod && !e.shiftKey && e.key.toLowerCase() === "f") {
    e.preventDefault();
    if (trashMode) {
      trashMode = false;
      post({ action: "closeTrash" });
      syncModeVisibility();
      renderNotes();
    }
    searchBar.classList.add("open");
    searchInput.focus();
    searchInput.select();
  } else if (mod && !e.shiftKey && e.key.toLowerCase() === "n") {
    e.preventDefault();
    if (trashMode) {
      trashMode = false;
      post({ action: "closeTrash" });
      syncModeVisibility();
      renderNotes();
    }
    composerInput.focus();
  } else if (mod && e.shiftKey && e.key.toLowerCase() === "c") {
    const ae = document.activeElement;
    if (ae && ae.tagName === "TEXTAREA") {
      e.preventDefault();
      insertChecklistInTextarea(ae);
    }
  } else if (e.key === "Escape" && searchBar.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeSearch();
  }
});

function syncModeVisibility() {
  trashBar.classList.toggle("open", trashMode);
  composerBox.style.display = trashMode ? "none" : "flex";
  if (trashMode) {
    searchBar.classList.remove("open");
  }
}

btnTrashBack.addEventListener("click", () => {
  trashMode = false;
  post({ action: "closeTrash" });
  syncModeVisibility();
  renderNotes();
});

btnTrashClear.addEventListener("click", () => {
  if (trash.length === 0) return;
  trash = [];
  saveNow();
  renderNotes();
});

function closeSearch() {
  searchBar.classList.remove("open");
  searchInput.value = "";
  if (searchQuery !== "") {
    searchQuery = "";
    renderNotes();
  }
}

searchInput.addEventListener("input", () => {
  searchQuery = searchInput.value.trim().toLowerCase();
  renderNotes();
});
searchClear.addEventListener("click", closeSearch);

function resizeTextarea(ta) {
  ta.style.height = "1px";
  ta.style.height = ta.scrollHeight + "px";
}

composerInput.addEventListener("input", () => resizeTextarea(composerInput));
composerInput.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !e.shiftKey) {
    e.preventDefault();
    submitComposer();
  }
});
composerAddBtn.addEventListener("click", submitComposer);

function submitComposer() {
  const val = composerInput.value.trim();
  if (!val) return;
  const nextColor = notes.length > 0 ? ((Number(notes[0].color || 0) + 1) % 4) : 0;
  notes.unshift({ id: "n" + Date.now(), text: val, color: nextColor });
  composerInput.value = "";
  resizeTextarea(composerInput);
  saveNow();
  renderNotes();
  notesScroll.scrollTop = 0;
}

function saveNow() {
  clearTimeout(saveTimer);
  const cleanNotes = notes.filter(n => (n.text || "").trim() !== "");
  const cleanTrash = trash.filter(n => (n.text || "").trim() !== "").slice(0, 50);
  notes = cleanNotes;
  trash = cleanTrash;
  const jsonStr = JSON.stringify({ notes: cleanNotes, trash: cleanTrash });
  lastSerialized = jsonStr;
  post({ action: "saveData", dataJson: jsonStr });
}

function scheduleSave() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(saveNow, 220);
}

function showUndoToast(noteObj, origIdx) {
  lastDeleted = { note: noteObj, index: origIdx };
  undoMsg.textContent = labelDeletedToast;
  undoBtn.textContent = labelUndo;
  undoToast.classList.add("show");
  clearTimeout(undoTimer);
  undoTimer = setTimeout(() => {
    undoToast.classList.remove("show");
    lastDeleted = null;
  }, 4200);
}

undoBtn.addEventListener("click", () => {
  if (!lastDeleted) return;
  const tIdx = trash.findIndex(t => t.id === lastDeleted.note.id);
  if (tIdx !== -1) trash.splice(tIdx, 1);
  const idx = Math.min(lastDeleted.index, notes.length);
  notes.splice(idx, 0, lastDeleted.note);
  lastDeleted = null;
  clearTimeout(undoTimer);
  undoToast.classList.remove("show");
  saveNow();
  renderNotes();
});

function appendTextWithLinks(parent, text) {
  const urlRe = /(https?:\/\/[^\s<>"'\)]+)/gi;
  let lastIdx = 0;
  let m;
  while ((m = urlRe.exec(text)) !== null) {
    if (m.index > lastIdx) {
      parent.appendChild(document.createTextNode(text.slice(lastIdx, m.index)));
    }
    const a = document.createElement("a");
    a.className = "note-link";
    a.textContent = m[1];
    a.href = "#";
    a.addEventListener("click", (e) => {
      e.preventDefault();
      e.stopPropagation();
      post({ action: "openUrl", url: m[1] });
    });
    parent.appendChild(a);
    lastIdx = urlRe.lastIndex;
  }
  if (lastIdx < text.length) {
    parent.appendChild(document.createTextNode(text.slice(lastIdx)));
  }
}

function buildViewContent(note, viewEl, readOnly) {
  viewEl.innerHTML = "";
  const lines = (note.text || "").replace(/\r\n/g, "\n").split("\n");
  lines.forEach((line, lineIdx) => {
    const chkMatch = line.match(/^(\s*(?:-\s*)?)\[([ xX])\](.*)$/);
    if (chkMatch) {
      const row = document.createElement("div");
      row.className = "note-check-row";
      const cb = document.createElement("input");
      cb.type = "checkbox";
      cb.className = "note-check";
      cb.checked = chkMatch[2].toLowerCase() === "x";
      cb.disabled = !!readOnly;
      if (!readOnly) {
        cb.addEventListener("click", (e) => e.stopPropagation());
        cb.addEventListener("change", () => {
          lines[lineIdx] = chkMatch[1] + "[" + (cb.checked ? "x" : " ") + "]" + chkMatch[3];
          note.text = lines.join("\n");
          txtSpan.classList.toggle("done", cb.checked);
          saveNow();
        });
      }
      const txtSpan = document.createElement("span");
      txtSpan.className = "note-check-text" + (cb.checked ? " done" : "");
      appendTextWithLinks(txtSpan, chkMatch[3].replace(/^\s+/, ""));
      row.appendChild(cb);
      row.appendChild(txtSpan);
      viewEl.appendChild(row);
    } else {
      const div = document.createElement("div");
      div.className = "note-line";
      if (line === "") {
        div.innerHTML = "&nbsp;";
      } else {
        appendTextWithLinks(div, line);
      }
      viewEl.appendChild(div);
    }
  });
}

function createNoteCardElement(note, origIdx) {
  const card = document.createElement("div");
  card.className = "note-card c" + (Number(note.color ?? (origIdx % 4)) % 4);

  const viewEl = document.createElement("div");
  viewEl.className = "note-view";
  buildViewContent(note, viewEl, trashMode);

  if (trashMode) {
    card.style.cursor = "default";
    card.style.paddingRight = "10px";
    const acts = document.createElement("div");
    acts.className = "trash-card-actions";

    const btnRes = document.createElement("button");
    btnRes.type = "button";
    btnRes.className = "trash-card-btn";
    btnRes.textContent = labelTrashRestore;
    btnRes.addEventListener("click", () => {
      const item = trash.splice(origIdx, 1)[0];
      notes.unshift(item);
      saveNow();
      renderNotes();
    });

    const btnPerm = document.createElement("button");
    btnPerm.type = "button";
    btnPerm.className = "trash-card-btn danger";
    btnPerm.textContent = labelTrashDeletePerm;
    btnPerm.addEventListener("click", () => {
      trash.splice(origIdx, 1);
      saveNow();
      renderNotes();
    });

    acts.appendChild(btnRes);
    acts.appendChild(btnPerm);
    card.appendChild(viewEl);
    card.appendChild(acts);
    return card;
  }

  const enterEdit = () => {
    if (card.querySelector(".note-input")) return;
    viewEl.style.display = "none";
    const ta = document.createElement("textarea");
    ta.className = "note-input";
    ta.rows = 1;
    ta.spellcheck = false;
    ta.value = note.text || "";
    card.insertBefore(ta, viewEl);
    resizeTextarea(ta);
    ta.focus();
    ta.selectionStart = ta.selectionEnd = ta.value.length;

    ta.addEventListener("input", () => {
      note.text = ta.value;
      resizeTextarea(ta);
      scheduleSave();
    });
    const finishEdit = () => {
      if (!ta.parentNode) return;
      note.text = ta.value;
      ta.remove();
      if (note.text.trim() === "") {
        const curIdx = notes.indexOf(note);
        if (curIdx !== -1) notes.splice(curIdx, 1);
        saveNow();
        renderNotes();
        return;
      }
      buildViewContent(note, viewEl, false);
      viewEl.style.display = "";
      saveNow();
    };
    ta.addEventListener("blur", finishEdit);
    ta.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        e.stopPropagation();
        ta.blur();
      }
    });
  };

  card.addEventListener("click", (e) => {
    if (e.target.closest(".card-more-btn") || e.target.closest(".card-menu") || e.target.closest(".note-check") || e.target.closest(".note-link"))
      return;
    enterEdit();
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
      post({ action: "copyItem", text: note.text || "" });
      closeCardMenu();
    });

    const itemDel = document.createElement("button");
    itemDel.type = "button";
    itemDel.className = "card-menu-item danger";
    itemDel.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><polyline points=\"3 6 5 6 21 6\"/><path d=\"M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6\"/><path d=\"M10 11v6\"/><path d=\"M14 11v6\"/></svg><span></span>";
    itemDel.querySelector("span").textContent = labelDelete;
    itemDel.addEventListener("click", () => {
      closeCardMenu();
      const curIdx = notes.indexOf(note);
      if (curIdx === -1) return;
      const removed = notes.splice(curIdx, 1)[0];
      trash.unshift(removed);
      if (trash.length > 50) trash.length = 50;
      saveNow();
      renderNotes();
      showUndoToast(removed, curIdx);
    });

    menu.appendChild(itemCopy);
    menu.appendChild(itemDel);
    card.appendChild(menu);
    openMenuEl = menu;
  });

  card.appendChild(viewEl);
  card.appendChild(moreBtn);
  return card;
}

function renderNextBatch() {
  if (renderedCount >= currentFiltered.length) return;
  const end = Math.min(renderedCount + BATCH_SIZE, currentFiltered.length);
  const frag = document.createDocumentFragment();
  for (let i = renderedCount; i < end; i++) {
    const { note, origIdx } = currentFiltered[i];
    frag.appendChild(createNoteCardElement(note, origIdx));
  }
  notesWrap.appendChild(frag);
  renderedCount = end;
}

notesScroll.addEventListener("scroll", () => {
  if (renderedCount >= currentFiltered.length) return;
  if (notesScroll.scrollTop + notesScroll.clientHeight >= notesScroll.scrollHeight - 120) {
    renderNextBatch();
  }
});

function renderNotes() {
  closeCardMenu();
  notesWrap.className = "notes-wrap " + (!trashMode && viewMode === "card" ? "card" : "list");
  notesWrap.innerHTML = "";
  renderedCount = 0;

  if (trashMode) {
    currentFiltered = trash.map((n, i) => ({ note: n, origIdx: i }));
    if (currentFiltered.length === 0) {
      const empty = document.createElement("div");
      empty.className = "empty-state";
      empty.textContent = labelTrashEmpty;
      notesWrap.appendChild(empty);
      return;
    }
    renderNextBatch();
    return;
  }

  currentFiltered = notes
    .map((n, i) => ({ note: n, origIdx: i }))
    .filter(({ note }) => !searchQuery || (note.text || "").toLowerCase().includes(searchQuery));

  if (currentFiltered.length === 0 && searchQuery) {
    const empty = document.createElement("div");
    empty.className = "empty-state";
    empty.textContent = labelEmptySearch;
    notesWrap.appendChild(empty);
    return;
  }
  renderNextBatch();
}

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg || msg.type !== "state") return;
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  composerInput.placeholder = msg.placeholder || "";
  searchInput.placeholder = msg.searchPlaceholder || "Search...";
  labelCopy = msg.cardCopy || "Copy";
  labelDelete = msg.cardDelete || "Delete";
  labelDeletedToast = msg.deletedToast || "Moved to Trash";
  labelUndo = msg.undoLabel || "Undo";
  labelEmptySearch = msg.emptySearch || "No matching notes";
  trashTitle.textContent = msg.trashTitle || "Trash";
  labelTrashEmpty = msg.trashEmpty || "Trash is empty";
  labelTrashRestore = msg.trashRestore || "Restore";
  labelTrashDeletePerm = msg.trashDeletePerm || "Delete permanently";
  btnTrashClear.textContent = msg.trashClearAll || "Empty trash";
  btnTrashBack.textContent = msg.trashBack || "Back";
  viewMode = (msg.viewMode === "card") ? "card" : "list";
  trashMode = !!msg.trashMode;
  syncModeVisibility();

  const incomingData = msg.data || { notes: [], trash: [] };
  const incomingNotes = Array.isArray(incomingData.notes) ? incomingData.notes : [];
  const incomingTrash = Array.isArray(incomingData.trash) ? incomingData.trash : [];
  const incomingJson = JSON.stringify({ notes: incomingNotes, trash: incomingTrash });
  if (incomingJson !== lastSerialized) {
    lastSerialized = incomingJson;
    notes = incomingNotes;
    trash = incomingTrash;
  }
  renderNotes();
  resizeTextarea(composerInput);
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}
