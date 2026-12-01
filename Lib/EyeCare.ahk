; EyeCare.ahk - Nhắc nghỉ mắt thông minh theo quy tắc 20-20-20 (AutoHotkey v2)
#Requires AutoHotkey v2.0

global EyeCareEnabled := 0
global EyeCareWorkMinutes := 20
global EyeCareBreakSeconds := 20
global EyeCareDimScreen := 0

global EyeCareWorkElapsedSec := 0
global EyeCareBreakRemaining := 0
global EyeCareBannerGui := ""
global EyeCareBannerTxt := ""
global EyeCareDimGui := ""
global EyeCareDimTxt := ""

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
    global EyeCareBannerGui, EyeCareBannerTxt

    CloseEyeCareBreakUI()
    EyeCareBreakRemaining := EyeCareBreakSeconds

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
    g.BackColor := "1E222A"
    g.MarginX := 16
    g.MarginY := 12

    g.SetFont("s10 Bold c38BDF8", "Segoe UI")
    g.AddText("xm ym w280", "👁 " . L("Eye_BannerTitle"))
    g.SetFont("s9 cE2E8F0", "Segoe UI")
    EyeCareBannerTxt := g.AddText("xm y+5 w280", Format(L("Eye_BannerSub"), EyeCareBreakRemaining))

    g.SetFont("s9", "Segoe UI")
    btnNow := g.AddButton("xm y+10 w115 h28", L("Eye_BreakNowBtn"))
    btnNow.OnEvent("Click", StartEyeCareBreakNow)
    btnSnooze := g.AddButton("x+8 yp w115 h28", L("Eye_SnoozeBtn"))
    btnSnooze.OnEvent("Click", SnoozeEyeCareBreak)

    g.Show("AutoSize NoActivate Hide")
    g.GetPos(, , &gw, &gh)
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    px := waR - gw - 20
    py := waB - gh - 24
    g.Show("x" . px . " y" . py . " NoActivate")

    EyeCareBannerGui := g
    try DllCall("SetWindowRgn", "Ptr", g.Hwnd, "Ptr", DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", gw + 1, "Int", gh + 1, "Int", 14, "Int", 14, "Ptr"), "Int", 1)

    SetTimer(EyeCareBreakCountdownTick, 1000)
}

StartEyeCareBreakNow(*) {
    global EyeCareDimScreen, EyeCareBreakRemaining, EyeCareBannerGui
    global EyeCareDimGui, EyeCareDimTxt

    if (!EyeCareDimScreen)
        return

    if (IsObject(EyeCareBannerGui)) {
        try EyeCareBannerGui.Destroy()
        EyeCareBannerGui := ""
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
    global EyeCareBreakRemaining, EyeCareBannerTxt, EyeCareDimTxt
    EyeCareBreakRemaining -= 1
    if (EyeCareBreakRemaining <= 0) {
        CloseEyeCareBreakUI()
        return
    }
    msg := Format(L("Eye_BannerSub"), EyeCareBreakRemaining)
    if (IsObject(EyeCareBannerTxt))
        try EyeCareBannerTxt.Text := msg
    if (IsObject(EyeCareDimTxt))
        try EyeCareDimTxt.Text := msg
}

CloseEyeCareBreakUI(*) {
    global EyeCareBannerGui, EyeCareBannerTxt, EyeCareDimGui, EyeCareDimTxt
    SetTimer(EyeCareBreakCountdownTick, 0)
    if (IsObject(EyeCareBannerGui)) {
        try EyeCareBannerGui.Destroy()
        EyeCareBannerGui := ""
    }
    EyeCareBannerTxt := ""
    if (IsObject(EyeCareDimGui)) {
        try EyeCareDimGui.Destroy()
        EyeCareDimGui := ""
    }
    EyeCareDimTxt := ""
}

CleanupEyeCare(*) {
    SetTimer(CheckEyeCareWorkTick, 0)
    CloseEyeCareBreakUI()
}
