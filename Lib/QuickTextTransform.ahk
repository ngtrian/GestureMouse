; QuickTextTransform.ahk - Thanh chữ nhanh (GDI+) & Ghi chú nổi hiện đại (WebView2) (AutoHotkey v2)
#Requires AutoHotkey v2.0

global QuickTextEnabled := 1
global QuickTextHotkey := "^!q"
global StickyNoteHotkey := "^!n"
global QuickTranslateHotkey := "^!d"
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
global SN_AutoHide := true
global SN_AutoColor := true
global SN_ViewMode := "list"
global SN_TrashOpen := false
global SN_SettingsOpen := false
global SN_BackupAuto := false
global SN_BackupDir := ""
global SN_BackupLastTime := ""
global SN_BackupLastFile := ""
global SN_BackupLastSize := ""
global SN_BackupLastNotes := 0
global SN_BackupLastImages := 0
global SN_BackupDirty := false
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
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey, QuickTranslateHotkey
    global QuickTextButtons, TR_SourceLang, TR_TargetLang, TR_AutoSaveLang, TR_LastW, TR_LastH
    global SN_Pinned, SN_AutoHide, SN_AutoColor, SN_ViewMode, SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH
    global SN_BackupAuto, SN_BackupDir, SN_BackupLastTime, SN_BackupLastFile, SN_BackupLastSize, SN_BackupLastNotes, SN_BackupLastImages

    QuickTextEnabled := 1
    QuickTextHotkey := "^!q"
    StickyNoteHotkey := "^!n"
    QuickTranslateHotkey := "^!d"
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
    try QuickTranslateHotkey := RegRead(regKey, "QuickTranslateHotkey")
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
    try SN_AutoHide := RegRead(regKey, "SN_AutoHide") ? true : false
    try {
        vAc := RegRead(regKey, "SN_AutoColor")
        if (vAc != "")
            SN_AutoColor := vAc ? true : false
    }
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
    try SN_BackupAuto := RegRead(regKey, "SN_BackupAuto") ? true : false
    try {
        vBd := RegRead(regKey, "SN_BackupDir")
        if (vBd != "")
            SN_BackupDir := vBd
    }
    try {
        vBlt := RegRead(regKey, "SN_BackupLastTime")
        if (vBlt != "")
            SN_BackupLastTime := vBlt
    }
    try {
        vBlf := RegRead(regKey, "SN_BackupLastFile")
        if (vBlf != "")
            SN_BackupLastFile := vBlf
    }
    try {
        vBls := RegRead(regKey, "SN_BackupLastSize")
        if (vBls != "")
            SN_BackupLastSize := vBls
    }
    try SN_BackupLastNotes := Integer(RegRead(regKey, "SN_BackupLastNotes"))
    try SN_BackupLastImages := Integer(RegRead(regKey, "SN_BackupLastImages"))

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
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey, QuickTranslateHotkey, QuickTextButtons
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(QuickTextEnabled ? 1 : 0, "REG_DWORD", regKey, "QuickTextEnabled")
    try RegWrite(QuickTextHotkey, "REG_SZ", regKey, "QuickTextHotkey")
    try RegWrite(StickyNoteHotkey, "REG_SZ", regKey, "StickyNoteHotkey")
    try RegWrite(QuickTranslateHotkey, "REG_SZ", regKey, "QuickTranslateHotkey")
    try RegWrite(QuickTextButtons, "REG_SZ", regKey, "QuickTextButtons")
}

SaveStickyNoteWinState() {
    global SN_Pinned, SN_AutoHide, SN_AutoColor, SN_ViewMode, SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH
    global SN_BackupAuto, SN_BackupDir, SN_BackupLastTime, SN_BackupLastFile, SN_BackupLastSize, SN_BackupLastNotes, SN_BackupLastImages
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(SN_Pinned ? 1 : 0, "REG_DWORD", regKey, "SN_Pinned")
    try RegWrite(SN_AutoHide ? 1 : 0, "REG_DWORD", regKey, "SN_AutoHide")
    try RegWrite(SN_AutoColor ? 1 : 0, "REG_DWORD", regKey, "SN_AutoColor")
    try RegWrite(SN_ViewMode, "REG_SZ", regKey, "SN_ViewMode")
    try RegWrite(SN_LastX, "REG_DWORD", regKey, "SN_X")
    try RegWrite(SN_LastY, "REG_DWORD", regKey, "SN_Y")
    try RegWrite(SN_LastWidth, "REG_DWORD", regKey, "SN_W")
    try RegWrite(SN_LastExpandedH, "REG_DWORD", regKey, "SN_H")
}

SaveStickyNoteBackupPrefs() {
    global SN_BackupAuto, SN_BackupDir, SN_BackupLastTime, SN_BackupLastFile, SN_BackupLastSize, SN_BackupLastNotes, SN_BackupLastImages
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(SN_BackupAuto ? 1 : 0, "REG_DWORD", regKey, "SN_BackupAuto")
    try RegWrite(SN_BackupDir, "REG_SZ", regKey, "SN_BackupDir")
    try RegWrite(SN_BackupLastTime, "REG_SZ", regKey, "SN_BackupLastTime")
    try RegWrite(SN_BackupLastFile, "REG_SZ", regKey, "SN_BackupLastFile")
    try RegWrite(SN_BackupLastSize, "REG_SZ", regKey, "SN_BackupLastSize")
    try RegWrite(SN_BackupLastNotes, "REG_DWORD", regKey, "SN_BackupLastNotes")
    try RegWrite(SN_BackupLastImages, "REG_DWORD", regKey, "SN_BackupLastImages")
}

ApplyQuickTextHotkeys() {
    global AllHotkeysEnabled, QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey, QuickTranslateHotkey
    static regQtHk := ""
    static regSnHk := ""
    static regTrHk := ""

    if (regQtHk != "") {
        try Hotkey(regQtHk, QuickTextHotkeyHandler, "Off")
        regQtHk := ""
    }
    if (regSnHk != "") {
        try Hotkey(regSnHk, StickyNoteHotkeyHandler, "Off")
        regSnHk := ""
    }
    if (regTrHk != "") {
        try Hotkey(regTrHk, QuickTranslateHotkeyHandler, "Off")
        regTrHk := ""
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
        if (QuickTranslateHotkey != "") {
            try {
                Hotkey(QuickTranslateHotkey, QuickTranslateHotkeyHandler, "On")
                regTrHk := QuickTranslateHotkey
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

QuickTranslateHotkeyHandler(*) {
    Send("{Blind}{vkE8}")
    ToggleQuickTranslatePopup()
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

SN_ExtractRawJsonStr(json, key, startPos := 1, &nextPos := 0) {
    nextPos := 0
    if !RegExMatch(json, '"' . key . '"\s*:\s*"', &km, startPos)
        return ""
    i := km.Pos + km.Len
    nextQ := InStr(json, '"', , i)
    nextBs := InStr(json, "\", , i)
    if (nextQ && (!nextBs || nextQ < nextBs)) {
        nextPos := nextQ + 1
        return SubStr(json, i, nextQ - i)
    }
    len := StrLen(json)
    esc := false
    rawStart := i
    while (i <= len) {
        ch := SubStr(json, i, 1)
        if (esc) {
            esc := false
        } else if (ch = "\") {
            esc := true
        } else if (ch = '"') {
            nextPos := i + 1
            return SN_DecodeJsonString(SubStr(json, rawStart, i - rawStart))
        }
        i += 1
    }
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


ShowWebCtxMenu(wv, kind, hasSel, hasVal, isQuickNote := false, isPinned := false, hasImg := false) {
    global QT_CtxMenuOpen
    if (!IsObject(wv))
        return
    m := Menu()
    if (kind = "input" || kind = "richInput") {
        if (kind = "richInput") {
            m.Add(L("SN_FmtBold"), (*) => PostWebCtxCmd(wv, "fmt:bold"))
            m.Add(L("SN_FmtItalic"), (*) => PostWebCtxCmd(wv, "fmt:italic"))
            m.Add(L("SN_FmtUnderline"), (*) => PostWebCtxCmd(wv, "fmt:underline"))
            m.Add(L("SN_FmtList"), (*) => PostWebCtxCmd(wv, "fmt:insertUnorderedList"))
            m.Add(L("SN_FmtCheckbox"), (*) => PostWebCtxCmd(wv, "fmt:insertCheckbox"))
            m.Add()
        }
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
    } else if (kind = "image" && isQuickNote) {
        m.Add(L("SN_CtxCopyImg"), (*) => PostWebCtxCmd(wv, "copyImg"))
    } else if (kind = "card" && isQuickNote) {
        if (hasImg)
            m.Add(L("SN_CtxCopyImg"), (*) => PostWebCtxCmd(wv, "copyImg"))
        if (hasSel)
            m.Add(L("SN_CtxCopy"), (*) => PostWebCtxCmd(wv, "copySel"))
        m.Add(L("SN_CtxEdit"), (*) => PostWebCtxCmd(wv, "cardEdit"))
        m.Add(isPinned ? L("SN_CardUnpin") : L("SN_CardPin"), (*) => PostWebCtxCmd(wv, "cardPin"))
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


CleanupQuickTextTransform(*) {
    global SN_Gui, SN_WV, TR_Gui, TR_WV
    CloseQuickTextBar()
    SetTimer(CheckStickyNoteFocus, 0)
    SetTimer(CheckTranslatePopupFocus, 0)
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    if (IsSet(SN_FlushPendingBackup))
        SN_FlushPendingBackup()
    if (IsObject(TR_WV)) {
        try TR_WV.Close()
        TR_WV := ""
    }
    if (IsObject(TR_Gui)) {
        try TR_Gui.Destroy()
        TR_Gui := ""
    }
    if (IsObject(SN_WV)) {
        try SN_WV.Close()
        SN_WV := ""
    }
    if (IsObject(SN_Gui)) {
        try SN_Gui.Destroy()
        SN_Gui := ""
    }
    if (IsSet(SN_IconBig) && SN_IconBig) {
        try DllCall("DestroyIcon", "Ptr", SN_IconBig)
        SN_IconBig := 0
    }
    if (IsSet(SN_IconSmall) && SN_IconSmall) {
        try DllCall("DestroyIcon", "Ptr", SN_IconSmall)
        SN_IconSmall := 0
    }
}
