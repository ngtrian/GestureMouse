; Settings.ahk - Giao diện Cài đặt WebView2 (AutoHotkey v2)
#Requires AutoHotkey v2.0

global SettingsGui := ""
global SettingsWV := ""
global SettingsInitialTab := "general"
global SettingsWebReady := false
global SettingsTheme := "system"

LoadSettingsTheme() {
    try {
        val := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "SettingsTheme")
        if (val = "light" || val = "dark" || val = "system")
            return val
    }
    return "system"
}

ResolveSettingsIsDark(theme := "") {
    if (theme = "")
        theme := LoadSettingsTheme()
    if (theme = "dark")
        return true
    if (theme = "light")
        return false
    return IsSystemDarkMode()
}

OpenSettings(tab := "general") {
    global SettingsGui, SettingsWV, hSettingsGui, SettingsInitialTab, SettingsWebReady, SettingsTheme

    SetTimer(CleanupSettingsWebView, 0)
    SettingsInitialTab := tab
    SettingsTheme := LoadSettingsTheme()
    isDark := ResolveSettingsIsDark(SettingsTheme)

    if (IsObject(SettingsGui) && hSettingsGui && DllCall("IsWindow", "Ptr", hSettingsGui)) {
        ApplySettingsWindowTheme(hSettingsGui, isDark)
        if (IsObject(SettingsWV))
            SettingsWV.SetVisible(true)
        SettingsGui.Show("w980 h680 Center")
        WinActivate("ahk_id " . hSettingsGui)
        if (SettingsWebReady)
            PushSettingsState(tab, false, false)
        return
    }

    _CreateSettingsHost(isDark, true)
}

PrewarmSettingsWebView() {
    global SettingsGui, hSettingsGui, SettingsTheme
    if (IsObject(SettingsGui) && hSettingsGui && DllCall("IsWindow", "Ptr", hSettingsGui))
        return
    SettingsTheme := LoadSettingsTheme()
    isDark := ResolveSettingsIsDark(SettingsTheme)
    _CreateSettingsHost(isDark, false)
}

_CreateSettingsHost(isDark, showNow := true) {
    global SettingsGui, SettingsWV, hSettingsGui, SettingsWebReady

    SettingsWebReady := false
    SettingsGui := Gui("+Resize +MinSize820x560", "GestureMouse - " . L("Set_Title"))
    SettingsGui.BackColor := isDark ? "181a20" : "f5f6fa"
    hSettingsGui := SettingsGui.Hwnd
    SetGuiYellowIcon(hSettingsGui)
    ApplySettingsWindowTheme(hSettingsGui, isDark)

    SettingsGui.OnEvent("Size", OnSettingsGuiSize)
    SettingsGui.OnEvent("Close", OnSettingsGuiClose)
    SettingsGui.OnEvent("Escape", OnSettingsGuiClose)

    SettingsGui.Show(showNow ? "w980 h680 Center" : "w980 h680 Center Hide")

    try {
        bgArgb := isDark ? 0xFF181A20 : 0xFFF5F6FA
        SettingsWV := WebView2Host(SettingsGui, "", OnSettingsWebViewReady, bgArgb)
        SettingsWV.OnMessage := OnSettingsWebMessage
        if (!showNow)
            SettingsWV.SetVisible(false)
    } catch as err {
        if (showNow)
            MsgBox("Không thể khởi tạo WebView2: " . err.Message, "GestureMouse", "Iconx")
    }
}

IsSystemDarkMode() {
    try {
        val := RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme")
        return (val = 0)
    } catch {
        return false
    }
}

ApplySettingsWindowTheme(hwnd, isDark) {
    if (!hwnd)
        return
    try {
        darkVal := isDark ? 1 : 0
        if (DllCall("Dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 20, "Int*", &darkVal, "UInt", 4, "Int") != 0)
            DllCall("Dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 19, "Int*", &darkVal, "UInt", 4, "Int")

        if (VerCompare(A_OSVersion, "10.0.22000") >= 0) {
            ; Đồng bộ màu thanh tiêu đề với nền header (#181a20 / #f3f5f9) ở dạng COLORREF 0x00BBGGRR
            captionColor := isDark ? 0x00201A18 : 0x00F9F5F3
            DllCall("Dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 35, "UInt*", &captionColor, "UInt", 4, "Int")
        }
    }
}

OnSettingsWebViewReady(wv) {
    global hSettingsGui
    if (hSettingsGui && !DllCall("IsWindowVisible", "Ptr", hSettingsGui))
        wv.SetVisible(false)
    htmlPath := A_ScriptDir . "\ui\settings.html"
    if (!FileExist(htmlPath))
        htmlPath := A_ScriptDir . "\..\V2\ui\settings.html"

    if (FileExist(htmlPath)) {
        fileUrl := "file:///" . StrReplace(htmlPath, "\", "/")
        wv.Navigate(fileUrl)
    } else {
        wv.NavigateToString("<html><body style='font-family:Segoe UI;padding:24px;'><h2>settings.html not found</h2></body></html>")
    }
}

OnSettingsGuiSize(guiObj, minMax, width, height) {
    global SettingsWV
    if (minMax = -1)
        return
    if (IsObject(SettingsWV))
        SettingsWV.Resize()
}

OnSettingsGuiClose(guiObj) {
    global SettingsWV
    if (IsObject(SettingsWV))
        SettingsWV.SetVisible(false)
    guiObj.Hide()
    SetTimer(CleanupSettingsWebView, -180000) ; Tự giải phóng WebView2 sau 3 phút ẩn để tiết kiệm RAM
    return true ; Ngăn hủy cửa sổ để lần mở lại tức thì
}

CleanupSettingsWebView() {
    global SettingsWV, SettingsGui, hSettingsGui, SettingsWebReady
    SetTimer(CleanupSettingsWebView, 0)
    SettingsWebReady := false
    if (IsObject(SettingsWV)) {
        SettingsWV.Close()
        SettingsWV := ""
    }
    if (IsObject(SettingsGui)) {
        try SettingsGui.Destroy()
        SettingsGui := ""
    }
    hSettingsGui := 0
}

UpdateSettingsWebViewLang() {
    global SettingsWebReady, SettingsGui
    if (IsObject(SettingsGui))
        SettingsGui.Title := "GestureMouse - " . L("Set_Title")
    if (SettingsWebReady)
        PushSettingsState("", true, false)
}

SyncSettingsWebViewState() {
    global SettingsWebReady
    if (SettingsWebReady)
        PushSettingsState("", false, false)
}

PushSettingsState(tab := "", includeStrings := false, includeMicDevices := false) {
    global SettingsWV, CurrentLang, GestureScrollEnabled, ScrollStyle
    global AppVersion, AppReleaseDate, SettingsInitialTab
    global MoveResizeEnabled, MoveResizeModifier, MoveResizeDisableGameMode, MoveResizeShowOSD
    global AOTEnabled, AOTBorderEnabled, AOTHotkey, AOTPinnedWindows
    global WinMinRestoreEnabled, WinMinRestoreTrackManual, WinMinimizeHotkey, WinRestoreHotkey
    global AppWinSwitchEnabled, AppWinSwitchShowPreview, AppWinSwitchHotkey, AppWinSwitchBackHotkey
    global MicMuteEnabled, MicMuteHotkey, MicPttHotkey, MicPttInvert, MicMuteReleaseDelay
    global MicMuteAllDevices, MicTargetDeviceId, MicMuteOsdEnabled, MicMuteOsdDuration, MicMuteBadgeEnabled, MicMuteBeepEnabled
    global ScreenOffEnabled, ScreenOffHotkey
    global PopupBlockerEnabled, PopupPickHotkey
    global lockKeyboardEnabled, mouseLockEnabled, autoLockIdleEnabled, autoLockIdleMinutes
    global preventSleep, preventScreenOff, windowsLogonOnly, alwaysShowLockToast
    global allowSpace, allowMedia, allowNav, allowMouseMove, allowMouseWheel

    if (!IsObject(SettingsWV))
        return

    activeTab := (tab != "") ? tab : SettingsInitialTab
    priv := A_IsAdmin ? "admin" : (HasUIAccessOrAdmin() ? "uiaccess" : "standard")
    autoStart := IsAutoStartEnabled() ? "true" : "false"
    gestEnabled := GestureScrollEnabled ? "true" : "false"
    ver := (IsSet(AppVersion) && AppVersion != "") ? AppVersion : "1.1.0"
    relDate := (IsSet(AppReleaseDate) && AppReleaseDate != "") ? AppReleaseDate : "03/11/2026"
    stringsProp := includeStrings ? ('"strings":' . GetLangJson() . ',') : ""

    aotHkTxt := (AOTHotkey != "") ? FormatAOTHotkeyText(AOTHotkey) : L("AOT_NoHotkey")
    winMinHkTxt := (WinMinimizeHotkey != "") ? FormatHotkeyText(WinMinimizeHotkey) : L("AOT_NoHotkey")
    winRestHkTxt := (WinRestoreHotkey != "") ? FormatHotkeyText(WinRestoreHotkey) : L("AOT_NoHotkey")
    awsFwdTxt := (AppWinSwitchHotkey != "") ? FormatAppWinSwitchHotkeyText(AppWinSwitchHotkey) : L("AOT_NoHotkey")
    awsBackTxt := (AppWinSwitchBackHotkey != "") ? FormatAppWinSwitchHotkeyText(AppWinSwitchBackHotkey) : L("AOT_NoHotkey")
    micToggleTxt := (MicMuteHotkey != "") ? FormatMicHotkeyText(MicMuteHotkey) : L("AOT_NoHotkey")
    micPttTxt := (MicPttHotkey != "") ? FormatMicHotkeyText(MicPttHotkey) : L("AOT_NoHotkey")
    screenOffTxt := (ScreenOffHotkey != "") ? FormatScreenOffHotkeyText(ScreenOffHotkey) : L("AOT_NoHotkey")
    popupPickTxt := (PopupPickHotkey != "") ? FormatPopupPickHotkeyText(PopupPickHotkey) : L("AOT_NoHotkey")
    aotCount := IsObject(AOTPinnedWindows) ? AOTPinnedWindows.Count : 0

    micDevsProp := ""
    if (includeMicDevices) {
        micDevsJson := "["
        firstDev := true
        for dev in GetCaptureDevices() {
            if (!firstDev)
                micDevsJson .= ","
            firstDev := false
            micDevsJson .= '{"id":"' . EscapeJsonStr(dev.id) . '","name":"' . EscapeJsonStr(dev.name) . '","isDefault":' . (dev.isDefault ? "true" : "false") . '}'
        }
        micDevsJson .= "]"
        micDevsProp := '"micDevices":' . micDevsJson . ','
    }
    micModeVal := MicMuteAllDevices ? "__ALL__" : (MicTargetDeviceId != "" ? MicTargetDeviceId : "__DEFAULT__")

    payload := '{'
        . '"type":"init",'
        . '"lang":"' . EscapeJsonStr(CurrentLang) . '",'
        . '"theme":"' . EscapeJsonStr(LoadSettingsTheme()) . '",'
        . '"activeTab":"' . EscapeJsonStr(activeTab) . '",'
        . stringsProp
        . '"state":{'
            . '"autoStart":' . autoStart . ','
            . '"privilege":"' . priv . '",'
            . '"gestureEnabled":' . gestEnabled . ','
            . '"scrollStyle":' . Integer(ScrollStyle) . ','
            . '"appVersion":"' . EscapeJsonStr(ver) . '",'
            . '"appReleaseDate":"' . EscapeJsonStr(relDate) . '",'
            . '"mrEnabled":' . (MoveResizeEnabled ? "true" : "false") . ','
            . '"mrModifier":"' . EscapeJsonStr(MoveResizeModifier) . '",'
            . '"mrGameMode":' . (MoveResizeDisableGameMode ? "true" : "false") . ','
            . '"mrOsd":' . (MoveResizeShowOSD ? "true" : "false") . ','
            . '"aotEnabled":' . (AOTEnabled ? "true" : "false") . ','
            . '"aotBorder":' . (AOTBorderEnabled ? "true" : "false") . ','
            . '"aotHotkey":"' . EscapeJsonStr(aotHkTxt) . '",'
            . '"aotPinnedCount":' . aotCount . ','
            . '"winMinEnabled":' . (WinMinRestoreEnabled ? "true" : "false") . ','
            . '"winMinTrackManual":' . (WinMinRestoreTrackManual ? "true" : "false") . ','
            . '"winMinHotkey":"' . EscapeJsonStr(winMinHkTxt) . '",'
            . '"winRestHotkey":"' . EscapeJsonStr(winRestHkTxt) . '",'
            . '"awsEnabled":' . (AppWinSwitchEnabled ? "true" : "false") . ','
            . '"awsPreview":' . (AppWinSwitchShowPreview ? "true" : "false") . ','
            . '"awsFwdHotkey":"' . EscapeJsonStr(awsFwdTxt) . '",'
            . '"awsBackHotkey":"' . EscapeJsonStr(awsBackTxt) . '",'
            . '"micEnabled":' . (MicMuteEnabled ? "true" : "false") . ','
            . '"micToggleHotkey":"' . EscapeJsonStr(micToggleTxt) . '",'
            . '"micPttHotkey":"' . EscapeJsonStr(micPttTxt) . '",'
            . '"micPttInvert":' . (MicPttInvert ? "true" : "false") . ','
            . '"micReleaseDelay":' . Integer(MicMuteReleaseDelay) . ','
            . '"micDeviceVal":"' . EscapeJsonStr(micModeVal) . '",'
            . micDevsProp
            . '"micOsdEnabled":' . (MicMuteOsdEnabled ? "true" : "false") . ','
            . '"micOsdDuration":' . Integer(MicMuteOsdDuration) . ','
            . '"micBadgeEnabled":' . (MicMuteBadgeEnabled ? "true" : "false") . ','
            . '"micBeepEnabled":' . (MicMuteBeepEnabled ? "true" : "false") . ','
            . '"screenOffEnabled":' . (ScreenOffEnabled ? "true" : "false") . ','
            . '"screenOffHotkey":"' . EscapeJsonStr(screenOffTxt) . '",'
            . '"popupEnabled":' . (PopupBlockerEnabled ? "true" : "false") . ','
            . '"popupPickHotkey":"' . EscapeJsonStr(popupPickTxt) . '",'
            . '"lockKeyboard":' . (lockKeyboardEnabled ? "true" : "false") . ','
            . '"lockMouse":' . (mouseLockEnabled ? "true" : "false") . ','
            . '"idleLockEnabled":' . (autoLockIdleEnabled ? "true" : "false") . ','
            . '"idleLockMinutes":' . Integer(autoLockIdleMinutes) . ','
            . '"preventSleep":' . (preventSleep ? "true" : "false") . ','
            . '"preventScreenOff":' . (preventScreenOff ? "true" : "false") . ','
            . '"windowsLogonOnly":' . (windowsLogonOnly ? "true" : "false") . ','
            . '"alwaysShowLockToast":' . (alwaysShowLockToast ? "true" : "false") . ','
            . '"allowSpace":' . (allowSpace ? "true" : "false") . ','
            . '"allowMedia":' . (allowMedia ? "true" : "false") . ','
            . '"allowNav":' . (allowNav ? "true" : "false") . ','
            . '"allowMouseMove":' . (allowMouseMove ? "true" : "false") . ','
            . '"allowMouseWheel":' . (allowMouseWheel ? "true" : "false")
        . '}'
    . '}'

    SettingsWV.PostWebMessageAsJson(payload)
}

OnSettingsWebMessage(jsonStr) {
    global SettingsWebReady, GestureScrollEnabled, ScrollStyle, SettingsGui
    global MoveResizeEnabled, MoveResizeModifier, MoveResizeDisableGameMode, MoveResizeShowOSD
    global AOTEnabled, AOTBorderEnabled, AOTHotkey
    global WinMinRestoreEnabled, WinMinRestoreTrackManual, WinMinimizeHotkey, WinRestoreHotkey

    action := JsonGetStr(jsonStr, "action")
    switch action {
        case "ready":
            SettingsWebReady := true
            PushSettingsState("", true, true)

        case "refreshMicDevices":
            PushSettingsState("", false, true)

        case "setAutoStart":
            val := JsonGetBool(jsonStr, "value")
            SetAutoStartEnabled(val)

        case "setLanguage":
            lang := JsonGetStr(jsonStr, "lang")
            if (lang = "vi" || lang = "en")
                SetLanguage(lang)

        case "setTheme":
            global SettingsTheme, SettingsGui, SettingsWV, hSettingsGui
            tVal := JsonGetStr(jsonStr, "value")
            if (tVal = "system" || tVal = "light" || tVal = "dark") {
                SettingsTheme := tVal
                try RegWrite(tVal, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "SettingsTheme")
                isDark := ResolveSettingsIsDark(tVal)
                if (IsObject(SettingsGui) && hSettingsGui) {
                    SettingsGui.BackColor := isDark ? "181a20" : "f3f5f9"
                    ApplySettingsWindowTheme(hSettingsGui, isDark)
                }
                if (IsObject(SettingsWV))
                    SettingsWV.SetBackgroundColor(isDark ? 0xFF181A20 : 0xFFF3F5F9)
            }

        case "clearHotkey":
            target := JsonGetStr(jsonStr, "id")
            switch target {
                case "aot":       OnSaveAotHotkey("")
                case "winMin":    OnSaveWinMinHotkey("")
                case "winRest":   OnSaveWinRestHotkey("")
                case "awsFwd":    OnSaveAwsFwdHk("")
                case "awsBack":   OnSaveAwsBackHk("")
                case "micToggle": OnSaveMicToggleHk("")
                case "micPtt":    OnSaveMicPttHk("")
                case "screenOff": OnSaveScreenOffHk("")
                case "popupPick": OnSavePopupPickHk("")
            }

        case "runAsAdmin":
            RunAsAdmin()

        case "setGestureEnabled":
            val := JsonGetBool(jsonStr, "value")
            if (GestureScrollEnabled != val)
                ToggleGestureScroll()

        case "setScrollStyle":
            val := JsonGetInt(jsonStr, "value", 1)
            if (val = 1 || val = 2) {
                ScrollStyle := val
                try RegWrite(ScrollStyle, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "ScrollStyle")
            }

        case "openExcludedApps":
            OpenExcludedAppsGui()

        case "setMoveResizeEnabled":
            MoveResizeEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMoveResizeSettings()

        case "setMoveResizeModifier":
            val := JsonGetStr(jsonStr, "value")
            if (val = "Alt" || val = "Win") {
                MoveResizeModifier := val
                SaveMoveResizeSettings()
            }

        case "setMoveResizeGameMode":
            MoveResizeDisableGameMode := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMoveResizeSettings()

        case "setMoveResizeOsd":
            MoveResizeShowOSD := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMoveResizeSettings()

        case "openMoveResizeExcluded":
            OpenMoveResizeExcludedAppsGui()

        case "setAotEnabled":
            AOTEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(AOTEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTEnabled")
            ApplyAOTHotkey()

        case "setAotBorder":
            AOTBorderEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(AOTBorderEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTBorderEnabled")
            RefreshAllAOTBorders()

        case "pickAotHotkey":
            ShowHotkeyPickerDialog({
                title: L("AOT_ChangeHotkeyBtn"),
                prompt: L("AOT_HotkeyPrompt"),
                current: AOTHotkey,
                default: "^!t",
                id: "aot",
                allowClear: true,
                allowMouse: true,
                onSave: OnSaveAotHotkey
            })

        case "unpinAllAot":
            UnpinAllAlwaysOnTop()
            PushSettingsState()

        case "setWinMinRestoreEnabled":
            WinMinRestoreEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMinimizeRestoreSettings()
            ApplyMinimizeRestoreHotkeys()
            UpdateMinimizeRestoreHook()

        case "setWinMinRestoreTrackManual":
            WinMinRestoreTrackManual := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMinimizeRestoreSettings()
            UpdateMinimizeRestoreHook()

        case "pickWinMinimizeHotkey":
            ShowHotkeyPickerDialog({
                title: L("Min_ChangeHotkeyBtn"),
                prompt: L("Min_HotkeyPrompt"),
                current: WinMinimizeHotkey,
                default: "#!Down",
                id: "winMin",
                allowClear: true,
                allowMouse: true,
                onSave: OnSaveWinMinHotkey
            })

        case "pickWinRestoreHotkey":
            ShowHotkeyPickerDialog({
                title: L("Rest_ChangeHotkeyBtn"),
                prompt: L("Rest_HotkeyPrompt"),
                current: WinRestoreHotkey,
                default: "#!Up",
                id: "winRest",
                allowClear: true,
                allowMouse: true,
                onSave: OnSaveWinRestHotkey
            })

        case "setAwsEnabled":
            val := JsonGetBool(jsonStr, "value") ? 1 : 0
            global AppWinSwitchEnabled := val
            try RegWrite(val, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchEnabled")
            ApplyAppWindowSwitcherHotkeys()

        case "setAwsPreview":
            val := JsonGetBool(jsonStr, "value") ? 1 : 0
            global AppWinSwitchShowPreview := val
            try RegWrite(val, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchShowPreview")

        case "pickAwsFwdHotkey":
            global AppWinSwitchHotkey
            ShowHotkeyPickerDialog({ title: L("AWS_ChangeFwdBtn"), prompt: L("AWS_FwdPrompt"), current: AppWinSwitchHotkey, default: "!vkC0", id: "awsFwd", allowClear: true, allowMouse: true, onSave: OnSaveAwsFwdHk })

        case "pickAwsBackHotkey":
            global AppWinSwitchBackHotkey
            ShowHotkeyPickerDialog({ title: L("AWS_ChangeBackBtn"), prompt: L("AWS_BackPrompt"), current: AppWinSwitchBackHotkey, default: "!+vkC0", id: "awsBack", allowClear: true, allowMouse: true, onSave: OnSaveAwsBackHk })

        case "setMicEnabled":
            global MicMuteEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMicMuteSettings()
            ApplyMicMuteHotkey()
            UpdateMicBadge()
            SyncMicBadgeTimer()

        case "pickMicToggleHotkey":
            global MicMuteHotkey
            ShowHotkeyPickerDialog({ title: L("Mic_HotkeyDlgTitle"), prompt: L("Mic_HotkeyPrompt"), current: MicMuteHotkey, default: "#!m", id: "micToggle", allowClear: true, allowMouse: true, onSave: OnSaveMicToggleHk })

        case "pickMicPttHotkey":
            global MicPttHotkey
            ShowHotkeyPickerDialog({ title: L("Mic_HotkeyDlgTitle"), prompt: L("Mic_PttPrompt"), current: MicPttHotkey, default: "RCtrl", id: "micPtt", allowClear: true, allowMouse: true, onSave: OnSaveMicPttHk })

        case "setMicPttInvert":
            global MicPttInvert := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMicMuteSettings()

        case "setMicReleaseDelay":
            global MicMuteReleaseDelay := Clamp(JsonGetInt(jsonStr, "value", 200), 0, 2000)
            SaveMicMuteSettings()

        case "setMicDevice":
            val := JsonGetStr(jsonStr, "value")
            global MicMuteAllDevices, MicTargetDeviceId
            if (val = "__ALL__") {
                MicMuteAllDevices := 1
                MicTargetDeviceId := ""
            } else if (val = "__DEFAULT__") {
                MicMuteAllDevices := 0
                MicTargetDeviceId := ""
            } else {
                MicMuteAllDevices := 0
                MicTargetDeviceId := val
            }
            SaveMicMuteSettings()
            UpdateMicBadge()

        case "setMicOsdEnabled":
            global MicMuteOsdEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMicMuteSettings()

        case "setMicOsdDuration":
            global MicMuteOsdDuration := Clamp(JsonGetInt(jsonStr, "value", 1500), 400, 10000)
            SaveMicMuteSettings()

        case "setMicBadgeEnabled":
            global MicMuteBadgeEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMicMuteSettings()
            UpdateMicBadge()
            SyncMicBadgeTimer()

        case "setMicBeepEnabled":
            global MicMuteBeepEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMicMuteSettings()

        case "testMicOsd":
            cur := GetMicMuteState()
            ShowMicMuteOsd(cur = -1 ? 1 : cur)

        case "setScreenOffEnabled":
            global ScreenOffEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveScreenOffSettings()
            ApplyScreenOffHotkey()
            RebuildTrayMenu()

        case "pickScreenOffHotkey":
            global ScreenOffHotkey
            ShowHotkeyPickerDialog({ title: L("ScreenOff_ChangeHotkeyBtn"), prompt: L("ScreenOff_HotkeyPrompt"), current: ScreenOffHotkey, default: "^!o", id: "screenOff", allowClear: true, allowMouse: true, onSave: OnSaveScreenOffHk })

        case "triggerScreenOff":
            TurnOffMonitor(false)

        case "setPopupEnabled":
            global PopupBlockerEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SavePopupBlockerSettings()
            ApplyPopupBlockerState()
            RebuildTrayMenu()

        case "pickPopupHotkey":
            global PopupPickHotkey
            ShowHotkeyPickerDialog({ title: L("Popup_PickHotkeyLbl"), prompt: L("Mic_HotkeyPrompt"), current: PopupPickHotkey, default: "^!p", id: "popupPick", allowClear: true, allowMouse: true, onSave: OnSavePopupPickHk })

        case "openPopupManager":
            OpenPopupBlockerGui()

        case "setLockKeyboard":
            global lockKeyboardEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()
            RefreshLockCenterDeviceIcons()

        case "setLockMouse":
            global mouseLockEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()
            RefreshLockCenterDeviceIcons()

        case "setIdleLockEnabled":
            global autoLockIdleEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()
            InitAutoLockTimer()

        case "setIdleLockMinutes":
            global autoLockIdleMinutes := Clamp(JsonGetInt(jsonStr, "value", 5), 1, 1440)
            SaveLockSettings()
            InitAutoLockTimer()

        case "setPreventSleep":
            global preventSleep := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setPreventScreenOff":
            global preventScreenOff := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setWindowsLogonOnly":
            global windowsLogonOnly := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setAlwaysShowLockToast":
            global alwaysShowLockToast := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setAllowSpace":
            global allowSpace := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setAllowMedia":
            global allowMedia := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setAllowNav":
            global allowNav := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setAllowMouseMove":
            global allowMouseMove := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setAllowMouseWheel":
            global allowMouseWheel := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "changeUnlockCode":
            ShowChangeUnlockCodeDialog()

        case "openLockCenter":
            OpenLockCenterFromUI(SettingsGui)

        case "checkUpdates":
            CheckUpdates(false)

        case "openExternal":
            url := JsonGetStr(jsonStr, "url")
            if (RegExMatch(url, "i)^(https://|mailto:)"))
                try Run(url)

        case "closeSettings":
            if (IsObject(SettingsGui))
                OnSettingsGuiClose(SettingsGui)
    }
}

OnSaveAotHotkey(newHk) {
    global AOTHotkey
    AOTHotkey := newHk
    try RegWrite(AOTHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTHotkey")
    ApplyAOTHotkey()
    PushSettingsState()
}

OnSaveWinMinHotkey(newHk) {
    global WinMinimizeHotkey
    WinMinimizeHotkey := newHk
    SaveMinimizeRestoreSettings()
    ApplyMinimizeRestoreHotkeys()
    PushSettingsState()
}

OnSaveWinRestHotkey(newHk) {
    global WinRestoreHotkey
    WinRestoreHotkey := newHk
    SaveMinimizeRestoreSettings()
    ApplyMinimizeRestoreHotkeys()
    PushSettingsState()
}

OnSaveAwsFwdHk(newHk) {
    global AppWinSwitchHotkey
    AppWinSwitchHotkey := newHk
    try RegWrite(AppWinSwitchHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchHotkey")
    ApplyAppWindowSwitcherHotkeys()
    PushSettingsState()
}

OnSaveAwsBackHk(newHk) {
    global AppWinSwitchBackHotkey
    AppWinSwitchBackHotkey := newHk
    try RegWrite(AppWinSwitchBackHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchBackHotkey")
    ApplyAppWindowSwitcherHotkeys()
    PushSettingsState()
}

OnSaveMicToggleHk(newHk) {
    global MicMuteHotkey
    MicMuteHotkey := newHk
    SaveMicMuteSettings()
    ApplyMicMuteHotkey()
    RebuildTrayMenu()
    PushSettingsState()
}

OnSaveMicPttHk(newHk) {
    global MicPttHotkey
    MicPttHotkey := newHk
    SaveMicMuteSettings()
    ApplyMicMuteHotkey()
    PushSettingsState()
}

OnSaveScreenOffHk(newHk) {
    global ScreenOffHotkey
    ScreenOffHotkey := newHk
    SaveScreenOffSettings()
    ApplyScreenOffHotkey()
    RebuildTrayMenu()
    PushSettingsState()
}

OnSavePopupPickHk(newHk) {
    global PopupPickHotkey
    PopupPickHotkey := newHk
    SavePopupBlockerSettings()
    ApplyPopupPickHotkey()
    RebuildTrayMenu()
    PushSettingsState()
}

IsAutoStartEnabled() {
    try {
        val := RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
        return (val != "")
    } catch {
        return false
    }
}

SetAutoStartEnabled(enable) {
    regKey := "HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run"
    if (enable) {
        cmd := A_IsCompiled ? ('"' . A_ScriptFullPath . '"') : ('"' . A_AhkPath . '" "' . A_ScriptFullPath . '"')
        try RegWrite(cmd, "REG_SZ", regKey, "GestureMouse")
    } else {
        try RegDelete(regKey, "GestureMouse")
    }
}

; ========================================================
; HELPER ĐỌC JSON ĐƠN GIẢN CHO WEBVIEW BRIDGE
; ========================================================
JsonGetStr(json, key) {
    if RegExMatch(json, '"' . key . '"\s*:\s*"((?:[^"\\]|\\.)*)"', &m) {
        s := m[1]
        s := StrReplace(s, '\"', '"')
        s := StrReplace(s, "\\", "\")
        return s
    }
    return ""
}

JsonGetBool(json, key) {
    if RegExMatch(json, '"' . key . '"\s*:\s*(true|false)', &m)
        return (m[1] = "true")
    return false
}

JsonGetInt(json, key, defaultVal := 0) {
    if RegExMatch(json, '"' . key . '"\s*:\s*(-?\d+)', &m)
        return Integer(m[1])
    return defaultVal
}
