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
global QT_LastTipHwnd := 0

global SN_Gui := ""
global SN_Hwnd := 0
global SN_EditCtrl := ""
global SN_CollapseBtn := ""
global SN_Collapsed := false
global SN_ExpandedH := 260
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
    Send("{Blind}{vkE8}")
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
    global QT_BarGui, QT_BarHwnd, QT_BarVisible, QT_BtnTips, QT_LastTipHwnd

    CloseQuickTextBar()
    QT_BtnTips := Map()
    QT_LastTipHwnd := 0

    g := Gui("+AlwaysOnTop -Caption +ToolWindow", "QuickTextBar")
    g.BackColor := "1E222A"
    g.MarginX := 8
    g.MarginY := 7
    g.SetFont("s10 Bold cF8FAFC", "Segoe UI")

    items := [
        { key: "1", label: "AA",  tip: L("QT_TipUpper"),    fn: (*) => ExecuteQuickTextAction(1) },
        { key: "2", label: "aa",  tip: L("QT_TipLower"),    fn: (*) => ExecuteQuickTextAction(2) },
        { key: "3", label: "Aa",  tip: L("QT_TipTitle"),    fn: (*) => ExecuteQuickTextAction(3) },
        { key: "4", label: "A.",  tip: L("QT_TipSentence"), fn: (*) => ExecuteQuickTextAction(4) },
        { key: "5", label: "A~",  tip: L("QT_TipNoAccent"), fn: (*) => ExecuteQuickTextAction(5) },
        { key: "6", label: "+📝", tip: L("QT_TipNote"),     fn: (*) => ExecuteQuickTextAction(6) }
    ]

    for idx, it in items {
        opts := (idx = 1 ? "xm ym " : "x+5 ym ") . "w38 h30"
        btn := g.AddButton(opts, it.label)
        btn.OnEvent("Click", it.fn)
        QT_BtnTips[btn.Hwnd] := it.key . ". " . it.tip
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
    try DllCall("SetWindowRgn", "Ptr", g.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", gw + 1, "Int", gh + 1, "Int", 12, "Int", 12, "Ptr"), "Int", 1)

    SetQuickTextBarHotkeys(true)
    OnMessage(0x0006, OnQTBarActivate)
}

OnQTBarActivate(wParam, lParam, msg, hwnd) {
    global QT_BarHwnd, QT_BarVisible
    if (QT_BarVisible && hwnd = QT_BarHwnd && (wParam & 0xFFFF) = 0)
        SetTimer(CloseQuickTextBar, -10)
}

OnQTBarMouseMove(wParam, lParam, msg, hwnd) {
    global QT_BarVisible, QT_BtnTips, QT_LastTipHwnd
    if (!QT_BarVisible)
        return
    if (QT_BtnTips.Has(hwnd)) {
        if (QT_LastTipHwnd != hwnd) {
            QT_LastTipHwnd := hwnd
            ToolTip(QT_BtnTips[hwnd])
        }
    } else if (QT_LastTipHwnd != 0) {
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
    global SN_Gui, SN_Hwnd, SN_EditCtrl, SN_CollapseBtn, SN_Collapsed, SN_ExpandedH, SN_IsVisible

    txt := (overrideText != "") ? overrideText : LoadStickyNoteText()
    if (IsObject(SN_Gui)) {
        if (overrideText != "" && IsObject(SN_EditCtrl))
            SN_EditCtrl.Value := txt
        if (SN_Collapsed)
            ToggleStickyNoteCollapse()
        SN_Gui.Show()
        SN_IsVisible := true
        return
    }

    SN_Collapsed := false
    g := Gui("+AlwaysOnTop +Resize +ToolWindow -MaximizeBox -MinimizeBox", L("SN_Title"))
    g.BackColor := "1F242D"
    g.MarginX := 10
    g.MarginY := 8
    g.SetFont("s9 cE2E8F0", "Segoe UI")

    btnCopy := g.AddButton("xm ym w64 h24", L("SN_CopyBtn"))
    btnCopy.OnEvent("Click", CopyStickyNote)
    btnClear := g.AddButton("x+6 ym w60 h24", L("SN_ClearBtn"))
    btnClear.OnEvent("Click", ClearStickyNote)
    SN_CollapseBtn := g.AddButton("x+6 ym w32 h24", "▴")
    SN_CollapseBtn.OnEvent("Click", ToggleStickyNoteCollapse)

    g.SetFont("s10 cF8FAFC", "Segoe UI")
    SN_EditCtrl := g.AddEdit("xm y+8 w300 h210 Multi WantTab Background282E3A", txt)
    SN_EditCtrl.OnEvent("Change", OnStickyNoteEditChange)

    g.OnEvent("Size", OnStickyNoteResize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    g.Show("AutoSize Hide")
    g.GetPos(, , &gw, &gh)
    SN_ExpandedH := gh
    px := waR - gw - 24
    py := waB - gh - 28
    g.Show("x" . px . " y" . py)

    SN_Gui := g
    SN_Hwnd := g.Hwnd
    SN_IsVisible := true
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
    global SN_EditCtrl, SN_Collapsed
    if (minMax = -1 || SN_Collapsed || !IsObject(SN_EditCtrl))
        return
    newW := Max(180, width - 20)
    newH := Max(80, height - 48)
    SN_EditCtrl.Move(, , newW, newH)
}

ToggleStickyNoteCollapse(*) {
    global SN_Gui, SN_EditCtrl, SN_CollapseBtn, SN_Collapsed, SN_ExpandedH
    if (!IsObject(SN_Gui))
        return
    SN_Collapsed := !SN_Collapsed
    if (SN_Collapsed) {
        SN_Gui.GetPos(, , &gw, &gh)
        SN_ExpandedH := gh
        SN_EditCtrl.Visible := false
        SN_CollapseBtn.Text := "▾"
        SN_Gui.Show("h38")
    } else {
        SN_EditCtrl.Visible := true
        SN_CollapseBtn.Text := "▴"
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

HideStickyNote() {
    global SN_Gui, SN_IsVisible
    FlushStickyNoteSave()
    if (IsObject(SN_Gui))
        SN_Gui.Hide()
    SN_IsVisible := false
}

CleanupQuickTextTransform(*) {
    CloseQuickTextBar()
    FlushStickyNoteSave()
}
