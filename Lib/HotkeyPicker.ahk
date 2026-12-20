#Requires AutoHotkey v2.0
; HotkeyPicker.ahk - Hộp thoại chọn phím tắt dùng chung (InputHook + Mouse + Conflict Check) & FormatHotkeyText

global HotkeyPickerGui  := 0
global hHotkeyPickerGui := 0
global HpOptions        := {}
global HpCaptured       := ""
global HpCapturing      := false
global HpPendingMod     := ""
global HpInputHook      := ""
global HpPreviewCtrl    := 0
global HpConflictCtrl   := 0

global InlineHpCapturing  := false
global InlineHpOptions    := {}
global InlineHpPendingMod := ""
global InlineHpInputHook  := ""
global InlineHpCaptured   := ""

; Chuyển đổi chuỗi phím tắt AHK (vd: ^!t, #!m, RCtrl, XButton1) sang dạng dễ đọc
FormatHotkeyText(hk) {
    static sideNames := Map(
        "RCtrl", "Right Ctrl", "LCtrl", "Left Ctrl",
        "RShift", "Right Shift", "LShift", "Left Shift",
        "RAlt", "Right Alt", "LAlt", "Left Alt",
        "LWin", "Left Win", "RWin", "Right Win",
        "Escape", "Esc",
        "Up", "↑", "Down", "↓", "Left", "←", "Right", "→",
        "WheelUp", "Wheel Up", "WheelDown", "Wheel Down"
    )

    if (hk = "")
        return (IsSet(L) && L is Func) ? L("AOT_NoHotkey") : "Chưa gán"
    if (sideNames.Has(hk))
        return sideNames[hk]

    res := ""
    if (InStr(hk, "#"))
        res .= "Win + "
    if (InStr(hk, "^"))
        res .= "Ctrl + "
    if (InStr(hk, "!"))
        res .= "Alt + "
    if (InStr(hk, "+"))
        res .= "Shift + "

    keyPart := RegExReplace(hk, "^[*~$#!^+<>]+", "")
    if (sideNames.Has(keyPart))
        keyPart := sideNames[keyPart]
    else if (keyPart = "vkC0" || keyPart = "SC029" || keyPart = "``")
        keyPart := "``"
    else if (StrLen(keyPart) = 1)
        keyPart := StrUpper(keyPart)
    return res . keyPart
}

; Chuẩn hóa chuỗi phím tắt để so sánh trùng lặp
NormalizeHotkeyForCompare(hk) {
    if (hk = "")
        return ""
    norm := RegExReplace(hk, "^[*~$<>]+", "")
    norm := StrLower(norm)
    norm := StrReplace(norm, "vkc0", "``")
    norm := StrReplace(norm, "sc029", "``")
    return norm
}

; Kiểm tra phím tắt có trùng với tính năng khác đang bật hay không
CheckHotkeyConflict(hk, excludeId := "") {
    global AOTEnabled, AOTHotkey, MicMuteEnabled, MicMuteHotkey, MicPttHotkey, ScreenOffEnabled, ScreenOffHotkey
    global AppWinSwitchEnabled, AppWinSwitchHotkey, AppWinSwitchBackHotkey
    global WinMinRestoreEnabled, WinMinimizeHotkey, WinRestoreHotkey
    global MiniApp_Settings, MiniAppDashHotkey

    norm := NormalizeHotkeyForCompare(hk)
    if (norm = "")
        return ""

    hasL := (IsSet(L) && L is Func)

    if (excludeId != "aot" && IsSet(AOTEnabled) && AOTEnabled && IsSet(AOTHotkey) && AOTHotkey != "") {
        if (NormalizeHotkeyForCompare(AOTHotkey) = norm)
            return hasL ? L("Set_GroupAOT") : "Always On Top"
    }
    if (excludeId != "screenoff" && excludeId != "screenOff" && IsSet(ScreenOffEnabled) && ScreenOffEnabled && IsSet(ScreenOffHotkey) && ScreenOffHotkey != "") {
        if (NormalizeHotkeyForCompare(ScreenOffHotkey) = norm)
            return hasL ? L("Set_GroupScreenOff") : "Quick Screen Off"
    }
    if (excludeId != "mic_toggle" && excludeId != "micToggle" && IsSet(MicMuteEnabled) && MicMuteEnabled && IsSet(MicMuteHotkey) && MicMuteHotkey != "") {
        if (NormalizeHotkeyForCompare(MicMuteHotkey) = norm) {
            lbl := hasL ? L("Mic_ToggleHkLbl") : "Mute Microphone"
            return RTrim(lbl, ": ")
        }
    }
    if (excludeId != "mic_ptt" && excludeId != "micPtt" && IsSet(MicMuteEnabled) && MicMuteEnabled && IsSet(MicPttHotkey) && MicPttHotkey != "") {
        if (NormalizeHotkeyForCompare(MicPttHotkey) = norm) {
            lbl := hasL ? L("Mic_PttHkLbl") : "Push-to-Talk"
            return RTrim(lbl, ": ")
        }
    }
    if (excludeId != "appwinswitch_fwd" && excludeId != "awsFwd" && IsSet(AppWinSwitchEnabled) && AppWinSwitchEnabled && IsSet(AppWinSwitchHotkey) && AppWinSwitchHotkey != "") {
        if (NormalizeHotkeyForCompare(AppWinSwitchHotkey) = norm)
            return hasL ? L("Set_GroupAppWinSwitch") : "App Window Switcher"
    }
    if (excludeId != "appwinswitch_back" && excludeId != "awsBack" && IsSet(AppWinSwitchEnabled) && AppWinSwitchEnabled && IsSet(AppWinSwitchBackHotkey) && AppWinSwitchBackHotkey != "") {
        if (NormalizeHotkeyForCompare(AppWinSwitchBackHotkey) = norm)
            return hasL ? L("Set_GroupAppWinSwitch") : "App Window Switcher"
    }
    if (excludeId != "winmin" && excludeId != "winMin" && IsSet(WinMinRestoreEnabled) && WinMinRestoreEnabled && IsSet(WinMinimizeHotkey) && WinMinimizeHotkey != "") {
        if (NormalizeHotkeyForCompare(WinMinimizeHotkey) = norm)
            return hasL ? L("Set_GroupWinMinRestore") : "Minimize & Restore Window"
    }
    if (excludeId != "winrestore" && excludeId != "winRest" && IsSet(WinMinRestoreEnabled) && WinMinRestoreEnabled && IsSet(WinRestoreHotkey) && WinRestoreHotkey != "") {
        if (NormalizeHotkeyForCompare(WinRestoreHotkey) = norm)
            return hasL ? L("Set_GroupWinMinRestore") : "Minimize & Restore Window"
    }
    if (excludeId != "lockCenter" && IsSet(LockCenterHotkey) && LockCenterHotkey != "") {
        if (NormalizeHotkeyForCompare(LockCenterHotkey) = norm)
            return hasL ? L("LC_Title") : "Lock Center"
    }
    if (excludeId != "miniAppDash" && IsSet(MiniApp_Settings) && MiniApp_Settings.enabled && IsSet(MiniAppDashHotkey) && MiniAppDashHotkey != "") {
        if (NormalizeHotkeyForCompare(MiniAppDashHotkey) = norm)
            return hasL ? L("Set_GroupMiniApps") : "Mini Apps"
    }
    return ""
}

; Mở hộp thoại chọn phím tắt dùng chung
; opts: { id, title, prompt, current, default, allowSingleModifier, allowMouse, allowClear, onSave }
ShowHotkeyPickerDialog(opts) {
    global hSettingsGui, HotkeyPickerGui, hHotkeyPickerGui, HpOptions, HpCaptured, HpCapturing
    global HpPendingMod, HpInputHook, HpPreviewCtrl, HpConflictCtrl

    if (hHotkeyPickerGui && WinExist(hHotkeyPickerGui)) {
        WinActivate(hHotkeyPickerGui)
        return
    }

    HpOptions := IsObject(opts) ? opts : {}
    SuspendAppHotkeysForPicker()

    hasSettings := (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui))
    if (hasSettings)
        DllCall("EnableWindow", "Ptr", hSettingsGui, "Int", 0)

    HpCaptured   := HpOptions.HasProp("current") ? HpOptions.current : ""
    HpPendingMod := ""
    HpCapturing  := true

    hasL := (IsSet(L) && L is Func)
    titleText  := (HpOptions.HasProp("title") && HpOptions.title != "") ? HpOptions.title : (hasL ? L("AOT_ChangeHotkeyBtn") : "Đổi phím tắt")
    promptText := (HpOptions.HasProp("prompt") && HpOptions.prompt != "") ? HpOptions.prompt : (hasL ? L("Mic_HotkeyPrompt") : "")
    allowClear := HpOptions.HasProp("allowClear") ? HpOptions.allowClear : true

    ownerOpt := hasSettings ? " +Owner" hSettingsGui : ""
    HotkeyPickerGui := Gui("-MaximizeBox -MinimizeBox" ownerOpt, titleText)
    hHotkeyPickerGui := HotkeyPickerGui.Hwnd
    if (IsSet(SetGuiYellowIcon) && SetGuiYellowIcon is Func)
        SetGuiYellowIcon(hHotkeyPickerGui)
    HotkeyPickerGui.BackColor := "FFFFFF"

    HotkeyPickerGui.SetFont("s9 Norm c555555", "Segoe UI")
    HotkeyPickerGui.AddText("x16 y12 w388 h32", promptText)

    HotkeyPickerGui.SetFont("s10.5 Bold c005FB8", "Segoe UI")
    previewW := allowClear ? 354 : 388
    HpPreviewCtrl := HotkeyPickerGui.AddEdit("x16 y46 w" previewW " h28 ReadOnly Center", FormatHotkeyText(HpCaptured))
    if (allowClear) {
        HotkeyPickerGui.SetFont("s10 Norm c666666", "Segoe UI")
        btnClear := HotkeyPickerGui.AddButton("x374 y46 w30 h28", "✕")
        btnClear.OnEvent("Click", OnHpClear)
    }

    HotkeyPickerGui.SetFont("s8.5 Norm cD97706", "Segoe UI")
    HpConflictCtrl := HotkeyPickerGui.AddText("x16 y78 w388 h18", "")

    HotkeyPickerGui.SetFont("s9.5 Norm c222222", "Segoe UI")
    btnSave := HotkeyPickerGui.AddButton("x16 y104 w86 h26 Default", "OK")
    btnSave.OnEvent("Click", OnHpSave)

    resetLbl := hasL ? L("Mic_ResetBtn") : "Đặt lại mặc định"
    btnReset := HotkeyPickerGui.AddButton("x108 y104 w144 h26", resetLbl)
    btnReset.OnEvent("Click", OnHpReset)

    closeLbl := hasL ? L("Set_Close") : "Đóng"
    btnClose := HotkeyPickerGui.AddButton("x318 y104 w86 h26", closeLbl)
    btnClose.OnEvent("Click", CloseHotkeyPickerDlg)

    HotkeyPickerGui.OnEvent("Close", CloseHotkeyPickerDlg)
    HotkeyPickerGui.OnEvent("Escape", CloseHotkeyPickerDlg)

    HotkeyPickerGui.Show("w420 h142 Center")
    UpdateHpPreviewAndConflict()

    HpInputHook := InputHook("L0")
    HpInputHook.KeyOpt("{All}", "N S")
    HpInputHook.OnKeyDown := OnHpKeyDown
    HpInputHook.OnKeyUp   := OnHpKeyUp
    HpInputHook.Start()

    OnMessage(0x0006, OnHpActivate)
    if (!HpOptions.HasProp("allowMouse") || HpOptions.allowMouse) {
        OnMessage(0x0207, OnHpMouseBtn) ; WM_MBUTTONDOWN
        OnMessage(0x020B, OnHpMouseBtn) ; WM_XBUTTONDOWN
    }
}

UpdateHpPreviewAndConflict() {
    global HpCaptured, HpOptions, HpPreviewCtrl, HpConflictCtrl
    if (HpPreviewCtrl)
        HpPreviewCtrl.Value := FormatHotkeyText(HpCaptured)

    excludeId := HpOptions.HasProp("id") ? HpOptions.id : ""
    conflictWith := CheckHotkeyConflict(HpCaptured, excludeId)
    if (HpConflictCtrl) {
        if (conflictWith != "") {
            warnPrefix := (IsSet(L) && L is Func) ? L("Hk_ConflictWarn") : "⚠ Trùng phím tắt với: "
            HpConflictCtrl.Value := warnPrefix . conflictWith
        } else {
            HpConflictCtrl.Value := ""
        }
    }
}

SuspendAppHotkeysForPicker() {
    global AOTHotkey, MicMuteRegToggleHk, MicMuteRegPttDownHk, MicMuteRegPttUpHk, ScreenOffRegHk
    global AppWinSwitchRegFwdHk, AppWinSwitchRegBackHk, WinMinRegHk, WinRestRegHk, LockCenterRegHk, MiniAppDashRegHk
    if (IsSet(AOTHotkey) && AOTHotkey != "")
        try Hotkey(AOTHotkey, , "Off")
    if (IsSet(MicMuteRegToggleHk) && MicMuteRegToggleHk != "")
        try Hotkey(MicMuteRegToggleHk, , "Off")
    if (IsSet(MicMuteRegPttDownHk) && MicMuteRegPttDownHk != "")
        try Hotkey(MicMuteRegPttDownHk, , "Off")
    if (IsSet(MicMuteRegPttUpHk) && MicMuteRegPttUpHk != "")
        try Hotkey(MicMuteRegPttUpHk, , "Off")
    if (IsSet(ScreenOffRegHk) && ScreenOffRegHk != "")
        try Hotkey(ScreenOffRegHk, , "Off")
    if (IsSet(AppWinSwitchRegFwdHk) && AppWinSwitchRegFwdHk != "")
        try Hotkey(AppWinSwitchRegFwdHk, , "Off")
    if (IsSet(AppWinSwitchRegBackHk) && AppWinSwitchRegBackHk != "")
        try Hotkey(AppWinSwitchRegBackHk, , "Off")
    if (IsSet(WinMinRegHk) && WinMinRegHk != "")
        try Hotkey(WinMinRegHk, , "Off")
    if (IsSet(WinRestRegHk) && WinRestRegHk != "")
        try Hotkey(WinRestRegHk, , "Off")
    if (IsSet(LockCenterRegHk) && LockCenterRegHk != "")
        try Hotkey(LockCenterRegHk, , "Off")
    if (IsSet(MiniAppDashRegHk) && MiniAppDashRegHk != "")
        try Hotkey(MiniAppDashRegHk, , "Off")
}

RestoreAppHotkeysAfterPicker() {
    if (IsSet(ApplyAOTHotkey) && ApplyAOTHotkey is Func)
        ApplyAOTHotkey()
    if (IsSet(ApplyMicMuteHotkey) && ApplyMicMuteHotkey is Func)
        ApplyMicMuteHotkey()
    if (IsSet(ApplyScreenOffHotkey) && ApplyScreenOffHotkey is Func)
        ApplyScreenOffHotkey()
    if (IsSet(ApplyAppWindowSwitcherHotkeys) && ApplyAppWindowSwitcherHotkeys is Func)
        ApplyAppWindowSwitcherHotkeys()
    if (IsSet(ApplyMinimizeRestoreHotkeys) && ApplyMinimizeRestoreHotkeys is Func)
        ApplyMinimizeRestoreHotkeys()
    if (IsSet(ApplyLockCenterHotkey) && ApplyLockCenterHotkey is Func)
        ApplyLockCenterHotkey()
    if (IsSet(ApplyAudioSwitchHotkey) && ApplyAudioSwitchHotkey is Func)
        ApplyAudioSwitchHotkey()
    if (IsSet(ApplyQuickTextHotkeys) && ApplyQuickTextHotkeys is Func)
        ApplyQuickTextHotkeys()
    if (IsSet(ApplyMiniAppDashHotkey) && ApplyMiniAppDashHotkey is Func)
        ApplyMiniAppDashHotkey()
}

OnHpActivate(wParam, lParam, msg, hwnd) {
    global hHotkeyPickerGui, HpCapturing, HpInputHook
    if (!HpCapturing || !hHotkeyPickerGui || hwnd != hHotkeyPickerGui || !IsObject(HpInputHook))
        return
    if ((wParam & 0xFFFF) = 0)
        HpInputHook.Stop()
    else
        HpInputHook.Start()
}

HpGetSideModifierFromVK(vk) {
    static vkMap := Map(
        91, "LWin", 92, "RWin",
        160, "LShift", 161, "RShift",
        162, "LCtrl",  163, "RCtrl",
        164, "LAlt",   165, "RAlt"
    )
    return vkMap.Has(vk) ? vkMap[vk] : ""
}

HpGetCurrentModsPrefix() {
    mods := ""
    if (GetKeyState("Ctrl", "P"))
        mods .= "^"
    if (GetKeyState("Alt", "P"))
        mods .= "!"
    if (GetKeyState("Shift", "P"))
        mods .= "+"
    if (GetKeyState("LWin", "P") || GetKeyState("RWin", "P"))
        mods .= "#"
    return mods
}

OnHpKeyDown(ih, vk, sc) {
    global hHotkeyPickerGui, HpCaptured, HpCapturing, HpOptions, HpPendingMod
    if (!HpCapturing || !hHotkeyPickerGui || !WinActive(hHotkeyPickerGui))
        return

    modName := HpGetSideModifierFromVK(vk)
    if (modName != "") {
        if (HpOptions.HasProp("allowSingleModifier") && HpOptions.allowSingleModifier)
            HpPendingMod := modName
        return
    }

    HpPendingMod := ""
    if (vk = 27) { ; Esc để đóng
        SetTimer(CloseHotkeyPickerDlg, -1)
        return
    }

    keyName := GetKeyName(Format("vk{:02X}", vk))
    if (keyName = "")
        keyName := GetKeyName(Format("sc{:03X}", sc))
    if (keyName = "")
        return

    HpCaptured := HpGetCurrentModsPrefix() . keyName
    UpdateHpPreviewAndConflict()
}

OnHpKeyUp(ih, vk, sc) {
    global hHotkeyPickerGui, HpCaptured, HpCapturing, HpOptions, HpPendingMod
    if (!HpCapturing || !hHotkeyPickerGui)
        return
    if (!HpOptions.HasProp("allowSingleModifier") || !HpOptions.allowSingleModifier)
        return

    modName := HpGetSideModifierFromVK(vk)
    if (modName != "" && HpPendingMod != "" && modName = HpPendingMod) {
        HpPendingMod := ""
        HpCaptured := modName
        UpdateHpPreviewAndConflict()
    }
}

OnHpMouseBtn(wParam, lParam, msg, hwnd) {
    global hHotkeyPickerGui, HpCaptured, HpCapturing, HpPendingMod
    if (!HpCapturing || !hHotkeyPickerGui)
        return
    if (hwnd != hHotkeyPickerGui && !DllCall("IsChild", "Ptr", hHotkeyPickerGui, "Ptr", hwnd))
        return

    HpPendingMod := ""
    btnName := ""
    if (msg = 0x0207) {
        btnName := "MButton"
    } else if (msg = 0x020B) {
        xBtn := (wParam >> 16) & 0xFFFF
        btnName := (xBtn = 1) ? "XButton1" : (xBtn = 2 ? "XButton2" : "")
    }
    if (btnName = "")
        return

    HpCaptured := HpGetCurrentModsPrefix() . btnName
    UpdateHpPreviewAndConflict()
    return 0
}

OnHpReset(*) {
    global HpPendingMod, HpCaptured, HpOptions
    HpPendingMod := ""
    HpCaptured := HpOptions.HasProp("default") ? HpOptions.default : ""
    UpdateHpPreviewAndConflict()
}

OnHpClear(*) {
    global HpPendingMod, HpCaptured
    HpPendingMod := ""
    HpCaptured := ""
    UpdateHpPreviewAndConflict()
}

OnHpSave(*) {
    global HpOptions, HpCaptured
    if (IsObject(HpOptions) && HpOptions.HasProp("onSave") && IsObject(HpOptions.onSave))
        HpOptions.onSave.Call(HpCaptured)
    CloseHotkeyPickerDlg()
}

CloseHotkeyPickerDlg(*) {
    global hSettingsGui, HotkeyPickerGui, hHotkeyPickerGui, HpCapturing, HpPendingMod, HpInputHook
    global HpPreviewCtrl, HpConflictCtrl

    HpCapturing  := false
    HpPendingMod := ""
    if (IsObject(HpInputHook)) {
        HpInputHook.Stop()
        HpInputHook := ""
    }
    OnMessage(0x0006, OnHpActivate, 0)
    OnMessage(0x0207, OnHpMouseBtn, 0)
    OnMessage(0x020B, OnHpMouseBtn, 0)

    if (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui)) {
        DllCall("EnableWindow", "Ptr", hSettingsGui, "Int", 1)
        WinActivate(hSettingsGui)
    }
    if (HotkeyPickerGui) {
        HotkeyPickerGui.Destroy()
        HotkeyPickerGui  := 0
        hHotkeyPickerGui := 0
        HpPreviewCtrl    := 0
        HpConflictCtrl   := 0
    }
    RestoreAppHotkeysAfterPicker()
}

; ========================================================
; INLINE HOTKEY RECORDING (KHÔNG CẦN MỞ CỬA SỔ MỚI)
; ========================================================
StartInlineHotkeyCapture(opts) {
    global InlineHpCapturing, InlineHpOptions, InlineHpPendingMod, InlineHpInputHook, InlineHpCaptured, hSettingsGui

    if (InlineHpCapturing)
        StopInlineHotkeyCapture(true)

    InlineHpOptions    := IsObject(opts) ? opts : {}
    InlineHpCaptured   := InlineHpOptions.HasProp("current") ? InlineHpOptions.current : ""
    InlineHpPendingMod := ""
    InlineHpCapturing  := true
    SuspendAppHotkeysForPicker()

    InlineHpInputHook := InputHook("L0")
    InlineHpInputHook.KeyOpt("{All}", "N S")
    InlineHpInputHook.OnKeyDown := OnInlineHpKeyDown
    InlineHpInputHook.OnKeyUp   := OnInlineHpKeyUp
    InlineHpInputHook.Start()

    OnMessage(0x0006, OnInlineHpActivate)
    if (!InlineHpOptions.HasProp("allowMouse") || InlineHpOptions.allowMouse)
        ToggleInlineMouseHotkeys(true)

    NotifyInlineHpPreview()
}

NotifyInlineHpPreview() {
    global InlineHpCapturing, InlineHpOptions, InlineHpCaptured
    if (!InlineHpCapturing)
        return
    id := InlineHpOptions.HasProp("id") ? InlineHpOptions.id : ""
    conflictWith := CheckHotkeyConflict(InlineHpCaptured, id)
    if (InlineHpOptions.HasProp("onPreview") && IsObject(InlineHpOptions.onPreview))
        InlineHpOptions.onPreview.Call(id, FormatHotkeyText(InlineHpCaptured), InlineHpCaptured, conflictWith)
}

SetInlineHotkeyValue(newHk) {
    global InlineHpCapturing, InlineHpPendingMod, InlineHpCaptured
    if (!InlineHpCapturing)
        return
    InlineHpPendingMod := ""
    InlineHpCaptured := newHk
    NotifyInlineHpPreview()
}

CommitInlineHotkeyCapture() {
    global InlineHpCapturing, InlineHpCaptured
    if (!InlineHpCapturing)
        return
    StopInlineHotkeyCapture(false, InlineHpCaptured)
}

IsSettingsWindowForeground() {
    global hSettingsGui
    if (!IsSet(hSettingsGui) || !hSettingsGui)
        return false
    return (WinActive("ahk_id " hSettingsGui) || DllCall("GetForegroundWindow", "Ptr") = hSettingsGui)
}

ToggleInlineMouseHotkeys(enable) {
    global InlineHpCapturing
    HotIf((*) => InlineHpCapturing && IsSettingsWindowForeground())
    for btn in ["*MButton", "*XButton1", "*XButton2", "*WheelUp", "*WheelDown"] {
        try Hotkey(btn, OnInlineHpMouseHotkey, enable ? "On" : "Off")
    }
    HotIf()
}

StopInlineHotkeyCapture(cancelled := false, capturedHk := "") {
    global InlineHpCapturing, InlineHpOptions, InlineHpPendingMod, InlineHpInputHook

    if (!InlineHpCapturing)
        return

    InlineHpCapturing  := false
    InlineHpPendingMod := ""
    if (IsObject(InlineHpInputHook)) {
        InlineHpInputHook.Stop()
        InlineHpInputHook := ""
    }
    OnMessage(0x0006, OnInlineHpActivate, 0)
    ToggleInlineMouseHotkeys(false)

    opts := InlineHpOptions
    InlineHpOptions := {}
    RestoreAppHotkeysAfterPicker()

    conflictWith := ""
    id := opts.HasProp("id") ? opts.id : ""
    if (!cancelled) {
        if (opts.HasProp("onSave") && IsObject(opts.onSave))
            opts.onSave.Call(capturedHk)
        conflictWith := CheckHotkeyConflict(capturedHk, id)
    }
    if (opts.HasProp("onDone") && IsObject(opts.onDone))
        opts.onDone.Call(id, cancelled, conflictWith)
}

CancelInlineHotkeyCapture(*) {
    StopInlineHotkeyCapture(true)
}

OnInlineHpActivate(wParam, lParam, msg, hwnd) {
    global hSettingsGui, InlineHpCapturing
    if (!InlineHpCapturing || !IsSet(hSettingsGui) || !hSettingsGui || hwnd != hSettingsGui)
        return
    if ((wParam & 0xFFFF) = 0)
        SetTimer(CheckInlineHpStillActive, -50)
}

CheckInlineHpStillActive() {
    global InlineHpCapturing
    if (InlineHpCapturing && !IsSettingsWindowForeground())
        StopInlineHotkeyCapture(true)
}

OnInlineHpKeyDown(ih, vk, sc) {
    global InlineHpCapturing, InlineHpOptions, InlineHpPendingMod, InlineHpCaptured
    if (!InlineHpCapturing || !IsSettingsWindowForeground())
        return

    modName := HpGetSideModifierFromVK(vk)
    if (modName != "") {
        if (InlineHpOptions.HasProp("allowSingleModifier") && InlineHpOptions.allowSingleModifier)
            InlineHpPendingMod := modName
        return
    }

    InlineHpPendingMod := ""
    if (vk = 27) { ; Esc để hủy ghi
        SetTimer(() => StopInlineHotkeyCapture(true), -1)
        return
    }

    keyName := GetKeyName(Format("vk{:02X}", vk))
    if (keyName = "")
        keyName := GetKeyName(Format("sc{:03X}", sc))
    if (keyName = "")
        return

    captured := HpGetCurrentModsPrefix() . keyName
    if (InlineHpOptions.HasProp("previewOnly") && InlineHpOptions.previewOnly) {
        InlineHpCaptured := captured
        SetTimer(NotifyInlineHpPreview, -1)
    } else {
        SetTimer(() => StopInlineHotkeyCapture(false, captured), -1)
    }
}

OnInlineHpKeyUp(ih, vk, sc) {
    global InlineHpCapturing, InlineHpOptions, InlineHpPendingMod, InlineHpCaptured
    if (!InlineHpCapturing)
        return
    if (!InlineHpOptions.HasProp("allowSingleModifier") || !InlineHpOptions.allowSingleModifier)
        return

    modName := HpGetSideModifierFromVK(vk)
    if (modName != "" && InlineHpPendingMod != "" && modName = InlineHpPendingMod) {
        InlineHpPendingMod := ""
        if (InlineHpOptions.HasProp("previewOnly") && InlineHpOptions.previewOnly) {
            InlineHpCaptured := modName
            SetTimer(NotifyInlineHpPreview, -1)
        } else {
            SetTimer(() => StopInlineHotkeyCapture(false, modName), -1)
        }
    }
}

OnInlineHpMouseHotkey(ThisHotkey) {
    global InlineHpCapturing, InlineHpPendingMod, InlineHpOptions, InlineHpCaptured
    if (!InlineHpCapturing)
        return
    InlineHpPendingMod := ""
    btnName := RegExReplace(ThisHotkey, "^\*")
    captured := HpGetCurrentModsPrefix() . btnName
    if (InlineHpOptions.HasProp("previewOnly") && InlineHpOptions.previewOnly) {
        InlineHpCaptured := captured
        SetTimer(NotifyInlineHpPreview, -1)
    } else {
        SetTimer(() => StopInlineHotkeyCapture(false, captured), -1)
    }
}
