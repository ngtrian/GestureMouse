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
global TR_BodyHost := ""
global TR_WV := ""
global TR_WebReady := false
global TR_IsVisible := false
global TR_SourceText := ""
global TR_SourceLang := "auto"
global TR_DetectedLang := ""
global TR_TargetLang := "vi"
global TR_AutoSaveLang := true
global TR_Pinned := false
global TR_UserResized := false
global TR_AutoSizing := false
global TR_LastW := 410
global TR_LastH := 230
global TR_IsDark := false

global SN_Gui := ""
global SN_Hwnd := 0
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
global SN_LastWidth := 640
global SN_LastExpandedH := 700
global SN_UserResized := false
global SN_AutoSizing := false
global SN_IsDark := false
global QT_CtxMenuOpen := false

InitQuickTextTransform() {
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey
    global QuickTextButtons, TR_SourceLang, TR_TargetLang, TR_AutoSaveLang, TR_LastW, TR_LastH
    global SN_Pinned, SN_ViewMode, SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH

    QuickTextEnabled := 1
    QuickTextHotkey := "^!q"
    StickyNoteHotkey := "^!n"
    QuickTextButtons := "upper,lower,title,sentence,noaccent,clean,search,translate,note,context"
    TR_SourceLang := "auto"
    TR_TargetLang := "vi"
    TR_AutoSaveLang := true
    TR_LastW := 410
    TR_LastH := 230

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
    try {
        vAs := RegRead(regKey, "QT_TransAutoSaveLang")
        if (vAs != "")
            TR_AutoSaveLang := vAs ? true : false
    }
    try {
        vSl := RegRead(regKey, "QT_TransSourceLang")
        if (vSl != "")
            TR_SourceLang := vSl
    }
    try {
        vTl := RegRead(regKey, "QT_TransTargetLang")
        if (vTl != "")
            TR_TargetLang := vTl
    }
    try {
        vTw := Integer(RegRead(regKey, "TR_W"))
        if (vTw >= 320)
            TR_LastW := vTw
    }
    try {
        vTh := Integer(RegRead(regKey, "TR_H"))
        if (vTh >= 180)
            TR_LastH := vTh
    }
    try SN_Pinned := RegRead(regKey, "SN_Pinned") ? true : false
    try {
        vVm := RegRead(regKey, "SN_ViewMode")
        if (vVm = "list" || vVm = "card")
            SN_ViewMode := vVm
    }
    try SN_LastX := Integer(RegRead(regKey, "SN_X"))
    try SN_LastY := Integer(RegRead(regKey, "SN_Y"))
    SN_LastWidth := 640
    SN_LastExpandedH := 700
    try {
        vSnW := Integer(RegRead(regKey, "SN_W"))
        if (vSnW >= 420 && vSnW <= 2400)
            SN_LastWidth := vSnW
    }
    try {
        vSnH := Integer(RegRead(regKey, "SN_H"))
        if (vSnH >= 320 && vSnH <= 2000)
            SN_LastExpandedH := vSnH
    }

    ApplyQuickTextHotkeys()
    OnExit(CleanupQuickTextTransform)

    if (QuickTextEnabled && SN_Pinned)
        SetTimer(() => ShowStickyNote(true), -450)
}

SaveTranslatePrefs() {
    global TR_SourceLang, TR_TargetLang, TR_AutoSaveLang, TR_LastW, TR_LastH
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(TR_AutoSaveLang ? 1 : 0, "REG_DWORD", regKey, "QT_TransAutoSaveLang")
    try RegWrite(TR_SourceLang, "REG_SZ", regKey, "QT_TransSourceLang")
    try RegWrite(TR_TargetLang, "REG_SZ", regKey, "QT_TransTargetLang")
    try RegWrite(TR_LastW, "REG_DWORD", regKey, "TR_W")
    try RegWrite(TR_LastH, "REG_DWORD", regKey, "TR_H")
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

SN_DecodeJsonString(rawEscaped) {
    out := ""
    len := StrLen(rawEscaped)
    i := 1
    while (i <= len) {
        ch := SubStr(rawEscaped, i, 1)
        if (ch = "\") {
            i += 1
            if (i > len)
                break
            nxt := SubStr(rawEscaped, i, 1)
            switch nxt {
                case '"': out .= '"'
                case "\": out .= "\"
                case "/": out .= "/"
                case "n": out .= "`n"
                case "r": out .= "`r"
                case "t": out .= "`t"
                case "b": out .= Chr(8)
                case "f": out .= Chr(12)
                case "u":
                    hex := SubStr(rawEscaped, i + 1, 4)
                    if (StrLen(hex) = 4 && RegExMatch(hex, "i)^[0-9a-f]{4}$")) {
                        out .= Chr(Integer("0x" . hex))
                        i += 4
                    }
                default: out .= nxt
            }
        } else {
            out .= ch
        }
        i += 1
    }
    return out
}

SN_ExtractRawJsonStr(json, key) {
    if RegExMatch(json, '"' . key . '"\s*:\s*"((?:[^"\\]|\\.)*)"', &m)
        return SN_DecodeJsonString(m[1])
    return ""
}

QT_UrlDecode(str) {
    bytes := []
    len := StrLen(str)
    i := 1
    while (i <= len) {
        ch := SubStr(str, i, 1)
        if (ch = "%" && i + 2 <= len) {
            hex := SubStr(str, i + 1, 2)
            if RegExMatch(hex, "i)^[0-9a-f]{2}$") {
                bytes.Push(Integer("0x" . hex))
                i += 3
                continue
            }
        } else if (ch = "+") {
            bytes.Push(0x20)
            i += 1
            continue
        }
        b := Buffer(4, 0)
        n := StrPut(ch, b, "UTF-8") - 1
        Loop n
            bytes.Push(NumGet(b, A_Index - 1, "UChar"))
        i += 1
    }
    if (bytes.Length = 0)
        return ""
    buf := Buffer(bytes.Length + 1, 0)
    for idx, val in bytes
        NumPut("UChar", val, buf, idx - 1)
    return StrGet(buf, bytes.Length, "UTF-8")
}

; ========================================================
; POPUP DỊCH NHANH MINI (WEBVIEW2 + GOOGLE TRANSLATE)
; ========================================================
TR_CalcInitialSize(srcText) {
    t := Trim(srcText, " `t`r`n")
    len := StrLen(t)
    hasNewline := InStr(t, "`n") > 0
    if (len <= 40 && !hasNewline)
        return { w: 560, h: 320 }
    if (len <= 180 && !hasNewline)
        return { w: 620, h: 360 }
    return { w: 680, h: 400 }
}

ShowWebCtxMenu(wv, kind, hasSel, hasVal, isQuickNote := false) {
    global QT_CtxMenuOpen
    if (!IsObject(wv))
        return
    m := Menu()
    if (kind = "input") {
        m.Add(L("SN_CtxCut"), (*) => PostWebCtxCmd(wv, "cut"))
        if (!hasSel)
            m.Disable(L("SN_CtxCut"))
        m.Add(L("SN_CtxCopy"), (*) => PostWebCtxCmd(wv, "copy"))
        if (!hasSel && !hasVal)
            m.Disable(L("SN_CtxCopy"))
        m.Add(L("SN_CtxPaste"), (*) => PostWebCtxPaste(wv))
        if (A_Clipboard = "")
            m.Disable(L("SN_CtxPaste"))
        m.Add()
        m.Add(L("SN_CtxSelectAll"), (*) => PostWebCtxCmd(wv, "selectAll"))
        if (!hasVal)
            m.Disable(L("SN_CtxSelectAll"))
    } else if (kind = "card" && isQuickNote) {
        if (hasSel)
            m.Add(L("SN_CtxCopy"), (*) => PostWebCtxCmd(wv, "copySel"))
        m.Add(L("SN_CtxEdit"), (*) => PostWebCtxCmd(wv, "cardEdit"))
        m.Add(L("SN_CardCopy"), (*) => PostWebCtxCmd(wv, "cardCopy"))
        m.Add()
        m.Add(L("SN_CardDelete"), (*) => PostWebCtxCmd(wv, "cardDelete"))
    } else {
        if (!hasSel && !hasVal)
            return
        m.Add(L("SN_CtxCopy"), (*) => PostWebCtxCmd(wv, "copySel"))
    }
    QT_CtxMenuOpen := true
    m.Show()
    QT_CtxMenuOpen := false
}

PostWebCtxCmd(wv, cmd) {
    if (IsObject(wv))
        try wv.PostWebMessageAsJson('{"type":"ctxCmd","cmd":"' . EscapeJsonStr(cmd) . '"}')
}

PostWebCtxPaste(wv) {
    if (!IsObject(wv))
        return
    clipTxt := ""
    try clipTxt := A_Clipboard
    try wv.PostWebMessageAsJson('{"type":"pasteText","text":"' . EscapeJsonStr(clipTxt) . '"}')
}

ShowQuickTranslatePopup(srcText) {
    global TR_Gui, TR_Hwnd, TR_BodyHost, TR_WV, TR_WebReady, TR_IsVisible
    global TR_SourceText, TR_TargetLang, TR_IsDark, TR_UserResized

    TR_SourceText := srcText
    if (TR_TargetLang = "")
        TR_TargetLang := "vi"
    TR_UserResized := false

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    TR_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    sz := TR_CalcInitialSize(srcText)
    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt.Ptr)
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    w := Min(sz.w, Max(520, waR - waL - 20))
    h := Min(sz.h, Max(300, waB - waT - 20))
    px := Min(Max(mx - (w // 2), waL + 10), waR - w - 10)
    py := my + 18
    if (py + h > waB - 10)
        py := Max(waT + 10, my - h - 18)

    if (IsObject(TR_Gui) && TR_Hwnd && DllCall("IsWindow", "Ptr", TR_Hwnd)) {
        TR_Gui.BackColor := isDark ? "1E2028" : "FFFFFF"
        try TR_BodyHost.Opt("Background" . (isDark ? "1E2028" : "FFFFFF"))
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
    g := Gui("+AlwaysOnTop -Caption +Resize +ToolWindow +MinSize520x300", L("QT_TransTitle"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    g.OnEvent("Size", OnTranslatePopupSize)
    g.OnEvent("Close", (*) => HideQuickTranslatePopup())
    g.OnEvent("Escape", (*) => HideQuickTranslatePopup())
    TR_Gui := g
    TR_Hwnd := g.Hwnd

    TR_BodyHost := g.AddText("x3 y3 w" . (w - 6) . " h" . (h - 6) . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")
    g.Show("x" . px . " y" . py . " w" . w . " h" . h)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    TR_IsVisible := true
    try {
        TR_WV := WebView2Host(TR_BodyHost, "", OnTranslateWebReady, bgArgb)
        TR_WV.OnMessage := OnTranslateWebMessage
    }
    SetTimer(CheckTranslatePopupFocus, 90)
}

OnTranslatePopupSize(guiObj, minMax, width, height) {
    global TR_BodyHost, TR_WV, TR_LastW, TR_LastH, TR_AutoSizing, TR_UserResized
    if (minMax = -1)
        return
    if (!TR_AutoSizing && (width >= 300 || height >= 140))
        TR_UserResized := true
    if (width >= 300)
        TR_LastW := width
    if (height >= 140)
        TR_LastH := height
    if (IsObject(TR_BodyHost)) {
        TR_BodyHost.Move(3, 3, Max(1, width - 6), Max(1, height - 6))
        if (IsObject(TR_WV))
            TR_WV.Resize()
    }
}

OnTranslateWebReady(wv) {
    wv.NavigateToString(GetTranslatePopupHtml())
}

OnTranslateWebMessage(jsonStr) {
    global TR_WebReady, TR_SourceLang, TR_DetectedLang, TR_TargetLang, TR_AutoSaveLang
    global TR_SourceText, TR_Hwnd, TR_Pinned, TR_UserResized, TR_AutoSizing
    action := SN_ExtractRawJsonStr(jsonStr, "action")
    switch action {
        case "ready":
            TR_WebReady := true
            RunQuickTranslateAndPush()
        case "setLang":
            sl := SN_ExtractRawJsonStr(jsonStr, "sl")
            tl := SN_ExtractRawJsonStr(jsonStr, "tl")
            if (sl != "")
                TR_SourceLang := sl
            if (tl != "")
                TR_TargetLang := tl
            if (TR_AutoSaveLang)
                SaveTranslatePrefs()
            RunQuickTranslateAndPush()
        case "swapLang":
            curSrc := (TR_SourceLang = "auto") ? (TR_DetectedLang != "" ? TR_DetectedLang : "en") : TR_SourceLang
            oldTarget := TR_TargetLang
            TR_SourceLang := oldTarget
            TR_TargetLang := curSrc
            curDstText := SN_ExtractRawJsonStr(jsonStr, "dstText")
            if (curDstText != "")
                TR_SourceText := curDstText
            if (TR_AutoSaveLang)
                SaveTranslatePrefs()
            RunQuickTranslateAndPush()
        case "retranslate":
            enc := SN_ExtractRawJsonStr(jsonStr, "textEnc")
            newTxt := (enc != "") ? QT_UrlDecode(enc) : SN_ExtractRawJsonStr(jsonStr, "text")
            if (Trim(newTxt, " `t`r`n") != "") {
                TR_SourceText := newTxt
                RunQuickTranslateAndPush(false, true)
            }
        case "toggleAutoSaveLang":
            TR_AutoSaveLang := !TR_AutoSaveLang
            SaveTranslatePrefs()
            RunQuickTranslateAndPush(true)
        case "saveDefaultLang":
            SaveTranslatePrefs()
            RunQuickTranslateAndPush(true)
        case "togglePin":
            TR_Pinned := !TR_Pinned
            RunQuickTranslateAndPush(true)
        case "requestPaste":
            PostWebCtxPaste(TR_WV)
        case "showCtxMenu":
            kind := SN_ExtractRawJsonStr(jsonStr, "kind")
            hasSel := JsonGetBool(jsonStr, "hasSel")
            hasVal := JsonGetBool(jsonStr, "hasVal")
            ShowWebCtxMenu(TR_WV, kind, hasSel, hasVal, false)
        case "autoHeight":
            if (TR_UserResized || !TR_Hwnd)
                return
            targetH := Round(Clamp(JsonGetInt(jsonStr, "height", 320), 320, 520) * (A_ScreenDPI / 96.0))
            rc := Buffer(16, 0)
            if (DllCall("GetWindowRect", "Ptr", TR_Hwnd, "Ptr", rc.Ptr)) {
                cw := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
                ch := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
                if (Abs(ch - targetH) > 4) {
                    TR_AutoSizing := true
                    DllCall("SetWindowPos", "Ptr", TR_Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", cw, "Int", targetH, "UInt", 0x0016)
                    TR_AutoSizing := false
                }
            }
        case "dragWindow":
            if (TR_Hwnd) {
                DllCall("ReleaseCapture")
                PostMessage(0x0112, 0xF012, 0, , "ahk_id " . TR_Hwnd)
            }
        case "copyTrans":
            txt := SN_ExtractRawJsonStr(jsonStr, "text")
            if (txt != "")
                A_Clipboard := txt
        case "openWeb":
            q := QT_UrlEncode(TR_SourceText)
            try Run("https://translate.google.com/?sl=" . TR_SourceLang . "&tl=" . TR_TargetLang . "&text=" . q . "&op=translate")
            HideQuickTranslatePopup()
        case "close":
            HideQuickTranslatePopup()
    }
}

RunQuickTranslateAndPush(pinOnly := false, skipSrcOverwrite := false) {
    global TR_WV, TR_WebReady, TR_SourceText, TR_SourceLang, TR_DetectedLang, TR_TargetLang, TR_AutoSaveLang, TR_Pinned, TR_IsDark
    static lastTranslated := "", lastOk := true
    if (!TR_WebReady || !IsObject(TR_WV))
        return

    buildPayload(transStr, isLoading, isErr) {
        return '{"type":"trans"'
            . ',"dark":' . (TR_IsDark ? "true" : "false")
            . ',"pinned":' . (TR_Pinned ? "true" : "false")
            . ',"autoSaveLang":' . (TR_AutoSaveLang ? "true" : "false")
            . ',"skipSrc":' . (skipSrcOverwrite ? "true" : "false")
            . ',"sl":"' . EscapeJsonStr(TR_SourceLang) . '"'
            . ',"detectedSl":"' . EscapeJsonStr(TR_DetectedLang) . '"'
            . ',"tl":"' . EscapeJsonStr(TR_TargetLang) . '"'
            . ',"source":"' . EscapeJsonStr(TR_SourceText) . '"'
            . ',"translated":"' . EscapeJsonStr(transStr) . '"'
            . ',"loading":' . (isLoading ? "true" : "false")
            . ',"error":' . (isErr ? "true" : "false")
            . ',"autoLabel":"' . EscapeJsonStr(L("QT_TransAuto")) . '"'
            . ',"swapTip":"' . EscapeJsonStr(L("QT_TransSwapTip")) . '"'
            . ',"pinTip":"' . EscapeJsonStr(L("QT_TransPinTip")) . '"'
            . ',"moreTip":"' . EscapeJsonStr(L("QT_TransMoreTip")) . '"'
            . ',"autoSaveLabel":"' . EscapeJsonStr(L("QT_TransAutoSaveLang")) . '"'
            . ',"saveNowLabel":"' . EscapeJsonStr(L("QT_TransSaveLangNow")) . '"'
            . ',"savedToastLabel":"' . EscapeJsonStr(L("QT_TransSavedLangToast")) . '"'
            . ',"openWebLabel":"' . EscapeJsonStr(L("QT_TransOpenWeb")) . '"'
            . ',"copiedLabel":"' . EscapeJsonStr(L("QT_TransCopied")) . '"'
            . ',"speakSrcLabel":"' . EscapeJsonStr(L("QT_TransSpeakSrc")) . '"'
            . ',"speakDstLabel":"' . EscapeJsonStr(L("QT_TransSpeakDst")) . '"'
            . ',"ctxCut":"' . EscapeJsonStr(L("SN_CtxCut")) . '"'
            . ',"ctxCopy":"' . EscapeJsonStr(L("SN_CtxCopy")) . '"'
            . ',"ctxPaste":"' . EscapeJsonStr(L("SN_CtxPaste")) . '"'
            . ',"ctxSelectAll":"' . EscapeJsonStr(L("SN_CtxSelectAll")) . '"'
            . '}'
    }

    if (pinOnly) {
        try TR_WV.PostWebMessageAsJson(buildPayload(lastOk ? lastTranslated : L("QT_TransError"), false, !lastOk))
        return
    }

    try TR_WV.PostWebMessageAsJson(buildPayload(L("QT_TransLoading"), true, false))

    res := FetchGoogleTranslate(TR_SourceText, TR_SourceLang, TR_TargetLang)
    if (res.ok && res.detectedSl != "")
        TR_DetectedLang := res.detectedSl
    lastTranslated := res.text
    lastOk := res.ok

    try TR_WV.PostWebMessageAsJson(buildPayload(res.ok ? res.text : L("QT_TransError"), false, !res.ok))
}

FetchGoogleTranslate(srcText, srcLang, targetLang) {
    url := "https://translate.googleapis.com/translate_a/single?client=gtx&sl=" . srcLang . "&tl=" . targetLang . "&dt=t&q=" . QT_UrlEncode(srcText)
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.Open("GET", url, false)
        req.SetTimeouts(4000, 4000, 4000, 6000)
        req.SetRequestHeader("User-Agent", "Mozilla/5.0")
        req.Send()
        if (req.Status != 200)
            return { ok: false, text: "", detectedSl: "" }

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
        if (parsed.text != "")
            return { ok: true, text: parsed.text, detectedSl: parsed.detectedSl }
    }
    return { ok: false, text: "", detectedSl: "" }
}

QT_ParseTranslateResponse(rawJson) {
    out := ""
    detectedSl := ""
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
                if (depth = 2) {
                    rest := SubStr(rawJson, i + 1, 64)
                    if RegExMatch(rest, ',\s*null\s*,\s*"([^"]+)"', &dm)
                        detectedSl := dm[1]
                    break
                }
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
    return { text: out, detectedSl: detectedSl }
}

CheckTranslatePopupFocus() {
    global TR_IsVisible, TR_Hwnd, TR_Pinned, QT_CtxMenuOpen
    if (!TR_IsVisible || !TR_Hwnd) {
        SetTimer(CheckTranslatePopupFocus, 0)
        return
    }
    if (TR_Pinned || QT_CtxMenuOpen)
        return
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg != TR_Hwnd && !DllCall("IsChild", "Ptr", TR_Hwnd, "Ptr", fg))
        HideQuickTranslatePopup()
}

HideQuickTranslatePopup(*) {
    global TR_Gui, TR_Hwnd, TR_WV, TR_IsVisible, TR_LastW, TR_LastH
    SetTimer(CheckTranslatePopupFocus, 0)
    if (TR_Hwnd && DllCall("IsWindow", "Ptr", TR_Hwnd)) {
        rc := Buffer(16, 0)
        if (DllCall("GetWindowRect", "Ptr", TR_Hwnd, "Ptr", rc.Ptr)) {
            w := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
            h := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
            if (w >= 300)
                TR_LastW := w
            if (h >= 180)
                TR_LastH := h
            SaveTranslatePrefs()
        }
    }
    if (IsObject(TR_WV)) {
        try TR_WV.PostWebMessageAsJson('{"type":"stopAudio"}')
        TR_WV.SetVisible(false)
    }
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
  padding: 8px 10px 10px 10px;
  gap: 7px;
}
.hdr {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 6px;
  flex-shrink: 0;
  cursor: move;
  user-select: none;
}
.hdr-left {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  font-weight: 600;
  flex: 1;
  min-width: 0;
  overflow: hidden;
}
.lang-sel {
  border: 1px solid var(--border);
  background: var(--card);
  color: var(--accent);
  font-family: inherit;
  font-size: 11px;
  font-weight: 600;
  padding: 2px 5px;
  border-radius: 7px;
  cursor: pointer;
  outline: none;
  max-width: 96px;
  min-width: 0;
  text-overflow: ellipsis;
}
.lang-sel option {
  background: var(--bg);
  color: var(--text);
}
.swap-btn {
  border: none;
  background: transparent;
  color: var(--muted);
  width: 22px;
  height: 22px;
  border-radius: 6px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  flex-shrink: 0;
}
.swap-btn:hover { background: var(--hover); color: var(--text); }
.swap-btn svg { width: 13px; height: 13px; }
.hdr-actions {
  display: flex;
  align-items: center;
  gap: 2px;
  flex-shrink: 0;
}
.icon-btn {
  border: none;
  background: transparent;
  color: var(--muted);
  height: 24px;
  padding: 0 6px;
  border-radius: 6px;
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-family: inherit;
  font-size: 11px;
  cursor: pointer;
}
.icon-btn:hover { background: var(--hover); color: var(--text); }
.icon-btn.active { background: var(--accent-bg); color: var(--accent); }
.icon-btn svg { width: 13px; height: 13px; flex-shrink: 0; }
.box-wrap {
  position: relative;
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 8px;
  display: flex;
  flex-direction: column;
  min-height: 0;
}
.src-wrap {
  max-height: 40%;
  flex-shrink: 0;
}
.dst-wrap {
  flex: 1;
}
.box {
  padding: 8px 34px 8px 10px;
  font-size: 12px;
  line-height: 1.45;
  overflow-y: auto;
  word-break: break-word;
  white-space: pre-wrap;
  height: 100%;
}
.box::-webkit-scrollbar { width: 5px; }
.box::-webkit-scrollbar-track { background: transparent; }
.box::-webkit-scrollbar-thumb { background: rgba(148, 163, 184, 0.35); border-radius: 999px; }
.src-box {
  width: 100%;
  border: none;
  outline: none;
  resize: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  min-height: 36px;
}
.dst-box {
  color: var(--text);
  font-size: 13px;
}
.dst-box.loading { color: var(--muted); font-style: italic; }
.dst-box.error { color: var(--danger); }
.more-menu, .ctx-menu {
  position: fixed;
  min-width: 170px;
  background: var(--bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  box-shadow: 0 8px 22px rgba(0,0,0,0.22);
  padding: 4px;
  z-index: 90;
  display: none;
  flex-direction: column;
  gap: 2px;
}
.more-menu.open, .ctx-menu.open { display: flex; }
.menu-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 11.5px;
  padding: 6px 9px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  cursor: pointer;
  text-align: left;
}
.menu-item:hover { background: var(--hover); }
.menu-check { color: var(--accent); font-weight: 700; }
.box-speak-btn {
  position: absolute;
  top: 5px;
  right: 8px;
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
  opacity: 0.7;
  transition: opacity 0.12s ease, background-color 0.12s ease, color 0.12s ease;
}
.box-wrap:hover .box-speak-btn,
.box-speak-btn.active { opacity: 1; }
.box-speak-btn:hover { background: var(--hover); color: var(--text); }
.box-speak-btn.active { background: var(--accent-bg); color: var(--accent); }
.box-speak-btn svg { width: 13px; height: 13px; }
</style>
</head>
<body>
<div class="wrap">
  <div class="hdr" id="dragHdr">
    <div class="hdr-left">
      <select class="lang-sel" id="selSrcLang">
        <option value="auto" id="optAuto">Tự động</option>
        <option value="vi">Tiếng Việt</option>
        <option value="en">English</option>
        <option value="zh-CN">中文 (简体)</option>
        <option value="zh-TW">中文 (繁體)</option>
        <option value="ja">日本語</option>
        <option value="ko">한국어</option>
        <option value="fr">Français</option>
        <option value="de">Deutsch</option>
        <option value="es">Español</option>
        <option value="th">ไทย</option>
        <option value="ru">Русский</option>
      </select>
      <button type="button" class="swap-btn" id="btnSwap" title="Swap">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><polyline points="17 1 21 5 17 9"/><path d="M3 11V9a4 4 0 0 1 4-4h14"/><polyline points="7 23 3 19 7 15"/><path d="M21 13v2a4 4 0 0 1-4 4H3"/></svg>
      </button>
      <select class="lang-sel" id="selLang">
        <option value="vi">Tiếng Việt</option>
        <option value="en">English</option>
        <option value="zh-CN">中文 (简体)</option>
        <option value="zh-TW">中文 (繁體)</option>
        <option value="ja">日本語</option>
        <option value="ko">한국어</option>
        <option value="fr">Français</option>
        <option value="de">Deutsch</option>
        <option value="es">Español</option>
        <option value="th">ไทย</option>
        <option value="ru">Русский</option>
      </select>
    </div>
    <div class="hdr-actions">
      <button type="button" class="icon-btn" id="btnPin" title="Pin">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 17v5"/><path d="M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z"/></svg>
      </button>
      <button type="button" class="icon-btn" id="btnCopy">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>
        <span id="lblCopy"></span>
      </button>
      <button type="button" class="icon-btn" id="btnWeb" title="Open web">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/></svg>
      </button>
      <button type="button" class="icon-btn" id="btnMore" title="Options">
        <svg viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/></svg>
      </button>
      <button type="button" class="icon-btn" id="btnClose">&times;</button>
    </div>
  </div>
  <div class="box-wrap src-wrap">
    <textarea class="box src-box" id="srcBox" rows="1" spellcheck="false"></textarea>
    <button type="button" class="box-speak-btn" id="btnSpeakSrc" title="Listen">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><path d="M15.54 8.46a5 5 0 0 1 0 7.07"/><path d="M19.07 4.93a10 10 0 0 1 0 14.14"/></svg>
    </button>
  </div>
  <div class="box-wrap dst-wrap">
    <div class="box dst-box" id="dstBox"></div>
    <button type="button" class="box-speak-btn" id="btnSpeakDst" title="Listen">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><path d="M15.54 8.46a5 5 0 0 1 0 7.07"/><path d="M19.07 4.93a10 10 0 0 1 0 14.14"/></svg>
    </button>
  </div>
</div>
<div class="more-menu" id="moreMenu">
  <button type="button" class="menu-item" id="miAutoSave"><span id="lblAutoSave">Auto-save target</span><span class="menu-check" id="chkAutoSave">✓</span></button>
  <button type="button" class="menu-item" id="miSaveNow"><span id="lblSaveNow">Save current target</span></button>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const dragHdr = document.getElementById("dragHdr");
const selSrcLang = document.getElementById("selSrcLang");
const optAuto = document.getElementById("optAuto");
const btnSwap = document.getElementById("btnSwap");
const selLang = document.getElementById("selLang");
const btnPin = document.getElementById("btnPin");
const btnSpeakSrc = document.getElementById("btnSpeakSrc");
const btnSpeakDst = document.getElementById("btnSpeakDst");
const btnCopy = document.getElementById("btnCopy");
const lblCopy = document.getElementById("lblCopy");
const btnWeb = document.getElementById("btnWeb");
const btnMore = document.getElementById("btnMore");
const btnClose = document.getElementById("btnClose");
const srcBox = document.getElementById("srcBox");
const dstBox = document.getElementById("dstBox");
const moreMenu = document.getElementById("moreMenu");
const miAutoSave = document.getElementById("miAutoSave");
const lblAutoSave = document.getElementById("lblAutoSave");
const chkAutoSave = document.getElementById("chkAutoSave");
const miSaveNow = document.getElementById("miSaveNow");
const lblSaveNow = document.getElementById("lblSaveNow");

let curSource = "";
let curTranslated = "";
let curSrcLang = "auto";
let curDetectedSl = "en";
let curTargetLang = "vi";
let copiedLabel = "Copied";
let savedToastLabel = "Saved";
let curAudio = null;
let speakingRole = "";
let retransTimer = null;
let pendingCtxEl = null;
let pendingCtxSel = "";

function closeMenus() {
  moreMenu.classList.remove("open");
}

document.addEventListener("click", (e) => {
  if (!e.target.closest("#moreMenu") && !e.target.closest("#btnMore")) moreMenu.classList.remove("open");
});

btnMore.addEventListener("click", (e) => {
  e.stopPropagation();
  const r = btnMore.getBoundingClientRect();
  moreMenu.style.top = (r.bottom + 4) + "px";
  moreMenu.style.right = Math.max(6, window.innerWidth - r.right) + "px";
  moreMenu.classList.toggle("open");
});
miAutoSave.addEventListener("click", () => {
  closeMenus();
  post({ action: "toggleAutoSaveLang" });
});
miSaveNow.addEventListener("click", () => {
  closeMenus();
  post({ action: "saveDefaultLang" });
  lblCopy.textContent = savedToastLabel;
  setTimeout(() => { lblCopy.textContent = ""; }, 1200);
});

function resizeSrcBox() {
  srcBox.style.height = "auto";
  srcBox.style.height = Math.min(110, Math.max(36, srcBox.scrollHeight)) + "px";
}

function fitPopupHeight() {
  resizeSrcBox();
  const srcH = srcBox.parentElement.offsetHeight || 48;
  const dstH = Math.max(44, dstBox.scrollHeight + 4);
  const desired = Math.max(320, Math.min(520, 44 + srcH + dstH + 22));
  post({ action: "autoHeight", height: desired });
}

srcBox.addEventListener("input", () => {
  curSource = srcBox.value;
  resizeSrcBox();
  clearTimeout(retransTimer);
  retransTimer = setTimeout(() => {
    if (srcBox.value.trim()) post({ action: "retranslate", textEnc: encodeURIComponent(srcBox.value) });
  }, 450);
});
srcBox.addEventListener("keydown", (e) => {
  if ((e.ctrlKey || e.metaKey) && e.key === "Enter") {
    e.preventDefault();
    clearTimeout(retransTimer);
    if (srcBox.value.trim()) post({ action: "retranslate", textEnc: encodeURIComponent(srcBox.value) });
  }
});

document.addEventListener("contextmenu", (e) => {
  e.preventDefault();
  moreMenu.classList.remove("open");
  const isSrc = (e.target === srcBox);
  const isDst = (e.target === dstBox || dstBox.contains(e.target));
  if (!isSrc && !isDst) return;

  if (isSrc) {
    pendingCtxEl = srcBox;
    pendingCtxSel = "";
    const s = srcBox.selectionStart ?? 0, end = srcBox.selectionEnd ?? 0;
    post({ action: "showCtxMenu", kind: "input", hasSel: end > s, hasVal: srcBox.value.length > 0 });
  } else {
    pendingCtxEl = null;
    pendingCtxSel = window.getSelection()?.toString() || "";
    post({ action: "showCtxMenu", kind: "text", hasSel: pendingCtxSel.length > 0, hasVal: curTranslated.length > 0 });
  }
});

dragHdr.addEventListener("mousedown", (e) => {
  if (e.button === 0 && !e.target.closest("button") && !e.target.closest("select")) {
    post({ action: "dragWindow" });
  }
});

selSrcLang.addEventListener("change", () => {
  stopSpeak();
  post({ action: "setLang", sl: selSrcLang.value, tl: selLang.value });
});
selLang.addEventListener("change", () => {
  stopSpeak();
  post({ action: "setLang", sl: selSrcLang.value, tl: selLang.value });
});
btnSwap.addEventListener("click", () => {
  stopSpeak();
  post({ action: "swapLang", dstText: curTranslated });
});
btnPin.addEventListener("click", () => post({ action: "togglePin" }));
btnWeb.addEventListener("click", () => post({ action: "openWeb" }));
btnClose.addEventListener("click", () => { stopSpeak(); post({ action: "close" }); });
btnCopy.addEventListener("click", () => {
  if (!curTranslated) return;
  post({ action: "copyTrans", text: curTranslated });
  lblCopy.textContent = copiedLabel;
  setTimeout(() => { lblCopy.textContent = ""; }, 1200);
});

function stopSpeak() {
  speakingRole = "";
  btnSpeakSrc.classList.remove("active");
  btnSpeakDst.classList.remove("active");
  if (curAudio) {
    try { curAudio.pause(); } catch {}
    curAudio = null;
  }
  try { window.speechSynthesis?.cancel(); } catch {}
}

function splitTtsChunks(text) {
  const clean = text.replace(/\s+/g, " ").trim();
  if (clean.length <= 160) return [clean];
  const parts = [];
  let rest = clean;
  while (rest.length > 160) {
    let cut = rest.lastIndexOf(" ", 160);
    if (cut < 60) cut = 160;
    parts.push(rest.slice(0, cut).trim());
    rest = rest.slice(cut).trim();
  }
  if (rest) parts.push(rest);
  return parts;
}

function speakFallback(text, lang) {
  try {
    if (!window.speechSynthesis) { stopSpeak(); return; }
    const u = new SpeechSynthesisUtterance(text);
    u.lang = lang;
    u.onend = () => stopSpeak();
    u.onerror = () => stopSpeak();
    window.speechSynthesis.speak(u);
  } catch {
    stopSpeak();
  }
}

function playTts(role, text, lang) {
  if (speakingRole === role) {
    stopSpeak();
    return;
  }
  stopSpeak();
  if (!text) return;
  speakingRole = role;
  (role === "src" ? btnSpeakSrc : btnSpeakDst).classList.add("active");
  const chunks = splitTtsChunks(text);
  let idx = 0;
  const playNext = () => {
    if (speakingRole !== role || idx >= chunks.length) {
      stopSpeak();
      return;
    }
    const url = "https://translate.googleapis.com/translate_tts?ie=UTF-8&client=tw-ob&tl=" + encodeURIComponent(lang) + "&q=" + encodeURIComponent(chunks[idx]);
    const audio = new Audio(url);
    curAudio = audio;
    audio.onended = () => { idx++; playNext(); };
    audio.onerror = () => {
      if (speakingRole === role) speakFallback(chunks.slice(idx).join(" "), lang);
    };
    audio.play().catch(() => {
      if (speakingRole === role) speakFallback(chunks.slice(idx).join(" "), lang);
    });
  };
  playNext();
}

btnSpeakSrc.addEventListener("click", () => {
  const lang = (curSrcLang === "auto") ? (curDetectedSl || "en") : curSrcLang;
  playTts("src", curSource, lang);
});
btnSpeakDst.addEventListener("click", () => {
  playTts("dst", curTranslated, curTargetLang);
});

document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") { stopSpeak(); post({ action: "close" }); }
});

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg) return;
  if (msg.type === "stopAudio") { stopSpeak(); return; }
  if (msg.type === "pasteText" && pendingCtxEl) {
    const el = pendingCtxEl;
    const s = el.selectionStart ?? el.value.length, end = el.selectionEnd ?? el.value.length;
    el.focus();
    el.setSelectionRange(s, end);
    if (!document.execCommand("insertText", false, msg.text || "")) {
      el.setRangeText(msg.text || "", s, end, "end");
      el.dispatchEvent(new Event("input"));
    }
    return;
  }
  if (msg.type === "ctxCmd") {
    if (msg.cmd === "cut" && pendingCtxEl) {
      const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
      if (end > s) {
        post({ action: "copyTrans", text: pendingCtxEl.value.slice(s, end) });
        pendingCtxEl.focus();
        pendingCtxEl.setSelectionRange(s, end);
        if (!document.execCommand("delete")) {
          pendingCtxEl.setRangeText("", s, end, "start");
          pendingCtxEl.dispatchEvent(new Event("input"));
        }
      }
    } else if (msg.cmd === "copy" && pendingCtxEl) {
      const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
      post({ action: "copyTrans", text: (end > s) ? pendingCtxEl.value.slice(s, end) : pendingCtxEl.value });
    } else if (msg.cmd === "selectAll" && pendingCtxEl) {
      pendingCtxEl.focus();
      pendingCtxEl.select();
    } else if (msg.cmd === "copySel") {
      post({ action: "copyTrans", text: pendingCtxSel || curTranslated });
    }
    return;
  }
  if (msg.type !== "trans") return;
  stopSpeak();
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  curSrcLang = msg.sl || "auto";
  curDetectedSl = msg.detectedSl || "";
  curTargetLang = msg.tl || "vi";
  optAuto.textContent = (msg.autoLabel || "Auto") + (curSrcLang === "auto" && curDetectedSl ? " (" + curDetectedSl.toUpperCase() + ")" : "");
  selSrcLang.value = curSrcLang;
  selLang.value = curTargetLang;
  btnPin.classList.toggle("active", !!msg.pinned);
  btnPin.title = msg.pinTip || "Pin";
  btnSwap.title = msg.swapTip || "Swap";
  btnMore.title = msg.moreTip || "Options";
  lblAutoSave.textContent = msg.autoSaveLabel || "Auto-save target";
  chkAutoSave.style.visibility = msg.autoSaveLang ? "visible" : "hidden";
  lblSaveNow.textContent = msg.saveNowLabel || "Save current target";
  savedToastLabel = msg.savedToastLabel || "Saved";
  btnWeb.title = msg.openWebLabel || "Open web";
  copiedLabel = msg.copiedLabel || "Copied";
  ctxLabels = {
    cut: msg.ctxCut || "Cut",
    copy: msg.ctxCopy || "Copy",
    paste: msg.ctxPaste || "Paste",
    selectAll: msg.ctxSelectAll || "Select all"
  };
  btnSpeakSrc.title = msg.speakSrcLabel || "Listen original";
  btnSpeakDst.title = msg.speakDstLabel || "Listen translation";
  curSource = msg.source || "";
  if (!msg.skipSrc && srcBox.value !== curSource)
    srcBox.value = curSource;
  dstBox.textContent = msg.translated || "";
  dstBox.className = "box dst-box" + (msg.loading ? " loading" : (msg.error ? " error" : ""));
  curTranslated = (!msg.loading && !msg.error) ? (msg.translated || "") : "";
  requestAnimationFrame(fitPopupHeight);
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

SN_SanitizeJsonRaw(raw) {
    out := ""
    inStr := false
    esc := false
    len := StrLen(raw)
    i := 1
    while (i <= len) {
        ch := SubStr(raw, i, 1)
        if (inStr) {
            if (esc) {
                out .= ch
                esc := false
            } else if (ch = "\") {
                nxt := (i < len) ? SubStr(raw, i + 1, 1) : ""
                isValidEsc := (nxt = '"' || nxt = "\" || nxt = "/" || nxt = "b" || nxt = "f" || nxt = "n" || nxt = "r" || nxt = "t")
                    || (nxt = "u" && i + 5 <= len && RegExMatch(SubStr(raw, i + 2, 4), "i)^[0-9a-f]{4}$"))
                if (isValidEsc) {
                    out .= ch
                    esc := true
                } else {
                    out .= "\\"
                }
            } else if (ch = '"') {
                out .= ch
                inStr := false
            } else if (ch = "`r") {
                if (i < len && SubStr(raw, i + 1, 1) = "`n")
                    i += 1
                out .= "\n"
            } else if (ch = "`n") {
                out .= "\n"
            } else if (ch = "`t") {
                out .= "\t"
            } else {
                out .= ch
            }
        } else {
            if (ch = '"')
                inStr := true
            out .= ch
        }
        i += 1
    }
    return out
}

LoadStickyNoteDataJson() {
    jsonPath := GetStickyNoteJsonPath()
    if (FileExist(jsonPath)) {
        try {
            raw := Trim(FileRead(jsonPath, "UTF-8"), " `t`r`n")
            if (SubStr(raw, 1, 1) = "{") {
                fixed := SN_SanitizeJsonRaw(raw)
                if (fixed != raw)
                    SaveStickyNoteDataJson(fixed)
                return fixed
            }
            if (SubStr(raw, 1, 1) = "[") {
                migrated := '{"notes":' . SN_SanitizeJsonRaw(raw) . ',"trash":[]}'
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
    tmpFp := fp . ".tmp"
    try {
        if (FileExist(tmpFp))
            FileDelete(tmpFp)
        FileAppend(jsonObjStr, tmpFp, "UTF-8")
        FileMove(tmpFp, fp, 1)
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
        t := SN_DecodeJsonString(m[1])
        t := StrReplace(t, "`n", "`r`n")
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
    global SN_Gui, SN_Hwnd, SN_BodyHost, SN_WV, SN_WebReady, SN_IsVisible
    global SN_Pinned, SN_ViewMode, SN_TrashOpen, SN_Collapsed
    global SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH, SN_IsDark, SN_UserResized

    SN_UserResized := false
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    SN_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    if (IsObject(SN_Gui) && SN_Hwnd && DllCall("IsWindow", "Ptr", SN_Hwnd)) {
        if (SN_Collapsed)
            ToggleStickyNoteCollapse()
        SN_Gui.BackColor := isDark ? "1E2028" : "FFFFFF"
        try SN_BodyHost.Opt("Background" . (isDark ? "1E2028" : "FFFFFF"))
        try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)
        if (IsObject(SN_WV))
            SN_WV.SetVisible(true)
        SN_Gui.Show(noActivate ? "NoActivate" : "")
        if (!noActivate)
            WinActivate("ahk_id " . SN_Hwnd)
        SN_IsVisible := true
        if (SN_WebReady)
            PushStickyNoteState()
        SetTimer(CheckStickyNoteFocus, 90)
        return
    }

    SN_WebReady := false
    SN_Collapsed := false
    SN_TrashOpen := false
    g := Gui((SN_Pinned ? "+AlwaysOnTop " : "") . "-Caption +Resize +ToolWindow +MinSize420x42", L("SN_Title"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    SN_Gui := g
    SN_Hwnd := g.Hwnd

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    initW := Min(Max(420, SN_LastWidth), Max(420, waR - waL - 40))
    initH := Min(Max(320, SN_LastExpandedH), Max(320, waB - waT - 40))

    ; Host duy nhất cho WebView2 (chừa viền 3px để kéo resize góc/cạnh mượt và không chớp header)
    SN_BodyHost := g.AddText("x3 y3 w" . (initW - 6) . " h" . (initH - 6) . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")

    g.OnEvent("Size", OnStickyNoteSize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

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
        dpiScale := A_ScreenDPI / 96.0
        logW := Round((wr - wl) / dpiScale)
        logH := Round((wb - wt) / dpiScale)
        SN_LastX := wl
        SN_LastY := wt
        if (logW >= 420)
            SN_LastWidth := logW
        if (!SN_Collapsed && logH >= 320)
            SN_LastExpandedH := logH
    }
}

ToggleStickyNotePin(*) {
    global SN_Gui, SN_Pinned
    SN_Pinned := !SN_Pinned
    if (IsObject(SN_Gui))
        SN_Gui.Opt(SN_Pinned ? "+AlwaysOnTop" : "-AlwaysOnTop")
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    PushStickyNoteState()
}

ToggleStickyNoteView(*) {
    global SN_ViewMode, SN_TrashOpen
    SN_TrashOpen := false
    SN_ViewMode := (SN_ViewMode = "card") ? "list" : "card"
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    PushStickyNoteState()
}

ToggleStickyNoteTrash(*) {
    global SN_TrashOpen
    SN_TrashOpen := !SN_TrashOpen
    PushStickyNoteState()
}

CopyAllStickyNotes(*) {
    txt := LoadStickyNoteText()
    if (txt != "")
        A_Clipboard := txt
}

ToggleStickyNoteCollapse(*) {
    global SN_Gui, SN_Hwnd, SN_Collapsed, SN_LastExpandedH, SN_AutoSizing
    if (!IsObject(SN_Gui) || !SN_Hwnd)
        return
    SN_Collapsed := !SN_Collapsed
    rc := Buffer(16, 0)
    if (DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr)) {
        dpiScale := A_ScreenDPI / 96.0
        cw := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
        ch := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
        if (SN_Collapsed)
            SN_LastExpandedH := Max(320, Round(ch / dpiScale))
        newH := Round((SN_Collapsed ? 42 : Max(320, SN_LastExpandedH)) * dpiScale)
        SN_AutoSizing := true
        DllCall("SetWindowPos", "Ptr", SN_Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", cw, "Int", newH, "UInt", 0x0016)
        SN_AutoSizing := false
    }
    PushStickyNoteState()
}

OnStickyNoteWebReady(wv) {
    wv.NavigateToString(GetStickyNoteHtml())
}

OnStickyNoteWebMessage(jsonStr) {
    global SN_Hwnd, SN_WV, SN_Collapsed, SN_LastExpandedH, SN_WebReady, SN_TrashOpen, SN_UserResized, SN_AutoSizing

    action := SN_ExtractRawJsonStr(jsonStr, "action")
    switch action {
        case "ready":
            SN_WebReady := true
            PushStickyNoteState()
        case "dragWindow":
            if (SN_Hwnd) {
                DllCall("ReleaseCapture")
                PostMessage(0x0112, 0xF012, 0, , "ahk_id " . SN_Hwnd)
            }
        case "togglePin":
            ToggleStickyNotePin()
        case "toggleView":
            ToggleStickyNoteView()
        case "toggleTrash":
            ToggleStickyNoteTrash()
        case "toggleCollapse":
            ToggleStickyNoteCollapse()
        case "closeWindow":
            HideStickyNote()
        case "saveData":
            enc := SN_ExtractRawJsonStr(jsonStr, "dataEnc")
            dj := (enc != "") ? QT_UrlDecode(enc) : SN_ExtractRawJsonStr(jsonStr, "dataJson")
            dj := Trim(dj, " `t`r`n")
            if (SubStr(dj, 1, 1) = "{")
                SaveStickyNoteDataJson(SN_SanitizeJsonRaw(dj))
        case "closeTrash":
            SN_TrashOpen := false
        case "copyItem":
            txt := SN_ExtractRawJsonStr(jsonStr, "text")
            if (txt != "")
                A_Clipboard := txt
        case "requestPaste":
            PostWebCtxPaste(SN_WV)
        case "showCtxMenu":
            kind := SN_ExtractRawJsonStr(jsonStr, "kind")
            hasSel := JsonGetBool(jsonStr, "hasSel")
            hasVal := JsonGetBool(jsonStr, "hasVal")
            ShowWebCtxMenu(SN_WV, kind, hasSel, hasVal, true)
        case "autoHeight":
            ; Giữ nguyên kích thước mặc định/đã nhớ (640x700) của QuickNote
            return
        case "openUrl":
            u := SN_ExtractRawJsonStr(jsonStr, "url")
            if (u != "")
                try Run(u)
    }
}

PushStickyNoteState() {
    global SN_WV, SN_WebReady, SN_ViewMode, SN_TrashOpen, SN_Pinned, SN_Collapsed
    if (!SN_WebReady || !IsObject(SN_WV))
        return
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    dataJson := LoadStickyNoteDataJson()
    payload := '{"type":"state"'
        . ',"dark":' . (isDark ? "true" : "false")
        . ',"title":"' . EscapeJsonStr(L("SN_ShortTitle")) . '"'
        . ',"pinned":' . (SN_Pinned ? "true" : "false")
        . ',"collapsed":' . (SN_Collapsed ? "true" : "false")
        . ',"viewMode":"' . EscapeJsonStr(SN_ViewMode) . '"'
        . ',"trashMode":' . (SN_TrashOpen ? "true" : "false")
        . ',"addTip":"' . EscapeJsonStr(L("SN_AddTip")) . '"'
        . ',"searchTip":"' . EscapeJsonStr(L("SN_SearchTip")) . '"'
        . ',"pinTip":"' . EscapeJsonStr(L("SN_PinTip")) . '"'
        . ',"viewTip":"' . EscapeJsonStr(L("SN_ViewTip")) . '"'
        . ',"trashTip":"' . EscapeJsonStr(L("SN_TrashTip")) . '"'
        . ',"collapseTip":"' . EscapeJsonStr(L("SN_CollapseTip")) . '"'
        . ',"closeTip":"' . EscapeJsonStr(L("SN_CloseTip")) . '"'
        . ',"placeholder":"' . EscapeJsonStr(L("SN_Placeholder")) . '"'
        . ',"searchPlaceholder":"' . EscapeJsonStr(L("SN_SearchPlaceholder")) . '"'
        . ',"cardCopy":"' . EscapeJsonStr(L("SN_CardCopy")) . '"'
        . ',"cardDelete":"' . EscapeJsonStr(L("SN_CardDelete")) . '"'
        . ',"ctxCut":"' . EscapeJsonStr(L("SN_CtxCut")) . '"'
        . ',"ctxCopy":"' . EscapeJsonStr(L("SN_CtxCopy")) . '"'
        . ',"ctxPaste":"' . EscapeJsonStr(L("SN_CtxPaste")) . '"'
        . ',"ctxSelectAll":"' . EscapeJsonStr(L("SN_CtxSelectAll")) . '"'
        . ',"ctxEdit":"' . EscapeJsonStr(L("SN_CtxEdit")) . '"'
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
    try SN_WV.PostWebMessageAsJson(payload)
}

OnStickyNoteSize(guiObj, minMax, width, height) {
    global SN_BodyHost, SN_WV, SN_LastWidth, SN_LastExpandedH, SN_Collapsed, SN_AutoSizing, SN_UserResized
    if (minMax = -1)
        return
    if (!SN_AutoSizing && !SN_Collapsed)
        SN_UserResized := true
    if (width >= 420)
        SN_LastWidth := width
    if (!SN_Collapsed && height >= 320)
        SN_LastExpandedH := height
    if (IsObject(SN_BodyHost)) {
        SN_BodyHost.Move(3, 3, Max(1, width - 6), Max(1, height - 6))
        if (IsObject(SN_WV))
            SN_WV.Resize()
    }
}

CheckStickyNoteFocus() {
    global SN_IsVisible, SN_Hwnd, SN_Pinned, QT_CtxMenuOpen
    if (!SN_IsVisible || !SN_Hwnd) {
        SetTimer(CheckStickyNoteFocus, 0)
        return
    }
    if (SN_Pinned || QT_CtxMenuOpen)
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
  --hdr-bg: #f1f5f9;
  --menu-bg: #ffffff;
  --composer-bg: #f8fafc;
  --border: #e2e8f0;
  --text: #0f172a;
  --muted: #64748b;
  --accent: #2563eb;
  --accent-bg: rgba(37, 99, 235, 0.12);
  --hover: rgba(15, 23, 42, 0.08);
  --danger: #dc2626;
  --danger-bg: rgba(239, 68, 68, 0.12);
  --scroll: rgba(100, 116, 139, 0.35);
}
[data-theme="dark"] {
  --bg: #1e2028;
  --hdr-bg: #252832;
  --menu-bg: #262934;
  --composer-bg: #252834;
  --border: #333846;
  --text: #f1f5f9;
  --muted: #94a3b8;
  --accent: #38bdf8;
  --accent-bg: rgba(56, 189, 248, 0.16);
  --hover: rgba(255, 255, 255, 0.09);
  --danger: #f87171;
  --danger-bg: rgba(248, 113, 113, 0.16);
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
  position: relative;
}
.sn-header {
  height: 36px;
  background: var(--hdr-bg);
  border-bottom: 1px solid var(--border);
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 6px 0 11px;
  flex-shrink: 0;
  cursor: move;
  user-select: none;
}
.sn-title {
  font-size: 12.5px;
  font-weight: 600;
  color: var(--text);
  white-space: nowrap;
  flex-shrink: 0;
}
.sn-hdr-actions {
  display: flex;
  align-items: center;
  gap: 1px;
  flex-shrink: 0;
}
.sn-hdr-btn {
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
  transition: background-color 0.12s ease, color 0.12s ease;
}
.sn-hdr-btn:hover { background: var(--hover); color: var(--text); }
.sn-hdr-btn.active { background: var(--accent-bg); color: var(--accent); }
.sn-hdr-btn.danger-active { background: var(--danger-bg); color: var(--danger); }
.sn-hdr-btn.close:hover { background: var(--danger-bg); color: var(--danger); }
.sn-hdr-btn svg { width: 14px; height: 14px; }
.sn-main {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  padding: 8px 10px 10px 10px;
  gap: 7px;
  position: relative;
}
.app.collapsed .sn-main { display: none; }
.app.collapsed .sn-header { border-bottom: none; }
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
  display: none;
  flex-direction: column;
  gap: 6px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 7px 8px 6px 10px;
  flex-shrink: 0;
  transition: border-color 0.15s ease;
}
.composer.open { display: flex; }
.composer:focus-within { border-color: var(--accent); }
.composer-input {
  width: 100%;
  min-height: 22px;
  max-height: 150px;
  overflow-y: auto;
  border: none;
  outline: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.45;
  word-break: break-word;
}
.composer-input:empty::before {
  content: attr(data-placeholder);
  color: var(--muted);
  opacity: 0.72;
  pointer-events: none;
}
.composer-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 6px;
  border-top: 1px solid var(--border);
  padding-top: 5px;
}
.fmt-bar {
  display: flex;
  align-items: center;
  gap: 2px;
  flex-wrap: wrap;
}
.fmt-btn {
  min-width: 22px;
  height: 22px;
  padding: 0 5px;
  border: none;
  border-radius: 5px;
  background: transparent;
  color: var(--muted);
  font-family: inherit;
  font-size: 11.5px;
  line-height: 1;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: background-color 0.12s ease, color 0.12s ease;
}
.fmt-btn:hover { background: var(--hover); color: var(--text); }
.fmt-btn.active { background: var(--accent-bg); color: var(--accent); }
.fmt-btn svg { width: 13px; height: 13px; }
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
  grid-template-columns: repeat(auto-fit, minmax(155px, 1fr));
  grid-auto-rows: 4px;
  row-gap: 4px;
  column-gap: 8px;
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
  min-height: 40px;
}
mark.search-hl {
  background: rgba(250, 204, 21, 0.48);
  color: inherit;
  border-radius: 3px;
  padding: 0 1px;
}
[data-theme="dark"] mark.search-hl {
  background: rgba(250, 204, 21, 0.30);
}
.sn-ctx-menu {
  position: fixed;
  min-width: 162px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  box-shadow: 0 8px 22px rgba(0, 0, 0, 0.22);
  padding: 5px;
  z-index: 95;
  display: none;
  flex-direction: column;
  gap: 2px;
}
.sn-ctx-menu.open { display: flex; }
.sn-ctx-fmt {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 3px;
  padding: 2px 2px 4px 2px;
}
.sn-ctx-fmt .fmt-btn {
  flex: 1;
  height: 26px;
}
.sn-ctx-sep {
  height: 1px;
  background: var(--border);
  margin: 2px 3px;
}
.sn-ctx-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  padding: 6px 8px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  cursor: pointer;
  text-align: left;
}
.sn-ctx-item:hover:not(:disabled) { background: var(--hover); }
.sn-ctx-item:disabled { opacity: 0.42; cursor: default; }
.sn-ctx-k { font-size: 10.5px; color: var(--muted); }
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

.note-view ul, .note-view ol,
.note-editor ul, .note-editor ol,
.composer-input ul, .composer-input ol {
  margin: 2px 0;
  padding-left: 18px;
}
.note-view li, .note-editor li, .composer-input li {
  margin: 1px 0;
}
.note-editor {
  width: 100%;
  min-height: 22px;
  border: none;
  outline: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.48;
  word-break: break-word;
}
.note-card-fmt {
  margin-top: 6px;
  padding-top: 5px;
  border-top: 1px solid var(--border);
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
<div class="app" id="appRoot">
  <div class="sn-header" id="snHeader">
    <span class="sn-title" id="snTitle">Notes</span>
    <div class="sn-hdr-actions">
      <button type="button" class="sn-hdr-btn" id="hdrAddBtn" title="New note">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrSearchBtn" title="Search">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrPinBtn" title="Pin">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 17v5"/><path d="M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrViewBtn" title="View">
        <svg id="hdrViewIcon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrTrashBtn" title="Trash">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6"/><path d="M14 11v6"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrCollapseBtn" title="Collapse">
        <svg id="hdrCollapseIcon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><polyline points="18 15 12 9 6 15"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn close" id="hdrCloseBtn" title="Close">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>
      </button>
    </div>
  </div>
  <div class="sn-main" id="snMain">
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
      <div class="composer-input" id="composerInput" contenteditable="true" spellcheck="false" data-placeholder=""></div>
      <div class="composer-footer">
        <div class="fmt-bar" id="composerFmtBar">
          <button type="button" class="fmt-btn" data-cmd="bold" title="Bold (Ctrl+B)"><b>B</b></button>
          <button type="button" class="fmt-btn" data-cmd="italic" title="Italic (Ctrl+I)"><i>I</i></button>
          <button type="button" class="fmt-btn" data-cmd="underline" title="Underline (Ctrl+U)"><u>U</u></button>
          <button type="button" class="fmt-btn" data-cmd="insertUnorderedList" title="List (Ctrl+Shift+L)"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="9" y1="6" x2="20" y2="6"/><line x1="9" y1="12" x2="20" y2="12"/><line x1="9" y1="18" x2="20" y2="18"/><circle cx="4" cy="6" r="1.2" fill="currentColor"/><circle cx="4" cy="12" r="1.2" fill="currentColor"/><circle cx="4" cy="18" r="1.2" fill="currentColor"/></svg></button>
        </div>
        <button type="button" class="composer-add-btn" id="composerAddBtn" title="Enter">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>
        </button>
      </div>
    </div>
    <div class="notes-scroll" id="notesScroll">
      <div class="notes-wrap list" id="notesWrap"></div>
    </div>
    <div class="undo-toast" id="undoToast">
      <span id="undoMsg">Note deleted</span>
      <button type="button" class="undo-btn" id="undoBtn">Undo</button>
    </div>
    <div class="sn-ctx-menu" id="snCtxMenu">
      <div class="sn-ctx-fmt" id="snCtxFmt">
        <button type="button" class="fmt-btn" data-cmd="bold" title="Bold (Ctrl+B)"><b>B</b></button>
        <button type="button" class="fmt-btn" data-cmd="italic" title="Italic (Ctrl+I)"><i>I</i></button>
        <button type="button" class="fmt-btn" data-cmd="underline" title="Underline (Ctrl+U)"><u>U</u></button>
        <button type="button" class="fmt-btn" data-cmd="insertUnorderedList" title="List (Ctrl+Shift+L)"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="9" y1="6" x2="20" y2="6"/><line x1="9" y1="12" x2="20" y2="12"/><line x1="9" y1="18" x2="20" y2="18"/><circle cx="4" cy="6" r="1.2" fill="currentColor"/><circle cx="4" cy="12" r="1.2" fill="currentColor"/><circle cx="4" cy="18" r="1.2" fill="currentColor"/></svg></button>
      </div>
      <div class="sn-ctx-sep"></div>
      <button type="button" class="sn-ctx-item" id="ctxCutBtn"><span id="ctxCutLbl">Cut</span><span class="sn-ctx-k">Ctrl+X</span></button>
      <button type="button" class="sn-ctx-item" id="ctxCopyBtn"><span id="ctxCopyLbl">Copy</span><span class="sn-ctx-k">Ctrl+C</span></button>
      <button type="button" class="sn-ctx-item" id="ctxPasteBtn"><span id="ctxPasteLbl">Paste</span><span class="sn-ctx-k">Ctrl+V</span></button>
      <div class="sn-ctx-sep"></div>
      <button type="button" class="sn-ctx-item" id="ctxSelAllBtn"><span id="ctxSelAllLbl">Select all</span><span class="sn-ctx-k">Ctrl+A</span></button>
    </div>
  </div>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const appRoot = document.getElementById("appRoot");
const snHeader = document.getElementById("snHeader");
const snTitle = document.getElementById("snTitle");
const snMain = document.getElementById("snMain");
const hdrAddBtn = document.getElementById("hdrAddBtn");
const hdrSearchBtn = document.getElementById("hdrSearchBtn");
const hdrPinBtn = document.getElementById("hdrPinBtn");
const hdrViewBtn = document.getElementById("hdrViewBtn");
const hdrViewIcon = document.getElementById("hdrViewIcon");
const hdrTrashBtn = document.getElementById("hdrTrashBtn");
const hdrCollapseBtn = document.getElementById("hdrCollapseBtn");
const hdrCollapseIcon = document.getElementById("hdrCollapseIcon");
const hdrCloseBtn = document.getElementById("hdrCloseBtn");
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

snHeader.addEventListener("mousedown", (e) => {
  if (e.button === 0 && !e.target.closest("button")) {
    post({ action: "dragWindow" });
  }
});
snHeader.addEventListener("dblclick", (e) => {
  if (!e.target.closest("button")) {
    post({ action: "toggleCollapse" });
  }
});
function openComposer() {
  if (trashMode) {
    trashMode = false;
    post({ action: "closeTrash" });
    syncModeVisibility();
    renderNotes();
  }
  composerBox.classList.add("open");
  hdrAddBtn.classList.add("active");
  composerInput.focus();
  updateFmtBarState(composerFmtBar, composerInput);
}
function closeComposer() {
  composerBox.classList.remove("open");
  hdrAddBtn.classList.remove("active");
}
hdrAddBtn.addEventListener("click", () => {
  if (composerBox.classList.contains("open")) closeComposer();
  else openComposer();
});
hdrSearchBtn.addEventListener("click", () => {
  if (trashMode) {
    trashMode = false;
    post({ action: "closeTrash" });
    syncModeVisibility();
    renderNotes();
  }
  if (searchBar.classList.contains("open")) {
    closeSearch();
  } else {
    searchBar.classList.add("open");
    hdrSearchBtn.classList.add("active");
    searchInput.focus();
    searchInput.select();
    fitQuickNoteHeight();
  }
});
hdrPinBtn.addEventListener("click", () => post({ action: "togglePin" }));
hdrViewBtn.addEventListener("click", () => post({ action: "toggleView" }));
hdrTrashBtn.addEventListener("click", () => post({ action: "toggleTrash" }));
hdrCollapseBtn.addEventListener("click", () => post({ action: "toggleCollapse" }));
hdrCloseBtn.addEventListener("click", () => post({ action: "closeWindow" }));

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
let pendingCtxEl = null;
let pendingCtxCard = null;
let pendingCtxSel = "";
let openMenuEl = null;
let saveTimer = null;
let undoTimer = null;
const composerFmtBar = document.getElementById("composerFmtBar");
let undoStack = [];
let redoStack = [];
let lastDeleted = null;
let lastSerialized = "";
let currentFiltered = [];
let renderedCount = 0;

function snapshotState() {
  return JSON.stringify({ notes, trash });
}
function pushUndoSnapshot(snap) {
  const s = snap || snapshotState();
  if (undoStack.length === 0 || undoStack[undoStack.length - 1] !== s) {
    undoStack.push(s);
    if (undoStack.length > 40) undoStack.shift();
  }
  redoStack = [];
}
function applySnapshot(jsonStr) {
  try {
    const parsed = JSON.parse(jsonStr);
    notes = Array.isArray(parsed.notes) ? parsed.notes : [];
    trash = Array.isArray(parsed.trash) ? parsed.trash : [];
    clearTimeout(undoTimer);
    undoToast.classList.remove("show");
    lastDeleted = null;
    saveNow();
    renderNotes();
  } catch {}
}
function performAppUndo() {
  if (undoStack.length === 0) return false;
  redoStack.push(snapshotState());
  const prev = undoStack.pop();
  applySnapshot(prev);
  return true;
}
function performAppRedo() {
  if (redoStack.length === 0) return false;
  undoStack.push(snapshotState());
  const nxt = redoStack.pop();
  applySnapshot(nxt);
  return true;
}

const SAFE_TAGS = new Set(["B", "STRONG", "I", "EM", "U", "UL", "OL", "LI", "BR", "P", "DIV", "A"]);
function sanitizeNode(node) {
  if (node.nodeType === Node.TEXT_NODE) {
    return document.createTextNode(node.nodeValue || "");
  }
  if (node.nodeType !== Node.ELEMENT_NODE) return null;
  const tag = node.tagName.toUpperCase();
  if (tag === "SCRIPT" || tag === "STYLE" || tag === "IFRAME" || tag === "OBJECT") return null;
  if (!SAFE_TAGS.has(tag)) {
    const frag = document.createDocumentFragment();
    Array.from(node.childNodes).forEach(c => {
      const sc = sanitizeNode(c);
      if (sc) frag.appendChild(sc);
    });
    return frag;
  }
  const el = document.createElement(tag.toLowerCase());
  if (tag === "A") {
    const href = node.getAttribute("href") || "";
    if (/^https?:\/\//i.test(href)) {
      el.setAttribute("href", href);
    }
  }
  Array.from(node.childNodes).forEach(c => {
    const sc = sanitizeNode(c);
    if (sc) el.appendChild(sc);
  });
  return el;
}
function sanitizeRichHtml(rawHtml) {
  const tmp = document.createElement("div");
  tmp.innerHTML = rawHtml || "";
  const out = document.createElement("div");
  Array.from(tmp.childNodes).forEach(c => {
    const sc = sanitizeNode(c);
    if (sc) out.appendChild(sc);
  });
  return out.innerHTML;
}
function hasRichFormatting(html) {
  return /<(?:b|strong|i|em|u|ul|ol|li)\b/i.test(html || "");
}
function htmlToPlainText(html) {
  const tmp = document.createElement("div");
  tmp.innerHTML = sanitizeRichHtml(html);
  tmp.querySelectorAll("li").forEach(li => {
    li.insertBefore(document.createTextNode("• "), li.firstChild);
  });
  tmp.style.position = "fixed";
  tmp.style.left = "-99999px";
  tmp.style.whiteSpace = "pre-wrap";
  document.body.appendChild(tmp);
  const txt = (tmp.innerText || tmp.textContent || "").replace(/\r\n/g, "\n").replace(/\u00A0/g, " ").replace(/\n{3,}/g, "\n\n").trim();
  tmp.remove();
  return txt;
}
function plainTextToEditHtml(text) {
  const lines = (text || "").replace(/\r\n/g, "\n").split("\n");
  return lines.map(l => {
    const esc = l.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    return esc === "" ? "<br>" : esc;
  }).join("<br>");
}
function applyFormat(cmd, editorEl, barEl) {
  if (!editorEl) return;
  editorEl.focus();
  document.execCommand(cmd, false, null);
  editorEl.dispatchEvent(new Event("input", { bubbles: true }));
  updateFmtBarState(barEl, editorEl);
}
function updateFmtBarState(barEl, editorEl) {
  if (!barEl) return;
  barEl.querySelectorAll(".fmt-btn[data-cmd]").forEach(btn => {
    const cmd = btn.getAttribute("data-cmd");
    let active = false;
    try { active = !!document.queryCommandState(cmd); } catch {}
    btn.classList.toggle("active", active);
  });
}
function createFmtBar(editorEl) {
  const bar = document.createElement("div");
  bar.className = "fmt-bar note-card-fmt";
  bar.innerHTML =
    '<button type="button" class="fmt-btn" data-cmd="bold" title="Bold (Ctrl+B)"><b>B</b></button>' +
    '<button type="button" class="fmt-btn" data-cmd="italic" title="Italic (Ctrl+I)"><i>I</i></button>' +
    '<button type="button" class="fmt-btn" data-cmd="underline" title="Underline (Ctrl+U)"><u>U</u></button>' +
    '<button type="button" class="fmt-btn" data-cmd="insertUnorderedList" title="List (Ctrl+Shift+L)"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="9" y1="6" x2="20" y2="6"/><line x1="9" y1="12" x2="20" y2="12"/><line x1="9" y1="18" x2="20" y2="18"/><circle cx="4" cy="6" r="1.2" fill="currentColor"/><circle cx="4" cy="12" r="1.2" fill="currentColor"/><circle cx="4" cy="18" r="1.2" fill="currentColor"/></svg></button>';
  wireFmtBar(bar, editorEl);
  return bar;
}
function wireFmtBar(barEl, editorEl) {
  if (!barEl) return;
  barEl.addEventListener("mousedown", (e) => {
    if (e.target.closest(".fmt-btn")) e.preventDefault();
  });
  barEl.addEventListener("click", (e) => {
    const btn = e.target.closest(".fmt-btn[data-cmd]");
    if (!btn) return;
    e.stopPropagation();
    applyFormat(btn.getAttribute("data-cmd"), editorEl, barEl);
  });
}
function setupRichEditor(editorEl, barEl) {
  editorEl.addEventListener("paste", (e) => {
    e.preventDefault();
    const txt = e.clipboardData?.getData("text/plain") || "";
    document.execCommand("insertText", false, txt);
  });
  const syncBar = () => updateFmtBarState(barEl, editorEl);
  editorEl.addEventListener("keyup", syncBar);
  editorEl.addEventListener("mouseup", syncBar);
  editorEl.addEventListener("focus", syncBar);
  editorEl.addEventListener("keydown", (e) => {
    const mod = e.ctrlKey || e.metaKey;
    const k = e.key.toLowerCase();
    if (mod && !e.shiftKey && k === "b") {
      e.preventDefault(); applyFormat("bold", editorEl, barEl);
    } else if (mod && !e.shiftKey && k === "i") {
      e.preventDefault(); applyFormat("italic", editorEl, barEl);
    } else if (mod && !e.shiftKey && k === "u") {
      e.preventDefault(); applyFormat("underline", editorEl, barEl);
    } else if (mod && e.shiftKey && k === "l") {
      e.preventDefault(); applyFormat("insertUnorderedList", editorEl, barEl);
    }
  });
}
wireFmtBar(composerFmtBar, composerInput);
setupRichEditor(composerInput, composerFmtBar);

const snCtxMenu = document.getElementById("snCtxMenu");
const snCtxFmt = document.getElementById("snCtxFmt");
const ctxCutBtn = document.getElementById("ctxCutBtn");
const ctxCopyBtn = document.getElementById("ctxCopyBtn");
const ctxPasteBtn = document.getElementById("ctxPasteBtn");
const ctxSelAllBtn = document.getElementById("ctxSelAllBtn");
const ctxCutLbl = document.getElementById("ctxCutLbl");
const ctxCopyLbl = document.getElementById("ctxCopyLbl");
const ctxPasteLbl = document.getElementById("ctxPasteLbl");
const ctxSelAllLbl = document.getElementById("ctxSelAllLbl");

function closeEditorCtxMenu() {
  snCtxMenu.classList.remove("open");
}
function openEditorCtxMenu(x, y, editorEl, hasSel, hasVal) {
  pendingCtxEl = editorEl;
  ctxCutLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.cut) || "Cut";
  ctxCopyLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.copy) || "Copy";
  ctxPasteLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.paste) || "Paste";
  ctxSelAllLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.selectAll) || "Select all";
  ctxCutBtn.disabled = !hasSel;
  ctxCopyBtn.disabled = (!hasSel && !hasVal);
  ctxSelAllBtn.disabled = !hasVal;
  updateFmtBarState(snCtxFmt, editorEl);
  snCtxMenu.style.left = "0px";
  snCtxMenu.style.top = "0px";
  snCtxMenu.classList.add("open");
  const mw = snCtxMenu.offsetWidth || 168;
  const mh = snCtxMenu.offsetHeight || 160;
  const px = Math.max(6, Math.min(x, window.innerWidth - mw - 6));
  const py = Math.max(6, Math.min(y, window.innerHeight - mh - 6));
  snCtxMenu.style.left = px + "px";
  snCtxMenu.style.top = py + "px";
}
snCtxMenu.addEventListener("mousedown", (e) => {
  e.preventDefault();
});
snCtxFmt.addEventListener("click", (e) => {
  const btn = e.target.closest(".fmt-btn[data-cmd]");
  if (!btn || !pendingCtxEl) return;
  e.stopPropagation();
  applyFormat(btn.getAttribute("data-cmd"), pendingCtxEl, snCtxFmt);
  closeEditorCtxMenu();
});
ctxCutBtn.addEventListener("click", () => {
  if (!pendingCtxEl) return;
  const selStr = window.getSelection()?.toString() || "";
  if (selStr) {
    post({ action: "copyItem", text: selStr });
    pendingCtxEl.focus();
    document.execCommand("delete");
  }
  closeEditorCtxMenu();
});
ctxCopyBtn.addEventListener("click", () => {
  if (!pendingCtxEl) return;
  const selStr = window.getSelection()?.toString() || "";
  post({ action: "copyItem", text: selStr || htmlToPlainText(pendingCtxEl.innerHTML) });
  closeEditorCtxMenu();
});
ctxPasteBtn.addEventListener("click", () => {
  closeEditorCtxMenu();
  post({ action: "requestPaste" });
});
ctxSelAllBtn.addEventListener("click", () => {
  if (pendingCtxEl) {
    pendingCtxEl.focus();
    document.execCommand("selectAll");
  }
  closeEditorCtxMenu();
});

function closeCardMenu() {
  if (openMenuEl) {
    openMenuEl.remove();
    openMenuEl = null;
  }
  notesWrap.querySelectorAll(".card-more-btn.open").forEach(b => b.classList.remove("open"));
}

document.addEventListener("mousedown", (e) => {
  if (!e.target.closest("#snCtxMenu")) {
    closeEditorCtxMenu();
  }
});
document.addEventListener("click", (e) => {
  if (!e.target.closest(".card-menu") && !e.target.closest(".card-more-btn")) {
    closeCardMenu();
  }
});
window.addEventListener("blur", closeEditorCtxMenu);

document.addEventListener("keydown", (e) => {
  const mod = e.ctrlKey || e.metaKey;
  const ae = document.activeElement;
  const isEditing = ae && (ae.tagName === "TEXTAREA" || ae.tagName === "INPUT" || ae.isContentEditable);
  const k = e.key.toLowerCase();

  if (e.key === "Escape" && snCtxMenu.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeEditorCtxMenu();
  } else if (mod && !e.shiftKey && k === "z" && !isEditing) {
    if (performAppUndo()) {
      e.preventDefault();
      return;
    }
  } else if (mod && (k === "y" || (e.shiftKey && k === "z")) && !isEditing) {
    if (performAppRedo()) {
      e.preventDefault();
      return;
    }
  } else if (mod && !e.shiftKey && k === "f") {
    e.preventDefault();
    if (trashMode) {
      trashMode = false;
      post({ action: "closeTrash" });
      syncModeVisibility();
      renderNotes();
    }
    searchBar.classList.add("open");
    hdrSearchBtn.classList.add("active");
    searchInput.focus();
    searchInput.select();
  } else if (mod && !e.shiftKey && k === "n") {
    e.preventDefault();
    openComposer();
  } else if (e.key === "Escape" && searchBar.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeSearch();
  } else if (e.key === "Escape" && composerBox.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeComposer();
  }
});

function syncModeVisibility() {
  trashBar.classList.toggle("open", trashMode);
  hdrTrashBtn.classList.toggle("danger-active", trashMode);
  if (trashMode) {
    composerBox.classList.remove("open");
    hdrAddBtn.classList.remove("active");
    searchBar.classList.remove("open");
    hdrSearchBtn.classList.remove("active");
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
  pushUndoSnapshot();
  trash = [];
  saveNow();
  renderNotes();
});

function closeSearch() {
  searchBar.classList.remove("open");
  hdrSearchBtn.classList.remove("active");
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
  if (!ta || ta.tagName !== "TEXTAREA") return;
  ta.style.height = "1px";
  ta.style.height = ta.scrollHeight + "px";
}

composerInput.addEventListener("keydown", (e) => {
  const inList = document.queryCommandState("insertUnorderedList") || document.queryCommandState("insertOrderedList");
  if ((e.ctrlKey || e.metaKey) && e.key === "Enter") {
    e.preventDefault();
    submitComposer();
  } else if (e.key === "Enter" && !e.shiftKey && !inList) {
    e.preventDefault();
    submitComposer();
  }
});
composerAddBtn.addEventListener("click", submitComposer);

function submitComposer() {
  const cleanHtml = sanitizeRichHtml(composerInput.innerHTML);
  const val = htmlToPlainText(cleanHtml);
  if (!val) return;
  pushUndoSnapshot();
  const nextColor = notes.length > 0 ? ((Number(notes[0].color || 0) + 1) % 4) : 0;
  const noteObj = { id: "n" + Date.now(), text: val, color: nextColor };
  if (hasRichFormatting(cleanHtml)) noteObj.html = cleanHtml;
  notes.unshift(noteObj);
  composerInput.innerHTML = "";
  closeComposer();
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
  post({ action: "saveData", dataEnc: encodeURIComponent(jsonStr) });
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

function appendHighlightedText(parent, text) {
  if (!searchQuery) {
    parent.appendChild(document.createTextNode(text));
    return;
  }
  const lower = text.toLowerCase();
  const qLen = searchQuery.length;
  let pos = 0;
  let idx;
  while ((idx = lower.indexOf(searchQuery, pos)) !== -1) {
    if (idx > pos) {
      parent.appendChild(document.createTextNode(text.slice(pos, idx)));
    }
    const mark = document.createElement("mark");
    mark.className = "search-hl";
    mark.textContent = text.slice(idx, idx + qLen);
    parent.appendChild(mark);
    pos = idx + qLen;
  }
  if (pos < text.length) {
    parent.appendChild(document.createTextNode(text.slice(pos)));
  }
}

function appendTextWithLinks(parent, text) {
  const urlRe = /(https?:\/\/[^\s<>"'\)]+)/gi;
  let lastIdx = 0;
  let m;
  while ((m = urlRe.exec(text)) !== null) {
    if (m.index > lastIdx) {
      appendHighlightedText(parent, text.slice(lastIdx, m.index));
    }
    const a = document.createElement("a");
    a.className = "note-link";
    appendHighlightedText(a, m[1]);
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
    appendHighlightedText(parent, text.slice(lastIdx));
  }
}

function linkifyAndHighlightElement(rootEl) {
  const walker = document.createTreeWalker(rootEl, NodeFilter.SHOW_TEXT, null);
  const textNodes = [];
  let n;
  while ((n = walker.nextNode())) {
    if (!n.parentElement || n.parentElement.closest("a")) continue;
    textNodes.push(n);
  }
  textNodes.forEach(tn => {
    const val = tn.nodeValue || "";
    if (!val) return;
    if (/(https?:\/\/[^\s<>"'\)]+)/i.test(val) || (searchQuery && val.toLowerCase().includes(searchQuery))) {
      const frag = document.createDocumentFragment();
      appendTextWithLinks(frag, val);
      tn.parentNode.replaceChild(frag, tn);
    }
  });
}

function buildViewContent(note, viewEl, readOnly) {
  viewEl.innerHTML = "";
  if (note.html && hasRichFormatting(note.html)) {
    viewEl.innerHTML = sanitizeRichHtml(note.html);
    viewEl.querySelectorAll("a").forEach(a => {
      a.className = "note-link";
      const href = a.getAttribute("href") || a.textContent || "";
      a.href = "#";
      a.addEventListener("click", (e) => {
        e.preventDefault();
        e.stopPropagation();
        if (href) post({ action: "openUrl", url: href });
      });
    });
    linkifyAndHighlightElement(viewEl);
    return;
  }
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
      pushUndoSnapshot();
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
      pushUndoSnapshot();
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
    if (card.querySelector(".note-editor")) return;
    const beforeSnap = snapshotState();
    viewEl.style.display = "none";
    const editor = document.createElement("div");
    editor.className = "note-editor";
    editor.contentEditable = "true";
    editor.spellcheck = false;
    editor.innerHTML = (note.html && hasRichFormatting(note.html))
      ? sanitizeRichHtml(note.html)
      : plainTextToEditHtml(note.text || "");
    const fmtBar = createFmtBar(editor);
    card.insertBefore(editor, viewEl);
    card.insertBefore(fmtBar, viewEl);
    setupRichEditor(editor, fmtBar);
    editor.focus();
    const sel = window.getSelection();
    if (sel) {
      const range = document.createRange();
      range.selectNodeContents(editor);
      range.collapse(false);
      sel.removeAllRanges();
      sel.addRange(range);
    }

    editor.addEventListener("input", () => {
      const cleanHtml = sanitizeRichHtml(editor.innerHTML);
      note.text = htmlToPlainText(cleanHtml);
      if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
      else delete note.html;
      scheduleSave();
      layoutCardMasonry();
    });
    const finishEdit = () => {
      if (!editor.parentNode) return;
      const cleanHtml = sanitizeRichHtml(editor.innerHTML);
      note.text = htmlToPlainText(cleanHtml);
      if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
      else delete note.html;
      editor.remove();
      fmtBar.remove();
      if (note.text.trim() === "") {
        pushUndoSnapshot(beforeSnap);
        const curIdx = notes.indexOf(note);
        if (curIdx !== -1) notes.splice(curIdx, 1);
        saveNow();
        renderNotes();
        return;
      }
      if (snapshotState() !== beforeSnap) {
        pushUndoSnapshot(beforeSnap);
      }
      buildViewContent(note, viewEl, false);
      viewEl.style.display = "";
      saveNow();
      layoutCardMasonry();
    };
    editor.addEventListener("blur", (e) => {
      if ((e.relatedTarget && fmtBar.contains(e.relatedTarget)) || snCtxMenu.classList.contains("open")) return;
      finishEdit();
    });
    editor.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        e.stopPropagation();
        editor.blur();
      }
    });
  };

  const deleteNoteObj = () => {
    const curIdx = notes.indexOf(note);
    if (curIdx === -1) return;
    pushUndoSnapshot();
    const removed = notes.splice(curIdx, 1)[0];
    trash.unshift(removed);
    if (trash.length > 50) trash.length = 50;
    saveNow();
    renderNotes();
    showUndoToast(removed, curIdx);
  };

  card._enterEdit = enterEdit;
  card._copyNote = () => post({ action: "copyItem", text: note.text || "" });
  card._deleteNote = deleteNoteObj;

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
      deleteNoteObj();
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

function layoutCardMasonry() {
  if (trashMode || viewMode !== "card") return;
  notesWrap.querySelectorAll(".note-card").forEach(card => {
    card.style.gridRowEnd = "auto";
    const h = card.getBoundingClientRect().height;
    card.style.gridRowEnd = "span " + Math.max(1, Math.ceil((h + 4) / 8));
  });
}

function fitQuickNoteHeight() {
  if (appRoot.classList.contains("collapsed")) return;
  requestAnimationFrame(() => {
    layoutCardMasonry();
    let extraH = 0;
    if (trashBar.classList.contains("open")) extraH += trashBar.offsetHeight + 7;
    if (searchBar.classList.contains("open")) extraH += searchBar.offsetHeight + 7;
    if (composerBox.classList.contains("open")) extraH += composerBox.offsetHeight + 7;
    const contentH = notesWrap.scrollHeight;
    const desired = Math.max(120, Math.min(480, 36 + 18 + extraH + contentH + 10));
    post({ action: "autoHeight", height: desired });
  });
}

window.addEventListener("resize", () => {
  requestAnimationFrame(layoutCardMasonry);
});

document.addEventListener("contextmenu", (e) => {
  e.preventDefault();
  closeCardMenu();
  closeEditorCtxMenu();

  const ceEl = e.target.closest("[contenteditable='true']");
  const targetInput = (e.target.tagName === "TEXTAREA" || e.target.tagName === "INPUT") ? e.target : ceEl;
  const targetCard = e.target.closest(".note-card");

  if (targetInput) {
    pendingCtxEl = targetInput;
    pendingCtxCard = null;
    pendingCtxSel = "";
    if (targetInput.isContentEditable) {
      const selStr = window.getSelection()?.toString() || "";
      const hasVal = (targetInput.innerText || "").trim().length > 0;
      openEditorCtxMenu(e.clientX, e.clientY, targetInput, selStr.length > 0, hasVal);
    } else {
      const s = targetInput.selectionStart ?? 0, end = targetInput.selectionEnd ?? 0;
      post({ action: "showCtxMenu", kind: "input", hasSel: end > s, hasVal: targetInput.value.length > 0 });
    }
  } else if (targetCard && !trashMode) {
    pendingCtxEl = null;
    pendingCtxCard = targetCard;
    pendingCtxSel = window.getSelection()?.toString() || "";
    post({ action: "showCtxMenu", kind: "card", hasSel: pendingCtxSel.length > 0, hasVal: true });
  } else {
    const selTxt = window.getSelection()?.toString() || "";
    if (!selTxt) return;
    pendingCtxEl = null;
    pendingCtxCard = null;
    pendingCtxSel = selTxt;
    post({ action: "showCtxMenu", kind: "text", hasSel: true, hasVal: true });
  }
});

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
  layoutCardMasonry();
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
  fitQuickNoteHeight();
}

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg) return;
  if (msg.type === "pasteText" && pendingCtxEl) {
    const el = pendingCtxEl;
    el.focus();
    if (el.isContentEditable) {
      document.execCommand("insertText", false, msg.text || "");
    } else {
      const s = el.selectionStart ?? el.value.length, end = el.selectionEnd ?? el.value.length;
      el.setSelectionRange(s, end);
      if (!document.execCommand("insertText", false, msg.text || "")) {
        el.setRangeText(msg.text || "", s, end, "end");
        el.dispatchEvent(new Event("input", { bubbles: true }));
      }
    }
    return;
  }
  if (msg.type === "ctxCmd") {
    if (msg.cmd === "cut" && pendingCtxEl) {
      if (pendingCtxEl.isContentEditable) {
        const selStr = window.getSelection()?.toString() || "";
        if (selStr) {
          post({ action: "copyItem", text: selStr });
          pendingCtxEl.focus();
          document.execCommand("delete");
        }
      } else {
        const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
        if (end > s) {
          post({ action: "copyItem", text: pendingCtxEl.value.slice(s, end) });
          pendingCtxEl.focus();
          pendingCtxEl.setSelectionRange(s, end);
          if (!document.execCommand("delete")) {
            pendingCtxEl.setRangeText("", s, end, "start");
            pendingCtxEl.dispatchEvent(new Event("input", { bubbles: true }));
          }
        }
      }
    } else if (msg.cmd === "copy" && pendingCtxEl) {
      if (pendingCtxEl.isContentEditable) {
        const selStr = window.getSelection()?.toString() || "";
        post({ action: "copyItem", text: selStr || htmlToPlainText(pendingCtxEl.innerHTML) });
      } else {
        const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
        post({ action: "copyItem", text: (end > s) ? pendingCtxEl.value.slice(s, end) : pendingCtxEl.value });
      }
    } else if (msg.cmd === "selectAll" && pendingCtxEl) {
      pendingCtxEl.focus();
      if (pendingCtxEl.isContentEditable) {
        document.execCommand("selectAll");
      } else {
        pendingCtxEl.select();
      }
    } else if (msg.cmd === "copySel" && pendingCtxSel) {
      post({ action: "copyItem", text: pendingCtxSel });
    } else if (msg.cmd === "cardEdit" && pendingCtxCard) {
      pendingCtxCard._enterEdit && pendingCtxCard._enterEdit();
    } else if (msg.cmd === "cardCopy" && pendingCtxCard) {
      pendingCtxCard._copyNote && pendingCtxCard._copyNote();
    } else if (msg.cmd === "cardDelete" && pendingCtxCard) {
      pendingCtxCard._deleteNote && pendingCtxCard._deleteNote();
    }
    return;
  }
  if (msg.type !== "state") return;
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  snTitle.textContent = msg.title || "Notes";
  appRoot.classList.toggle("collapsed", !!msg.collapsed);
  hdrCollapseIcon.innerHTML = msg.collapsed
    ? "<polyline points='6 9 12 15 18 9'/>"
    : "<polyline points='18 15 12 9 6 15'/>";
  hdrPinBtn.classList.toggle("active", !!msg.pinned);
  viewMode = (msg.viewMode === "card") ? "card" : "list";
  hdrViewBtn.classList.toggle("active", viewMode === "card");
  hdrViewIcon.innerHTML = (viewMode === "card")
    ? "<line x1='8' y1='6' x2='21' y2='6'/><line x1='8' y1='12' x2='21' y2='12'/><line x1='8' y1='18' x2='21' y2='18'/><line x1='3' y1='6' x2='3.01' y2='6'/><line x1='3' y1='12' x2='3.01' y2='12'/><line x1='3' y1='18' x2='3.01' y2='18'/>"
    : "<rect x='3' y='3' width='7' height='7' rx='1'/><rect x='14' y='3' width='7' height='7' rx='1'/><rect x='3' y='14' width='7' height='7' rx='1'/><rect x='14' y='14' width='7' height='7' rx='1'/>";
  hdrAddBtn.title = msg.addTip || "New note (Ctrl+N)";
  hdrSearchBtn.title = msg.searchTip || "Search (Ctrl+F)";
  hdrPinBtn.title = msg.pinTip || "Pin on top";
  hdrViewBtn.title = msg.viewTip || "Switch view";
  hdrTrashBtn.title = msg.trashTip || "Trash";
  hdrCollapseBtn.title = msg.collapseTip || "Collapse / Expand";
  hdrCloseBtn.title = msg.closeTip || "Close";
  composerInput.setAttribute("data-placeholder", msg.placeholder || "");
  searchInput.placeholder = msg.searchPlaceholder || "Search...";
  labelCopy = msg.cardCopy || "Copy";
  labelDelete = msg.cardDelete || "Delete";
  ctxLabels = {
    cut: msg.ctxCut || "Cut",
    copy: msg.ctxCopy || "Copy",
    paste: msg.ctxPaste || "Paste",
    selectAll: msg.ctxSelectAll || "Select all",
    edit: msg.ctxEdit || "Edit note"
  };
  labelDeletedToast = msg.deletedToast || "Moved to Trash";
  labelUndo = msg.undoLabel || "Undo";
  labelEmptySearch = msg.emptySearch || "No matching notes";
  trashTitle.textContent = msg.trashTitle || "Trash";
  labelTrashEmpty = msg.trashEmpty || "Trash is empty";
  labelTrashRestore = msg.trashRestore || "Restore";
  labelTrashDeletePerm = msg.trashDeletePerm || "Delete permanently";
  btnTrashClear.textContent = msg.trashClearAll || "Empty trash";
  btnTrashBack.textContent = msg.trashBack || "Back";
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
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}
