; QuickTextTransform.ahk - Biến đổi chữ nhanh tại chỗ (Floating Icon Bar) & Ghi chú nổi (Sticky Note) (AutoHotkey v2)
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
global SN_CopyBtn := ""
global SN_ClearBtn := ""
global SN_CollapseBtn := ""
global SN_CloseBtn := ""
global SN_EditCtrl := ""
global SN_Collapsed := false
global SN_ExpandedH := 300
global SN_IsVisible := false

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

ShowQuickTextBar() {
    global QT_BarGui, QT_BarHwnd, QT_BarVisible
    global QT_BarX, QT_BarY, QT_BarW, QT_BarH, QT_BtnRects, QT_HoverIdx

    CloseQuickTextBar()
    if (IsSet(EnsureMicGdip) && !EnsureMicGdip())
        return

    scale := A_ScreenDPI / 96.0
    padX := Round(9 * scale)
    padY := Round(7 * scale)
    gap := Round(6 * scale)
    btnH := Round(40 * scale)

    items := [
        { key: "1", label: "AA",  w: Round(48 * scale), accent: false, tip: L("QT_TipUpper") },
        { key: "2", label: "aa",  w: Round(48 * scale), accent: false, tip: L("QT_TipLower") },
        { key: "3", label: "Aa",  w: Round(48 * scale), accent: false, tip: L("QT_TipTitle") },
        { key: "4", label: "A.",  w: Round(48 * scale), accent: false, tip: L("QT_TipSentence") },
        { key: "5", label: "Â→A", w: Round(58 * scale), accent: false, tip: L("QT_TipNoAccent") },
        { key: "6", label: "✎+",  w: Round(50 * scale), accent: true,  tip: L("QT_TipNote") }
    ]

    QT_BtnRects := []
    curX := padX
    for idx, it in items {
        QT_BtnRects.Push({ idx: idx, x: curX, y: padY, w: it.w, h: btnH, key: it.key, label: it.label, accent: it.accent, tip: it.tip })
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
    ; Dời xích lên để không che dòng chữ đang chọn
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
    DllCall("ShowWindow", "Ptr", QT_BarHwnd, "Int", 5) ; SW_SHOW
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

    ; Nền pill GDI+ giống MicMute
    barPath := CreateMicRoundedRectPath(1.0, 1.0, w - 2.0, h - 2.0, 14.0 * scale)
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
        numCol := b.accent ? 0xFF93C5FD : 0xFF94A3B8
        lblCol := b.accent ? 0xFF7DD3FC : 0xFFF8FAFC

        bPath := CreateMicRoundedRectPath(b.x, b.y, b.w, b.h, 9.0 * scale)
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

        ; Icon / ký hiệu chính lớn ở giữa nút
        DrawQTCenteredText(pGraphics, b.label, b.x, b.y + 1.0 * scale, b.w - 4.0 * scale, b.h - 2.0 * scale, 12.2 * scale, 1, lblCol)
        ; Số nhỏ gọn ở góc trên phải
        DrawQTCenteredText(pGraphics, b.key, b.x + b.w - 13.0 * scale, b.y + 2.0 * scale, 11.0 * scale, 11.0 * scale, 6.2 * scale, 0, numCol)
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

DrawQTCenteredText(pGraphics, text, x, y, w, h, fontSize, isBold, argbColor) {
    pFamily := 0, pFont := 0, pFormat := 0, pBrush := 0
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFamily)
    if (!pFamily)
        return
    DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", isBold ? 1 : 0, "Int", 0, "Ptr*", &pFont)
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "Int", 0, "Ptr*", &pFormat)
    if (pFormat) {
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFormat, "Int", 1) ; Center
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFormat, "Int", 1) ; Middle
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
; GHI CHÚ NỔI (PINNED STICKY NOTE)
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
    global SN_EditCtrl, SN_IsVisible
    existing := (SN_IsVisible && IsObject(SN_EditCtrl)) ? SN_EditCtrl.Value : LoadStickyNoteText()
    sep := (existing != "" && SubStr(existing, -1) != "`n") ? "`r`n" : ""
    updated := existing . sep . txt
    SaveStickyNoteText(updated)
    ShowStickyNote(updated)
}

ToggleStickyNote() {
    global QuickTextEnabled, SN_Gui, SN_IsVisible
    if (!QuickTextEnabled)
        return
    if (SN_IsVisible && IsObject(SN_Gui)) {
        HideStickyNote()
    } else {
        ShowStickyNote()
    }
}

ShowStickyNote(overrideText := "") {
    global SN_Gui, SN_Hwnd, SN_HeaderBgCtrl, SN_TitleCtrl, SN_CopyBtn, SN_ClearBtn, SN_CollapseBtn, SN_CloseBtn
    global SN_EditCtrl, SN_Collapsed, SN_ExpandedH, SN_IsVisible

    txt := (overrideText != "") ? overrideText : LoadStickyNoteText()
    if (IsObject(SN_Gui)) {
        if (overrideText != "" && IsObject(SN_EditCtrl))
            SN_EditCtrl.Value := txt
        if (SN_Collapsed)
            ToggleStickyNoteCollapse()
        SN_Gui.Show()
        SN_IsVisible := true
        OnMessage(0x0201, OnSNLButtonDown)
        OnMessage(0x0006, OnSNActivate)
        return
    }

    isDark := (IsSet(LoadSettingsTheme) && LoadSettingsTheme() = "dark")
    bgColor := isDark ? "202020" : "FFFFFF"
    hdrColor := isDark ? "2B2B2B" : "F3F4F6"
    pillBtnBg := isDark ? "383838" : "E5E7EB"
    txtColor := isDark ? "F8FAFC" : "0F172A"
    mutedColor := isDark ? "CBD5E1" : "475569"
    borderColor := isDark ? 0x00404040 : 0x00D8D4D0

    SN_Collapsed := false
    g := Gui("+AlwaysOnTop -Caption +Resize +ToolWindow", L("SN_Title"))
    g.BackColor := bgColor
    g.MarginX := 0
    g.MarginY := 0

    initW := 360
    hdrH := 38

    ; Thanh tiêu đề phong cách Windows 11 (không gắn SS_NOTIFY để không chặn click các nút phía trên)
    SN_HeaderBgCtrl := g.AddText("x0 y0 w" . initW . " h" . hdrH . " Background" . hdrColor, "")

    g.SetFont("s9.5 w600 c" . txtColor, "Segoe UI")
    SN_TitleCtrl := g.AddText("x14 y10 w110 h18 Left Background" . hdrColor, L("SN_ShortTitle"))

    g.SetFont("s8.5 w600 c" . txtColor, "Segoe UI")
    SN_CopyBtn := g.AddText("x144 y8 w66 h22 Center +0x0200 Background" . pillBtnBg, L("SN_CopyBtn"))
    SN_CopyBtn.OnEvent("Click", CopyStickyNote)
    try DllCall("SetWindowRgn", "Ptr", SN_CopyBtn.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", 67, "Int", 23, "Int", 6, "Int", 6, "Ptr"), "Int", 1)

    SN_ClearBtn := g.AddText("x216 y8 w50 h22 Center +0x0200 Background" . pillBtnBg, L("SN_ClearBtn"))
    SN_ClearBtn.OnEvent("Click", ClearStickyNote)
    try DllCall("SetWindowRgn", "Ptr", SN_ClearBtn.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", 51, "Int", 23, "Int", 6, "Int", 6, "Ptr"), "Int", 1)

    g.SetFont("s9 c" . mutedColor, "Segoe UI")
    SN_CollapseBtn := g.AddText("x284 y7 w28 h24 Center +0x0200 Background" . hdrColor, "─")
    SN_CollapseBtn.OnEvent("Click", ToggleStickyNoteCollapse)

    SN_CloseBtn := g.AddText("x318 y7 w28 h24 Center +0x0200 Background" . hdrColor, "✕")
    SN_CloseBtn.OnEvent("Click", (*) => HideStickyNote())

    g.SetFont("s10.5 c" . txtColor, "Segoe UI")
    SN_EditCtrl := g.AddEdit("x14 y48 w332 h238 Multi WantTab -E0x200 Background" . bgColor, txt)
    SN_EditCtrl.OnEvent("Change", OnStickyNoteEditChange)

    g.OnEvent("Size", OnStickyNoteResize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    initH := 300
    SN_ExpandedH := initH
    px := waL + ((waR - waL - initW) // 2)
    py := waT + ((waB - waT - initH) // 2)
    g.Show("x" . px . " y" . py . " w" . initW . " h" . initH)

    ; Bo góc & viền mảnh chuẩn Windows 11
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "Int*", borderColor, "UInt", 4)

    SN_Gui := g
    SN_Hwnd := g.Hwnd
    SN_IsVisible := true
    OnMessage(0x0201, OnSNLButtonDown)
    OnMessage(0x0006, OnSNActivate)
}

OnSNLButtonDown(wParam, lParam, msg, hwnd) {
    global SN_Hwnd, SN_IsVisible
    if (!SN_IsVisible || !SN_Hwnd)
        return
    if (hwnd = SN_Hwnd) {
        y := (lParam >> 16) & 0xFFFF
        if (y <= 38)
            PostMessage(0x00A1, 2, 0, , "ahk_id " . SN_Hwnd)
    }
}

OnSNActivate(wParam, lParam, msg, hwnd) {
    global SN_Hwnd, SN_IsVisible
    if (SN_IsVisible && hwnd = SN_Hwnd && (wParam & 0xFFFF) = 0)
        SetTimer(HideStickyNote, -10)
}

OnStickyNoteEditChange(*) {
    SetTimer(FlushStickyNoteSave, -300)
}

FlushStickyNoteSave(*) {
    global SN_EditCtrl
    if (IsObject(SN_EditCtrl))
        SaveStickyNoteText(SN_EditCtrl.Value)
}

OnStickyNoteResize(guiObj, minMax, width, height) {
    global SN_HeaderBgCtrl, SN_TitleCtrl, SN_CopyBtn, SN_ClearBtn, SN_CollapseBtn, SN_CloseBtn, SN_EditCtrl, SN_Collapsed
    if (minMax = -1)
        return
    if (IsObject(SN_HeaderBgCtrl))
        SN_HeaderBgCtrl.Move(0, 0, width, 38)
    if (IsObject(SN_TitleCtrl))
        SN_TitleCtrl.Move(14, 10, 110, 18)
    if (IsObject(SN_CloseBtn))
        SN_CloseBtn.Move(width - 42, 7, 28, 24)
    if (IsObject(SN_CollapseBtn))
        SN_CollapseBtn.Move(width - 76, 7, 28, 24)
    if (IsObject(SN_ClearBtn))
        SN_ClearBtn.Move(width - 144, 8, 50, 22)
    if (IsObject(SN_CopyBtn))
        SN_CopyBtn.Move(width - 216, 8, 66, 22)
    if (!SN_Collapsed && IsObject(SN_EditCtrl)) {
        newW := Max(180, width - 28)
        newH := Max(80, height - 60)
        SN_EditCtrl.Move(14, 48, newW, newH)
    }
}

ToggleStickyNoteCollapse(*) {
    global SN_Gui, SN_EditCtrl, SN_Collapsed, SN_ExpandedH
    if (!IsObject(SN_Gui))
        return
    SN_Collapsed := !SN_Collapsed
    if (SN_Collapsed) {
        SN_Gui.GetPos(, , &gw, &gh)
        SN_ExpandedH := gh
        SN_EditCtrl.Visible := false
        SN_Gui.Show("h38")
    } else {
        SN_EditCtrl.Visible := true
        SN_Gui.Show("h" . Max(140, SN_ExpandedH))
    }
}

CopyStickyNote(*) {
    global SN_EditCtrl
    if (IsObject(SN_EditCtrl) && SN_EditCtrl.Value != "") {
        A_Clipboard := SN_EditCtrl.Value
        ToolTip(L("SN_Copied"))
        SetTimer(() => ToolTip(), -1000)
    }
}

ClearStickyNote(*) {
    global SN_EditCtrl
    if (IsObject(SN_EditCtrl)) {
        SN_EditCtrl.Value := ""
        SaveStickyNoteText("")
    }
}

HideStickyNote(*) {
    global SN_Gui, SN_IsVisible
    OnMessage(0x0201, OnSNLButtonDown, 0)
    OnMessage(0x0006, OnSNActivate, 0)
    FlushStickyNoteSave()
    if (IsObject(SN_Gui))
        SN_Gui.Hide()
    SN_IsVisible := false
}

CleanupQuickTextTransform(*) {
    CloseQuickTextBar()
    FlushStickyNoteSave()
}
