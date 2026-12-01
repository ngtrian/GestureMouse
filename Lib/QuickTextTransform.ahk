; QuickTextTransform.ahk - Biến đổi chữ nhanh tại chỗ (Floating Icon Bar) & Ghi chú nổi (Sticky Note) (AutoHotkey v2)
#Requires AutoHotkey v2.0

global QuickTextEnabled := 1
global QuickTextHotkey := "^!q"
global StickyNoteHotkey := "^!n"

global QT_BarGui := ""
global QT_BarHwnd := 0
global QT_BarVisible := false
global QT_CapturedText := ""
global QT_SavedClip := ""
global QT_TargetHwnd := 0
global QT_BtnTips := Map()
global QT_BtnMeta := Map()
global QT_LastTipHwnd := 0

global SN_Gui := ""
global SN_Hwnd := 0
global SN_HeaderBgCtrl := ""
global SN_TitleCtrl := ""
global SN_CopyBtn := ""
global SN_ClearBtn := ""
global SN_EditCtrl := ""
global SN_Collapsed := false
global SN_ExpandedH := 280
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
    OnMessage(0x0200, OnQTBarMouseMove)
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
    Send("^c")
    if (!ClipWait(0.35)) {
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
    global QT_BarGui, QT_BarHwnd, QT_BarVisible, QT_BtnTips, QT_BtnMeta, QT_LastTipHwnd

    CloseQuickTextBar()
    QT_BtnTips := Map()
    QT_BtnMeta := Map()
    QT_LastTipHwnd := 0

    isDark := (IsSet(LoadSettingsTheme) && LoadSettingsTheme() = "dark")
    bgColor := isDark ? "1E2028" : "FFFFFF"
    pillBg := isDark ? "2B2E3B" : "F1F5F9"
    pillHover := isDark ? "3B4254" : "E2E8F0"
    txtColor := isDark ? "F8FAFC" : "0F172A"
    accentBg := isDark ? "1E3A5F" : "DBEAFE"
    accentTxt := isDark ? "60A5FA" : "1D4ED8"
    borderColor := isDark ? 0x00443B34 : 0x00E8DFD5

    g := Gui("+AlwaysOnTop -Caption +ToolWindow", "QuickTextBar")
    g.BackColor := bgColor
    g.MarginX := 8
    g.MarginY := 8

    items := [
        { key: "1", label: "AA",  w: 40, accent: false, tip: L("QT_TipUpper"),    fn: (*) => ExecuteQuickTextAction(1) },
        { key: "2", label: "aa",  w: 40, accent: false, tip: L("QT_TipLower"),    fn: (*) => ExecuteQuickTextAction(2) },
        { key: "3", label: "Aa",  w: 40, accent: false, tip: L("QT_TipTitle"),    fn: (*) => ExecuteQuickTextAction(3) },
        { key: "4", label: "A.",  w: 40, accent: false, tip: L("QT_TipSentence"), fn: (*) => ExecuteQuickTextAction(4) },
        { key: "5", label: "Â→A", w: 48, accent: false, tip: L("QT_TipNoAccent"), fn: (*) => ExecuteQuickTextAction(5) },
        { key: "6", label: "✎+",  w: 44, accent: true,  tip: L("QT_TipNote"),     fn: (*) => ExecuteQuickTextAction(6) }
    ]

    for idx, it in items {
        bBg := it.accent ? accentBg : pillBg
        bTxt := it.accent ? accentTxt : txtColor
        g.SetFont("s9.5 w600 c" . bTxt, "Segoe UI")
        opts := (idx = 1 ? "xm ym " : "x+6 ym ") . "w" . it.w . " h30 Center +0x0200 Background" . bBg
        btn := g.AddText(opts, it.label)
        btn.OnEvent("Click", it.fn)
        try DllCall("SetWindowRgn", "Ptr", btn.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", it.w + 1, "Int", 31, "Int", 9, "Int", 9, "Ptr"), "Int", 1)
        QT_BtnTips[btn.Hwnd] := it.key . ". " . it.tip
        QT_BtnMeta[btn.Hwnd] := { ctrl: btn, normalBg: bBg, hoverBg: pillHover }
    }

    g.OnEvent("Escape", (*) => CloseQuickTextBar())
    g.Show("AutoSize Hide")
    g.GetPos(, , &gw, &gh)

    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt.Ptr)
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    px := Min(Max(mx - (gw // 2), waL + 8), waR - gw - 8)
    py := my - gh - 14
    if (py < waT + 8)
        py := Min(my + 20, waB - gh - 8)

    g.Show("x" . px . " y" . py)
    QT_BarGui := g
    QT_BarHwnd := g.Hwnd
    QT_BarVisible := true
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "UInt*", borderColor, "UInt", 4)

    SetQuickTextBarHotkeys(true)
    OnMessage(0x0006, OnQTBarActivate)
}

OnQTBarActivate(wParam, lParam, msg, hwnd) {
    global QT_BarHwnd, QT_BarVisible
    if (QT_BarVisible && hwnd = QT_BarHwnd && (wParam & 0xFFFF) = 0)
        SetTimer(CloseQuickTextBar, -10)
}

OnQTBarMouseMove(wParam, lParam, msg, hwnd) {
    global QT_BarVisible, QT_BtnTips, QT_BtnMeta, QT_LastTipHwnd
    if (!QT_BarVisible)
        return
    if (QT_BtnTips.Has(hwnd)) {
        if (QT_LastTipHwnd != hwnd) {
            if (QT_LastTipHwnd && QT_BtnMeta.Has(QT_LastTipHwnd)) {
                prev := QT_BtnMeta[QT_LastTipHwnd]
                try prev.ctrl.Opt("Background" . prev.normalBg)
                try prev.ctrl.Redraw()
            }
            QT_LastTipHwnd := hwnd
            if (QT_BtnMeta.Has(hwnd)) {
                cur := QT_BtnMeta[hwnd]
                try cur.ctrl.Opt("Background" . cur.hoverBg)
                try cur.ctrl.Redraw()
            }
            ToolTip(QT_BtnTips[hwnd])
        }
    } else if (QT_LastTipHwnd != 0) {
        if (QT_BtnMeta.Has(QT_LastTipHwnd)) {
            prev := QT_BtnMeta[QT_LastTipHwnd]
            try prev.ctrl.Opt("Background" . prev.normalBg)
            try prev.ctrl.Redraw()
        }
        QT_LastTipHwnd := 0
        ToolTip()
    }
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
    global QT_BarGui, QT_BarHwnd, QT_BarVisible, QT_LastTipHwnd
    SetQuickTextBarHotkeys(false)
    OnMessage(0x0006, OnQTBarActivate, 0)
    QT_BarVisible := false
    QT_LastTipHwnd := 0
    ToolTip()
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
    global SN_Gui, SN_Hwnd, SN_HeaderBgCtrl, SN_TitleCtrl, SN_CopyBtn, SN_ClearBtn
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
    bgColor := isDark ? "1E1F24" : "FFFDF2"
    hdrColor := isDark ? "2A2B32" : "F6EFC8"
    txtColor := isDark ? "F1F5F9" : "1F2937"
    mutedColor := isDark ? "94A3B8" : "6B7280"
    borderColor := isDark ? 0x00423A38 : 0x00C0DAE5

    SN_Collapsed := false
    g := Gui("+AlwaysOnTop -Caption +Resize +ToolWindow", L("SN_Title"))
    g.BackColor := bgColor
    g.MarginX := 0
    g.MarginY := 0

    initW := 340
    hdrH := 38

    ; Thanh tiêu đề phong cách macOS (không gắn SS_NOTIFY để không chặn click các nút phía trên)
    SN_HeaderBgCtrl := g.AddText("x0 y0 w" . initW . " h" . hdrH . " Background" . hdrColor, "")

    ; 3 nút traffic light (Đỏ: Đóng, Vàng: Thu gọn, Xanh: Sao chép nhanh)
    dotRed := g.AddText("x14 y13 w12 h12 BackgroundFF5F56", "")
    dotRed.OnEvent("Click", (*) => HideStickyNote())
    dotYellow := g.AddText("x34 y13 w12 h12 BackgroundFFBD2E", "")
    dotYellow.OnEvent("Click", ToggleStickyNoteCollapse)
    dotGreen := g.AddText("x54 y13 w12 h12 Background27C93F", "")
    dotGreen.OnEvent("Click", CopyStickyNote)

    for dot in [dotRed, dotYellow, dotGreen] {
        try DllCall("SetWindowRgn", "Ptr", dot.Hwnd, "Ptr", DllCall("CreateEllipticRgn", "Int", 0, "Int", 0, "Int", 13, "Int", 13, "Ptr"), "Int", 1)
    }

    g.SetFont("s9.5 w600 c" . txtColor, "Segoe UI")
    SN_TitleCtrl := g.AddText("x80 y10 w110 h18 Center Background" . hdrColor, L("SN_ShortTitle"))

    pillBtnBg := isDark ? "363842" : "EAE2BD"
    g.SetFont("s8.5 w600 c" . txtColor, "Segoe UI")
    SN_CopyBtn := g.AddText("x204 y8 w68 h22 Center +0x0200 Background" . pillBtnBg, L("SN_CopyBtn"))
    SN_CopyBtn.OnEvent("Click", CopyStickyNote)
    try DllCall("SetWindowRgn", "Ptr", SN_CopyBtn.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", 69, "Int", 23, "Int", 8, "Int", 8, "Ptr"), "Int", 1)

    SN_ClearBtn := g.AddText("x278 y8 w48 h22 Center +0x0200 Background" . pillBtnBg, L("SN_ClearBtn"))
    SN_ClearBtn.OnEvent("Click", ClearStickyNote)
    try DllCall("SetWindowRgn", "Ptr", SN_ClearBtn.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", 49, "Int", 23, "Int", 8, "Int", 8, "Ptr"), "Int", 1)

    g.SetFont("s10.5 c" . txtColor, "Segoe UI")
    SN_EditCtrl := g.AddEdit("x14 y48 w312 h222 Multi WantTab -E0x200 Background" . bgColor, txt)
    SN_EditCtrl.OnEvent("Change", OnStickyNoteEditChange)

    g.OnEvent("Size", OnStickyNoteResize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    initH := 284
    SN_ExpandedH := initH
    px := waR - initW - 24
    py := waB - initH - 28
    g.Show("x" . px . " y" . py . " w" . initW . " h" . initH)

    ; Bo góc & viền mảnh chuẩn Windows 11 / macOS
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "UInt*", borderColor, "UInt", 4)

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
    global SN_HeaderBgCtrl, SN_TitleCtrl, SN_CopyBtn, SN_ClearBtn, SN_EditCtrl, SN_Collapsed
    if (minMax = -1)
        return
    if (IsObject(SN_HeaderBgCtrl))
        SN_HeaderBgCtrl.Move(0, 0, width, 38)
    if (IsObject(SN_TitleCtrl))
        SN_TitleCtrl.Move(Max(74, (width - 110) // 2), 10, 110, 18)
    if (IsObject(SN_ClearBtn))
        SN_ClearBtn.Move(width - 60, 8, 48, 22)
    if (IsObject(SN_CopyBtn))
        SN_CopyBtn.Move(width - 134, 8, 68, 22)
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
