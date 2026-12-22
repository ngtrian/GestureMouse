; Settings.ahk - Giao diện Cài đặt WebView2 (AutoHotkey v2)
#Requires AutoHotkey v2.0

global SettingsGui := ""
global SettingsWV := ""
global SettingsInitialTab := "general"
global SettingsWebReady := false
global SettingsTheme := "system"
global PendingWebModalMsg := ""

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

Settings_IsReady() {
    global GM_IsWorkerUI, SettingsWebReady, GM_WorkerSettingsReady
    return GM_IsWorkerUI ? SettingsWebReady : GM_WorkerSettingsReady
}

Settings_PostWebJson(msg) {
    global GM_IsWorkerUI, SettingsWV
    if (GM_IsWorkerUI) {
        if (IsObject(SettingsWV))
            try SettingsWV.PostWebMessageAsJson(msg)
    } else {
        WorkerIPC_SendToUI("SETTINGS_POST_WEB", msg)
    }
}

_Settings_OnWorkerWebMessage(jsonStr) {
    global SettingsWebReady, hSettingsGui
    action := JsonGetStr(jsonStr, "action")
    if (action = "ready") {
        SettingsWebReady := true
        WorkerIPC_SendToCore("SETTINGS_READY", String(hSettingsGui))
    }
    WorkerIPC_SendToCore("SETTINGS_WEB_MSG", jsonStr)
}

OpenSettings(tab := "general") {
    global GM_IsWorkerUI, SettingsInitialTab
    SettingsInitialTab := tab
    if (!GM_IsWorkerUI) {
        WorkerIPC_SendToUI("OPEN_SETTINGS", tab)
        if (Settings_IsReady())
            PushSettingsState(tab, false, false)
        return
    }
    _Settings_OpenLocal(tab)
}

_Settings_OpenLocal(tab := "general") {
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
    if (IsSet(SN_SetWindowAppId)) {
        icoPath := A_IsCompiled ? A_ScriptFullPath : (A_ScriptDir . "\image\logo.ico")
        SN_SetWindowAppId(hSettingsGui, "GestureMouse.Settings", FileExist(icoPath) ? icoPath : "", "GestureMouse - " . L("Set_Title"), "")
    }
    ApplySettingsWindowTheme(hSettingsGui, isDark)

    SettingsGui.OnEvent("Size", OnSettingsGuiSize)
    SettingsGui.OnEvent("Close", OnSettingsGuiClose)
    SettingsGui.OnEvent("Escape", OnSettingsGuiClose)

    SettingsGui.Show(showNow ? "w980 h680 Center" : "w980 h680 Center Hide")

    try {
        bgArgb := isDark ? 0xFF181A20 : 0xFFF5F6FA
        SettingsWV := WebView2Host(SettingsGui, "", OnSettingsWebViewReady, bgArgb)
        SettingsWV.OnMessage := _Settings_OnWorkerWebMessage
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
    if (!FileExist(htmlPath) && A_IsCompiled)
        htmlPath := EnsureCompiledUIAssets()

    if (FileExist(htmlPath)) {
        fileUrl := "file:///" . StrReplace(htmlPath, "\", "/")
        wv.Navigate(fileUrl)
    } else {
        wv.NavigateToString("<html><body style='font-family:Segoe UI;padding:24px;'><h2>settings.html not found</h2></body></html>")
    }
}

EnsureCompiledUIAssets() {
    global AppVersion
    cacheRoot := EnvGet("LOCALAPPDATA") . "\GestureMouse\ui_v" . AppVersion
    uiDir := cacheRoot . "\ui"
    imgDir := cacheRoot . "\image"
    DirCreate(uiDir)
    DirCreate(imgDir)
    FileInstall("ui\settings.html", uiDir . "\settings.html", 1)
    FileInstall("ui\settings.css",  uiDir . "\settings.css",  1)
    FileInstall("ui\settings.js",   uiDir . "\settings.js",   1)
    FileInstall("image\logo.png", imgDir . "\logo.png", 1)
    return uiDir . "\settings.html"
}

OnSettingsGuiSize(guiObj, minMax, width, height) {
    global SettingsWV
    if (minMax = -1)
        return
    if (IsObject(SettingsWV))
        SettingsWV.Resize()
}

OnSettingsGuiClose(guiObj) {
    global SettingsWV, GM_IsWorkerUI
    CancelInlineHotkeyCapture()
    if (IsObject(SettingsWV))
        SettingsWV.SetVisible(false)
    guiObj.Hide()
    if (GM_IsWorkerUI)
        WorkerIPC_SendToCore("SETTINGS_HIDDEN", "")
    SetTimer(CleanupSettingsWebView, -180000) ; Tự giải phóng WebView2 sau 3 phút ẩn để tiết kiệm RAM
    return true ; Ngăn hủy cửa sổ để lần mở lại tức thì
}

CleanupSettingsWebView() {
    global SettingsWV, SettingsGui, hSettingsGui, SettingsWebReady, GM_IsWorkerUI
    SetTimer(CleanupSettingsWebView, 0)
    SettingsWebReady := false
    if (GM_IsWorkerUI)
        WorkerIPC_SendToCore("SETTINGS_CLOSED", "")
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
    global SettingsGui, GM_IsWorkerUI, CurrentLang
    if (!GM_IsWorkerUI) {
        WorkerIPC_SendToUI("SET_LANG", CurrentLang)
        WorkerIPC_SendToUI("SETTINGS_TITLE", L("Set_Title"))
    } else if (IsObject(SettingsGui)) {
        SettingsGui.Title := "GestureMouse - " . L("Set_Title")
    }
    if (Settings_IsReady())
        PushSettingsState("", true, false)
}

SyncSettingsWebViewState() {
    if (Settings_IsReady())
        PushSettingsState("", false, false)
}

PushSettingsState(tab := "", includeStrings := false, includeMicDevices := false) {
    global SettingsWV, CurrentLang, GestureScrollEnabled, ScrollStyle
    global AppVersion, AppReleaseDate, SettingsInitialTab
    global MoveResizeEnabled, MoveResizeModifier, MoveResizeDisableGameMode, MoveResizeShowOSD
    global AOTEnabled, AOTBorderEnabled, AOTHotkey, AOTPinnedWindows
    global AOTDefaultOpacity, AOTAutoClickThrough, AOTClickThroughHotkey, AOTOpacityUpHotkey, AOTOpacityDownHotkey
    global WinMinRestoreEnabled, WinMinRestoreTrackManual, WinMinimizeHotkey, WinRestoreHotkey
    global AppWinSwitchEnabled, AppWinSwitchShowPreview, AppWinSwitchHotkey, AppWinSwitchBackHotkey
    global MicMuteEnabled, MicMuteHotkey, MicPttHotkey, MicPttInvert, MicMuteReleaseDelay
    global MicMuteAllDevices, MicTargetDeviceId, MicMuteOsdEnabled, MicMuteOsdDuration, MicMuteBadgeEnabled, MicMuteBeepEnabled
    global ScreenOffEnabled, ScreenOffHotkey
    global PopupBlockerEnabled, PopupPickHotkey, LockCenterHotkey
    global PastePlainEnabled, SysMuteEnabled, BrightnessHotkeyEnabled, VolumeControlEnabled
    global AudioSwitchEnabled, AudioSwitchHotkey, AudioSwitchSelectedIds
    global QuickTextEnabled, QuickTextHotkey, StickyNoteHotkey, QuickTranslateHotkey, QuickTextButtons
    global EyeCareEnabled, EyeCareWorkMinutes, EyeCareBreakSeconds, EyeCareDimScreen
    global MiniApp_Settings, MiniAppDashHotkey
    global lockKeyboardEnabled, mouseLockEnabled, autoLockIdleEnabled, autoLockIdleMinutes, showDesktopOnIdleLock
    global preventSleep, preventScreenOff, windowsLogonOnly, alwaysShowLockToast
    global allowSpace, allowMedia, allowNav, allowMouseMove, allowMouseWheel

    if (!Settings_IsReady())
        return

    activeTab := tab
    priv := A_IsAdmin ? "admin" : (HasUIAccessOrAdmin() ? "uiaccess" : "standard")
    autoStart := IsAutoStartEnabled() ? "true" : "false"
    gestEnabled := GestureScrollEnabled ? "true" : "false"
    ver := (IsSet(AppVersion) && AppVersion != "") ? AppVersion : "1.2.0"
    relDate := (IsSet(AppReleaseDate) && AppReleaseDate != "") ? AppReleaseDate : "30/11/2026"
    stringsProp := includeStrings ? ('"strings":' . GetLangJson() . ',') : ""

    aotHkTxt := (AOTHotkey != "") ? FormatAOTHotkeyText(AOTHotkey) : L("AOT_NoHotkey")
    aotCtHkTxt := (AOTClickThroughHotkey != "") ? FormatAOTHotkeyText(AOTClickThroughHotkey) : L("AOT_NoHotkey")
    aotOpUpHkTxt := (AOTOpacityUpHotkey != "") ? FormatAOTHotkeyText(AOTOpacityUpHotkey) : L("AOT_NoHotkey")
    aotOpDnHkTxt := (AOTOpacityDownHotkey != "") ? FormatAOTHotkeyText(AOTOpacityDownHotkey) : L("AOT_NoHotkey")
    winMinHkTxt := (WinMinimizeHotkey != "") ? FormatHotkeyText(WinMinimizeHotkey) : L("AOT_NoHotkey")
    winRestHkTxt := (WinRestoreHotkey != "") ? FormatHotkeyText(WinRestoreHotkey) : L("AOT_NoHotkey")
    awsFwdTxt := (AppWinSwitchHotkey != "") ? FormatAppWinSwitchHotkeyText(AppWinSwitchHotkey) : L("AOT_NoHotkey")
    awsBackTxt := (AppWinSwitchBackHotkey != "") ? FormatAppWinSwitchHotkeyText(AppWinSwitchBackHotkey) : L("AOT_NoHotkey")
    micToggleTxt := (MicMuteHotkey != "") ? FormatMicHotkeyText(MicMuteHotkey) : L("AOT_NoHotkey")
    micPttTxt := (MicPttHotkey != "") ? FormatMicHotkeyText(MicPttHotkey) : L("AOT_NoHotkey")
    screenOffTxt := (ScreenOffHotkey != "") ? FormatScreenOffHotkeyText(ScreenOffHotkey) : L("AOT_NoHotkey")
    popupPickTxt := (PopupPickHotkey != "") ? FormatPopupPickHotkeyText(PopupPickHotkey) : L("AOT_NoHotkey")
    lockCenterTxt := (LockCenterHotkey != "") ? FormatHotkeyText(LockCenterHotkey) : L("AOT_NoHotkey")
    audioSwitchTxt := (AudioSwitchHotkey != "") ? FormatHotkeyText(AudioSwitchHotkey) : L("AOT_NoHotkey")
    quickTextTxt := (QuickTextHotkey != "") ? FormatHotkeyText(QuickTextHotkey) : L("AOT_NoHotkey")
    stickyNoteTxt := (StickyNoteHotkey != "") ? FormatHotkeyText(StickyNoteHotkey) : L("AOT_NoHotkey")
    quickTranslateTxt := (QuickTranslateHotkey != "") ? FormatHotkeyText(QuickTranslateHotkey) : L("AOT_NoHotkey")
    miniAppDashTxt := (IsSet(MiniAppDashHotkey) && MiniAppDashHotkey != "") ? FormatHotkeyText(MiniAppDashHotkey) : L("AOT_NoHotkey")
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
    playbackDevsProp := ""
    if (includeMicDevices) {
        pbDevsJson := "["
        firstPb := true
        for dev in GetPlaybackDevices() {
            if (!firstPb)
                pbDevsJson .= ","
            firstPb := false
            pbDevsJson .= '{"id":"' . EscapeJsonStr(dev.id) . '","name":"' . EscapeJsonStr(dev.name) . '","isDefault":' . (dev.isDefault ? "true" : "false") . '}'
        }
        pbDevsJson .= "]"
        playbackDevsProp := '"playbackDevices":' . pbDevsJson . ','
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
            . '"aotOpacity":' . Integer(AOTDefaultOpacity) . ','
            . '"aotAutoClickThrough":' . (AOTAutoClickThrough ? "true" : "false") . ','
            . '"aotClickThroughHotkey":"' . EscapeJsonStr(aotCtHkTxt) . '",'
            . '"aotOpacityUpHotkey":"' . EscapeJsonStr(aotOpUpHkTxt) . '",'
            . '"aotOpacityDownHotkey":"' . EscapeJsonStr(aotOpDnHkTxt) . '",'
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
            . '"allHotkeysEnabled":' . (AllHotkeysEnabled ? "true" : "false") . ','
            . '"pastePlainEnabled":' . (PastePlainEnabled ? "true" : "false") . ','
            . '"sysMuteEnabled":' . (SysMuteEnabled ? "true" : "false") . ','
            . '"brightnessHotkeyEnabled":' . (BrightnessHotkeyEnabled ? "true" : "false") . ','
            . '"volumeControlEnabled":' . (VolumeControlEnabled ? "true" : "false") . ','
            . '"audioSwitchEnabled":' . (AudioSwitchEnabled ? "true" : "false") . ','
            . '"audioSwitchHotkey":"' . EscapeJsonStr(audioSwitchTxt) . '",'
            . '"audioSwitchSelectedIds":"' . EscapeJsonStr(AudioSwitchSelectedIds) . '",'
            . playbackDevsProp
            . '"quickTextEnabled":' . (QuickTextEnabled ? "true" : "false") . ','
            . '"quickTextHotkey":"' . EscapeJsonStr(quickTextTxt) . '",'
            . '"stickyNoteHotkey":"' . EscapeJsonStr(stickyNoteTxt) . '",'
            . '"quickTranslateHotkey":"' . EscapeJsonStr(quickTranslateTxt) . '",'
            . '"quickTextButtons":"' . EscapeJsonStr(QuickTextButtons) . '",'
            . '"eyeCareEnabled":' . (EyeCareEnabled ? "true" : "false") . ','
            . '"eyeCareWorkMinutes":' . Integer(EyeCareWorkMinutes) . ','
            . '"eyeCareBreakSeconds":' . Integer(EyeCareBreakSeconds) . ','
            . '"eyeCareDimScreen":' . (EyeCareDimScreen ? "true" : "false") . ','
            . '"miniAppDashHotkey":"' . EscapeJsonStr(miniAppDashTxt) . '",'
            . '"maEnabled":' . (MiniApp_Settings.enabled ? "true" : "false") . ','
            . '"maShowDashTray":' . (MiniApp_Settings.showDashTray ? "true" : "false") . ','
            . '"maAutoPinTray":' . (MiniApp_Settings.autoPinTray ? "true" : "false") . ','
            . '"maDefaultMobileUA":' . (MiniApp_Settings.defaultMobileUA ? "true" : "false") . ','
            . '"maAutoHideHeader":' . (MiniApp_Settings.autoHideHeader ? "true" : "false") . ','
            . '"maShowHeaderOnOpen":' . (MiniApp_Settings.showHeaderOnOpen ? "true" : "false") . ','
            . '"maBlockPopups":' . (MiniApp_Settings.blockPopups ? "true" : "false") . ','
            . '"maBlockAds":' . (MiniApp_Settings.blockAds ? "true" : "false") . ','
            . '"maAutoSuspend":' . (MiniApp_Settings.autoSuspend ? "true" : "false") . ','
            . '"maCloseOnX":' . (MiniApp_Settings.closeOnX ? "true" : "false") . ','
            . '"lockCenterHotkey":"' . EscapeJsonStr(lockCenterTxt) . '",'
            . '"lockKeyboard":' . (lockKeyboardEnabled ? "true" : "false") . ','
            . '"lockMouse":' . (mouseLockEnabled ? "true" : "false") . ','
            . '"idleLockEnabled":' . (autoLockIdleEnabled ? "true" : "false") . ','
            . '"idleLockMinutes":' . Integer(autoLockIdleMinutes) . ','
            . '"showDesktopOnIdleLock":' . (showDesktopOnIdleLock ? "true" : "false") . ','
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

    Settings_PostWebJson(payload)
}

OnSettingsWebMessage(jsonStr) {
    global SettingsWebReady, SettingsWV, PendingWebModalMsg, GestureScrollEnabled, ScrollStyle, SettingsGui
    global ExcludedStores, PopupRules
    global MoveResizeEnabled, MoveResizeModifier, MoveResizeDisableGameMode, MoveResizeShowOSD
    global AOTEnabled, AOTBorderEnabled, AOTHotkey
    global WinMinRestoreEnabled, WinMinRestoreTrackManual, WinMinimizeHotkey, WinRestoreHotkey

    action := JsonGetStr(jsonStr, "action")
    switch action {
        case "ready":
            SettingsWebReady := true
            PushSettingsState(SettingsInitialTab, true, true)
            if (PendingWebModalMsg != "") {
                Settings_PostWebJson(PendingWebModalMsg)
                PendingWebModalMsg := ""
            }

        case "refreshMicDevices":
            PushSettingsState("", false, true)

        case "refreshAudioDevices":
            PushSettingsState("", false, true)

        case "testAudioOsd":
            TestAudioSwitchOsd()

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
                if (!GM_IsWorkerUI) {
                    WorkerIPC_SendToUI("SETTINGS_THEME", isDark ? "1" : "0")
                } else {
                    if (IsObject(SettingsGui) && hSettingsGui) {
                        SettingsGui.BackColor := isDark ? "181a20" : "f3f5f9"
                        ApplySettingsWindowTheme(hSettingsGui, isDark)
                    }
                    if (IsObject(SettingsWV))
                        SettingsWV.SetBackgroundColor(isDark ? 0xFF181A20 : 0xFFF3F5F9)
                }
                if (IsSet(MiniApp_OnThemeChanged))
                    MiniApp_OnThemeChanged()
            }

        case "clearHotkey":
            target := JsonGetStr(jsonStr, "id")
            switch target {
                case "aot":             OnSaveAotHotkey("")
                case "aotClickThrough": OnSaveAotClickThroughHotkey("")
                case "aotOpacityUp":    OnSaveAotOpacityUpHotkey("")
                case "aotOpacityDown":  OnSaveAotOpacityDownHotkey("")
                case "winMin":    OnSaveWinMinHotkey("")
                case "winRest":   OnSaveWinRestHotkey("")
                case "awsFwd":    OnSaveAwsFwdHk("")
                case "awsBack":   OnSaveAwsBackHk("")
                case "micToggle": OnSaveMicToggleHk("")
                case "micPtt":    OnSaveMicPttHk("")
                case "screenOff":       OnSaveScreenOffHk("")
                case "popupPick":       OnSavePopupPickHk("")
                case "audioSwitch":     OnSaveAudioSwitchHk("")
                case "quickText":       OnSaveQuickTextHk("")
                case "stickyNote":      OnSaveStickyNoteHk("")
                case "quickTranslate":  OnSaveQuickTranslateHk("")
                case "lockCenter":      OnSaveLockCenterHk("")
                case "miniAppDash":     OnSaveMiniAppDashHk("")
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
            StartSettingsInlineHotkey("aot", AOTHotkey, "^!t", OnSaveAotHotkey)

        case "setAotOpacity":
            AOTDefaultOpacity := Clamp(JsonGetInt(jsonStr, "value", 100), 20, 100)
            try RegWrite(AOTDefaultOpacity, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTDefaultOpacity")
            ApplyDefaultOpacityToPinnedWindows()

        case "setAotAutoClickThrough":
            AOTAutoClickThrough := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(AOTAutoClickThrough, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTAutoClickThrough")

        case "pickAotClickThroughHotkey":
            StartSettingsInlineHotkey("aotClickThrough", AOTClickThroughHotkey, "^!x", OnSaveAotClickThroughHotkey)

        case "pickAotOpacityUpHotkey":
            StartSettingsInlineHotkey("aotOpacityUp", AOTOpacityUpHotkey, "^!Up", OnSaveAotOpacityUpHotkey)

        case "pickAotOpacityDownHotkey":
            StartSettingsInlineHotkey("aotOpacityDown", AOTOpacityDownHotkey, "^!Down", OnSaveAotOpacityDownHotkey)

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
            StartSettingsInlineHotkey("winMin", WinMinimizeHotkey, "^#Down", OnSaveWinMinHotkey)

        case "pickWinRestoreHotkey":
            StartSettingsInlineHotkey("winRest", WinRestoreHotkey, "^#Up", OnSaveWinRestHotkey)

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
            StartSettingsInlineHotkey("awsFwd", AppWinSwitchHotkey, "!vkC0", OnSaveAwsFwdHk)

        case "pickAwsBackHotkey":
            global AppWinSwitchBackHotkey
            StartSettingsInlineHotkey("awsBack", AppWinSwitchBackHotkey, "!+vkC0", OnSaveAwsBackHk)

        case "setMicEnabled":
            global MicMuteEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveMicMuteSettings()
            ApplyMicMuteHotkey()
            UpdateMicBadge()
            SyncMicBadgeTimer()

        case "pickMicToggleHotkey":
            global MicMuteHotkey
            StartSettingsInlineHotkey("micToggle", MicMuteHotkey, "^!m", OnSaveMicToggleHk)

        case "pickMicPttHotkey":
            global MicPttHotkey
            StartSettingsInlineHotkey("micPtt", MicPttHotkey, "CapsLock", OnSaveMicPttHk, true)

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
            StartSettingsInlineHotkey("screenOff", ScreenOffHotkey, "#Esc", OnSaveScreenOffHk)

        case "triggerScreenOff":
            TurnOffMonitor(false)

        case "setPopupEnabled":
            global PopupBlockerEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SavePopupBlockerSettings()
            ApplyPopupBlockerState()
            RebuildTrayMenu()

        case "pickPopupHotkey":
            global PopupPickHotkey
            StartSettingsInlineHotkey("popupPick", PopupPickHotkey, "^!p", OnSavePopupPickHk)

        case "setAllHotkeysEnabled":
            global AllHotkeysEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(AllHotkeysEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AllHotkeysEnabled")
            ApplyAllHotkeysState()
            SyncSettingsWebViewState()

        case "setPastePlainEnabled":
            global PastePlainEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(PastePlainEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PastePlainEnabled")

        case "setSysMuteEnabled":
            global SysMuteEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(SysMuteEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "SysMuteEnabled")

        case "setBrightnessHotkeyEnabled":
            global BrightnessHotkeyEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(BrightnessHotkeyEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "BrightnessHotkeyEnabled")

        case "setVolumeControlEnabled":
            global VolumeControlEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            try RegWrite(VolumeControlEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "VolumeControlEnabled")

        case "setAudioSwitchEnabled":
            global AudioSwitchEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveAudioSwitcherSettings()
            ApplyAudioSwitchHotkey()

        case "pickAudioSwitchHotkey":
            StartSettingsInlineHotkey("audioSwitch", AudioSwitchHotkey, "^!a", OnSaveAudioSwitchHk)

        case "setAudioSwitchDevices":
            global AudioSwitchSelectedIds := JsonGetStr(jsonStr, "value")
            SaveAudioSwitcherSettings()

        case "setQuickTextEnabled":
            global QuickTextEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveQuickTextSettings()
            ApplyQuickTextHotkeys()

        case "pickQuickTextHotkey":
            StartSettingsInlineHotkey("quickText", QuickTextHotkey, "^!q", OnSaveQuickTextHk)

        case "pickStickyNoteHotkey":
            StartSettingsInlineHotkey("stickyNote", StickyNoteHotkey, "^!n", OnSaveStickyNoteHk)

        case "pickQuickTranslateHotkey":
            StartSettingsInlineHotkey("quickTranslate", QuickTranslateHotkey, "^!d", OnSaveQuickTranslateHk)

        case "openStickyNote":
            ShowStickyNote()

        case "setQuickTextButtons":
            global QuickTextButtons := JsonGetStr(jsonStr, "value")
            SaveQuickTextSettings()

        case "setEyeCareEnabled":
            global EyeCareEnabled := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveEyeCareSettings()
            UpdateEyeCareTimerState()

        case "setEyeCareWorkMinutes":
            global EyeCareWorkMinutes := Clamp(JsonGetInt(jsonStr, "value", 20), 1, 240)
            SaveEyeCareSettings()

        case "setEyeCareBreakSeconds":
            global EyeCareBreakSeconds := Clamp(JsonGetInt(jsonStr, "value", 20), 5, 300)
            SaveEyeCareSettings()

        case "setEyeCareDimScreen":
            global EyeCareDimScreen := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveEyeCareSettings()

        case "previewEyeCareOsd":
            PreviewEyeCareOsd()

        case "openMiniApps":
            InitMiniApp()
            if (MiniApp_Settings.enabled)
                ShowMiniAppDashboard()

        case "pickMiniAppDashHotkey":
            global MiniAppDashHotkey
            StartSettingsInlineHotkey("miniAppDash", MiniAppDashHotkey, "", OnSaveMiniAppDashHk)

        case "setMiniAppSetting":
            global MiniApp_Settings
            InitMiniApp()
            maKey := JsonGetStr(jsonStr, "key")
            maVal := JsonGetBool(jsonStr, "value")
            if (maKey = "enabled" || maKey = "showDashTray" || maKey = "autoPinTray" || maKey = "defaultMobileUA" || maKey = "autoHideHeader" || maKey = "showHeaderOnOpen" || maKey = "blockPopups" || maKey = "blockAds" || maKey = "autoSuspend" || maKey = "closeOnX") {
                MiniApp_Settings.%maKey% := maVal
                MiniApp_ApplySettingsToWindows()
                MiniApp_PushDashboardState()
                if (maKey = "enabled") {
                    RebuildTrayMenu()
                    PushSettingsState()
                }
            }

        case "refreshMiniAppFavicons":
            InitMiniApp()
            MiniApp_RefreshAllFavicons()

        case "resetAllHotkeys":
            ResetAllHotkeysToDefaults()

        case "cancelInlineHotkey":
            SetTimer(CancelInlineHotkeyCapture, -1)

        case "hotkeyModalSave":
            SetTimer(CommitInlineHotkeyCapture, -1)

        case "hotkeyModalReset":
            global InlineHpOptions
            if (IsObject(InlineHpOptions) && InlineHpOptions.HasProp("default")) {
                defHk := InlineHpOptions.default
                SetTimer(() => SetInlineHotkeyValue(defHk), -1)
            }

        case "hotkeyModalClear":
            SetTimer(() => SetInlineHotkeyValue(""), -1)

        case "openPopupManager":
            PushPopupBlockerData()

        case "getExcludedAppsData":
            ctx := JsonGetStr(jsonStr, "context")
            if (ctx != "MoveResize")
                ctx := "Gesture"
            PushExcludedAppsData(ctx, true)

        case "refreshRunningApps":
            ctx := JsonGetStr(jsonStr, "context")
            if (ctx != "MoveResize")
                ctx := "Gesture"
            PushExcludedAppsData(ctx, true)

        case "browseExcludedApp":
            ctx := JsonGetStr(jsonStr, "context")
            if (ctx != "MoveResize")
                ctx := "Gesture"
            selPath := FileSelect(1, , L("Ex_BtnBrowse"), "Executable (*.exe)")
            if (selPath != "") {
                SplitPath(selPath, &fileName)
                proc := Trim(StrLower(fileName))
                if (proc != "" && ExcludedStores.Has(ctx)) {
                    store := ExcludedStores[ctx]
                    if (!store.map.Has(proc)) {
                        store.list.Push(proc)
                        store.map[proc] := 1
                        store.count++
                        SaveExcludedApps(ctx)
                    }
                }
                PushExcludedAppsData(ctx, false)
            }

        case "addExcludedApp":
            ctx := JsonGetStr(jsonStr, "context")
            if (ctx != "MoveResize")
                ctx := "Gesture"
            proc := Trim(StrLower(JsonGetStr(jsonStr, "proc")))
            if (proc != "" && ExcludedStores.Has(ctx)) {
                if (SubStr(proc, -4) != ".exe")
                    proc .= ".exe"
                store := ExcludedStores[ctx]
                if (!store.map.Has(proc)) {
                    store.list.Push(proc)
                    store.map[proc] := 1
                    store.count++
                    SaveExcludedApps(ctx)
                }
            }
            PushExcludedAppsData(ctx, false)

        case "removeExcludedApp":
            ctx := JsonGetStr(jsonStr, "context")
            if (ctx != "MoveResize")
                ctx := "Gesture"
            proc := Trim(StrLower(JsonGetStr(jsonStr, "proc")))
            if (proc != "" && ExcludedStores.Has(ctx)) {
                store := ExcludedStores[ctx]
                if (store.map.Has(proc)) {
                    store.map.Delete(proc)
                    newList := []
                    for _, item in store.list {
                        if (item != proc)
                            newList.Push(item)
                    }
                    store.list := newList
                    store.count := store.list.Length
                    SaveExcludedApps(ctx)
                }
            }
            PushExcludedAppsData(ctx, false)

        case "getPopupBlockerData":
            PushPopupBlockerData()

        case "togglePopupRule":
            idx := JsonGetInt(jsonStr, "index", 0)
            if (idx >= 1 && idx <= PopupRules.Length) {
                PopupRules[idx].enabled := PopupRules[idx].enabled ? 0 : 1
                SavePopupRules()
                RebuildPopupRulesIndex()
                ApplyPopupBlockerState()
            }
            PushPopupBlockerData()

        case "deletePopupRule":
            idx := JsonGetInt(jsonStr, "index", 0)
            if (idx >= 1 && idx <= PopupRules.Length) {
                PopupRules.RemoveAt(idx)
                SavePopupRules()
                RebuildPopupRulesIndex()
                ApplyPopupBlockerState()
            }
            PushPopupBlockerData()

        case "savePopupRule":
            idx := JsonGetInt(jsonStr, "index", 0)
            rName := Trim(JsonGetStr(jsonStr, "name"))
            rProc := Trim(JsonGetStr(jsonStr, "process"))
            rClass := Trim(JsonGetStr(jsonStr, "class"))
            rTitle := Trim(JsonGetStr(jsonStr, "title"))
            rText := Trim(JsonGetStr(jsonStr, "text"))
            rAct := Trim(JsonGetStr(jsonStr, "ruleAction"))
            rBtn := Trim(JsonGetStr(jsonStr, "button"))
            rEn := JsonGetBool(jsonStr, "enabled") ? 1 : 0
            if (rAct != "Hide" && rAct != "Minimize" && rAct != "Click")
                rAct := "Close"
            if (rProc != "") {
                if (rName = "")
                    rName := rProc . (rTitle != "" ? " - " . SubStr(rTitle, 1, 28) : "")
                ruleObj := {
                    enabled: rEn, name: rName, process: rProc, class: rClass,
                    title: rTitle, text: rText, action: rAct, button: rBtn,
                    _cClass: "", _cTitle: "", _cText: ""
                }
                if (idx >= 1 && idx <= PopupRules.Length)
                    PopupRules[idx] := ruleObj
                else
                    PopupRules.Push(ruleObj)
                SavePopupRules()
                RebuildPopupRulesIndex()
                ApplyPopupBlockerState()
            }
            PushPopupBlockerData()

        case "resetPopupDefaults":
            CreateDefaultPopupRules()
            SavePopupRules()
            RebuildPopupRulesIndex()
            ApplyPopupBlockerState()
            PushPopupBlockerData()

        case "clearPopupLogs":
            global PopupBlockerLogs := []
            PushPopupBlockerData()

        case "startPopupPickerWeb":
            StartPopupWindowPicker("web")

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

        case "setShowDesktopOnIdleLock":
            global showDesktopOnIdleLock := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()

        case "setPreventSleep":
            global preventSleep := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()
            if (IsSet(isLocked) && isLocked && IsSet(ApplyLockPowerPolicy))
                ApplyLockPowerPolicy()

        case "setPreventScreenOff":
            global preventScreenOff := JsonGetBool(jsonStr, "value") ? 1 : 0
            SaveLockSettings()
            if (IsSet(isLocked) && isLocked && IsSet(ApplyLockPowerPolicy))
                ApplyLockPowerPolicy()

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

        case "saveUnlockCode":
            newCode := JsonGetStr(jsonStr, "code")
            if (StrLen(newCode) >= 3) {
                global UNLOCK_KEYWORD := newCode
                global KEYWORD_LENGTH := StrLen(UNLOCK_KEYWORD)
                try RegWrite(UNLOCK_KEYWORD, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "UnlockKeyword")
            }

        case "openLockCenter":
            if (!GM_IsWorkerUI)
                WorkerIPC_SendToUI("CLOSE_SETTINGS", "")
            OpenLockCenterFromUI(SettingsGui)

        case "pickLockCenterHotkey":
            global LockCenterHotkey
            StartSettingsInlineHotkey("lockCenter", LockCenterHotkey, "^!l", OnSaveLockCenterHk)

        case "checkUpdates":
            CheckUpdates(false)

        case "openExternal":
            url := JsonGetStr(jsonStr, "url")
            if (RegExMatch(url, "i)^(https://|mailto:)"))
                try Run(url)

        case "closeSettings":
            if (!GM_IsWorkerUI) {
                WorkerIPC_SendToUI("CLOSE_SETTINGS", "")
            } else if (IsObject(SettingsGui)) {
                OnSettingsGuiClose(SettingsGui)
            }
    }
}

StartSettingsInlineHotkey(id, currentHk, defaultHk, onSave, allowSingleMod := false) {
    opts := {
        id: id,
        current: currentHk,
        default: defaultHk,
        previewOnly: true,
        allowSingleModifier: allowSingleMod,
        allowMouse: true,
        onPreview: OnInlineHotkeyPreview,
        onSave: onSave,
        onDone: OnInlineHotkeyDone
    }
    SetTimer(() => StartInlineHotkeyCapture(opts), -1)
}

OnInlineHotkeyPreview(id, formattedTxt, rawHk, conflictWith) {
    if (!Settings_IsReady())
        return
    msg := '{"type":"hotkeyPreview","id":"' . EscapeJsonStr(id) . '","text":"' . EscapeJsonStr(formattedTxt) . '","conflict":"' . EscapeJsonStr(conflictWith) . '"}'
    Settings_PostWebJson(msg)
}

OpenSettingsPopupBlocker() {
    global PendingWebModalMsg
    OpenSettings("utils")
    msg := '{"type":"openPopupModal"}'
    if (Settings_IsReady()) {
        Settings_PostWebJson(msg)
    } else {
        PendingWebModalMsg := msg
    }
}

NotifyWebViewPopupPicked(mode, pickedData) {
    global PendingWebModalMsg
    if (IsObject(pickedData)) {
        btnsJson := ""
        for i, b in pickedData.buttons
            btnsJson .= (i > 1 ? "," : "") . '"' . EscapeJsonStr(b) . '"'
        dataJson := '{"name":"' . EscapeJsonStr(pickedData.name) . '","process":"' . EscapeJsonStr(pickedData.process) . '","class":"' . EscapeJsonStr(pickedData.class) . '","title":"' . EscapeJsonStr(pickedData.title) . '","text":"' . EscapeJsonStr(pickedData.text) . '","buttons":[' . btnsJson . ']}'
    } else {
        dataJson := "null"
    }
    msg := '{"type":"popupPickedWindow","mode":"' . EscapeJsonStr(mode) . '","data":' . dataJson . '}'
    if (Settings_IsReady()) {
        Settings_PostWebJson(msg)
    } else {
        PendingWebModalMsg := msg
    }
}

PushExcludedAppsData(ctx, rescan := false) {
    global ExcludedStores, AllRunningAppsData
    if (!Settings_IsReady() || !ExcludedStores.Has(ctx))
        return
    if (rescan)
        ScanAllRunningApps()
    exJson := ""
    for i, p in ExcludedStores[ctx].list
        exJson .= (i > 1 ? "," : "") . '"' . EscapeJsonStr(p) . '"'
    runJson := ""
    for i, item in AllRunningAppsData
        runJson .= (i > 1 ? "," : "") . '{"proc":"' . EscapeJsonStr(item.proc) . '","display":"' . EscapeJsonStr(item.display) . '"}'
    msg := '{"type":"excludedAppsData","context":"' . EscapeJsonStr(ctx) . '","excluded":[' . exJson . '],"running":[' . runJson . ']}'
    Settings_PostWebJson(msg)
}

PushPopupBlockerData() {
    global PopupRules, PopupBlockerLogs, PopupBlockerEnabled, PopupBlockerBlockedCount, PopupActiveRuleCount
    if (!Settings_IsReady())
        return
    rulesJson := ""
    for i, r in PopupRules {
        rulesJson .= (i > 1 ? "," : "") . '{"enabled":' . (r.enabled ? "true" : "false")
            . ',"name":"' . EscapeJsonStr(r.name) . '","process":"' . EscapeJsonStr(r.process)
            . '","class":"' . EscapeJsonStr(r.class) . '","title":"' . EscapeJsonStr(r.title)
            . '","text":"' . EscapeJsonStr(r.text) . '","action":"' . EscapeJsonStr(r.action)
            . '","button":"' . EscapeJsonStr(r.button) . '"}'
    }
    logsJson := ""
    for i, lg in PopupBlockerLogs {
        logsJson .= (i > 1 ? "," : "") . '{"time":"' . EscapeJsonStr(lg.time) . '","proc":"' . EscapeJsonStr(lg.proc)
            . '","title":"' . EscapeJsonStr(lg.title) . '","action":"' . EscapeJsonStr(lg.action) . '"}'
    }
    msg := '{"type":"popupBlockerData","enabled":' . (PopupBlockerEnabled ? "true" : "false")
        . ',"blockedCount":' . PopupBlockerBlockedCount . ',"activeRuleCount":' . PopupActiveRuleCount
        . ',"rules":[' . rulesJson . '],"logs":[' . logsJson . ']}'
    Settings_PostWebJson(msg)
}

OnInlineHotkeyDone(id, cancelled, conflictWith) {
    if (!Settings_IsReady())
        return
    msg := '{"type":"inlineHotkeyDone","id":"' . EscapeJsonStr(id) . '","cancelled":' . (cancelled ? "true" : "false") . ',"conflict":"' . EscapeJsonStr(conflictWith) . '"}'
    Settings_PostWebJson(msg)
}

OnSaveAotHotkey(newHk) {
    global AOTHotkey
    AOTHotkey := newHk
    try RegWrite(AOTHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTHotkey")
    ApplyAOTHotkey()
    PushSettingsState()
}

OnSaveAotClickThroughHotkey(newHk) {
    global AOTClickThroughHotkey
    AOTClickThroughHotkey := newHk
    try RegWrite(AOTClickThroughHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTClickThroughHotkey")
    ApplyAOTHotkey()
    PushSettingsState()
}

OnSaveAotOpacityUpHotkey(newHk) {
    global AOTOpacityUpHotkey
    AOTOpacityUpHotkey := newHk
    try RegWrite(AOTOpacityUpHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTOpacityUpHotkey")
    ApplyAOTHotkey()
    PushSettingsState()
}

OnSaveAotOpacityDownHotkey(newHk) {
    global AOTOpacityDownHotkey
    AOTOpacityDownHotkey := newHk
    try RegWrite(AOTOpacityDownHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTOpacityDownHotkey")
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

OnSaveLockCenterHk(newHk) {
    global LockCenterHotkey
    LockCenterHotkey := newHk
    SaveLockCenterHotkey()
    ApplyLockCenterHotkey()
    RebuildTrayMenu()
    PushSettingsState()
}

OnSaveAudioSwitchHk(newHk) {
    global AudioSwitchHotkey
    AudioSwitchHotkey := newHk
    SaveAudioSwitcherSettings()
    ApplyAudioSwitchHotkey()
    PushSettingsState()
}

OnSaveQuickTextHk(newHk) {
    global QuickTextHotkey
    QuickTextHotkey := newHk
    SaveQuickTextSettings()
    ApplyQuickTextHotkeys()
    PushSettingsState()
}

OnSaveStickyNoteHk(newHk) {
    global StickyNoteHotkey
    StickyNoteHotkey := newHk
    SaveQuickTextSettings()
    ApplyQuickTextHotkeys()
    PushSettingsState()
}

OnSaveQuickTranslateHk(newHk) {
    global QuickTranslateHotkey
    QuickTranslateHotkey := newHk
    SaveQuickTextSettings()
    ApplyQuickTextHotkeys()
    PushSettingsState()
}

OnSaveMiniAppDashHk(newHk) {
    SaveMiniAppDashHotkey(newHk)
    PushSettingsState()
}

ResetAllHotkeysToDefaults() {
    global AOTHotkey, AOTClickThroughHotkey, AOTOpacityUpHotkey, AOTOpacityDownHotkey, WinMinimizeHotkey, WinRestoreHotkey
    global AppWinSwitchHotkey, AppWinSwitchBackHotkey
    global MicMuteHotkey, MicPttHotkey, ScreenOffHotkey, PopupPickHotkey, LockCenterHotkey
    global AudioSwitchHotkey, QuickTextHotkey, StickyNoteHotkey, QuickTranslateHotkey

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"

    AOTHotkey := "^!t"
    try RegWrite(AOTHotkey, "REG_SZ", regKey, "AOTHotkey")
    AOTClickThroughHotkey := "^!x"
    try RegWrite(AOTClickThroughHotkey, "REG_SZ", regKey, "AOTClickThroughHotkey")
    AOTOpacityUpHotkey := "^!Up"
    try RegWrite(AOTOpacityUpHotkey, "REG_SZ", regKey, "AOTOpacityUpHotkey")
    AOTOpacityDownHotkey := "^!Down"
    try RegWrite(AOTOpacityDownHotkey, "REG_SZ", regKey, "AOTOpacityDownHotkey")
    ApplyAOTHotkey()

    WinMinimizeHotkey := "^#Down"
    WinRestoreHotkey := "^#Up"
    SaveMinimizeRestoreSettings()
    ApplyMinimizeRestoreHotkeys()

    AppWinSwitchHotkey := "!vkC0"
    AppWinSwitchBackHotkey := "!+vkC0"
    try RegWrite(AppWinSwitchHotkey, "REG_SZ", regKey, "AppWinSwitchHotkey")
    try RegWrite(AppWinSwitchBackHotkey, "REG_SZ", regKey, "AppWinSwitchBackHotkey")
    ApplyAppWindowSwitcherHotkeys()

    MicMuteHotkey := "^!m"
    MicPttHotkey := "CapsLock"
    SaveMicMuteSettings()
    ApplyMicMuteHotkey()

    ScreenOffHotkey := "#Esc"
    SaveScreenOffSettings()
    ApplyScreenOffHotkey()

    PopupPickHotkey := "^!p"
    SavePopupBlockerSettings()
    ApplyPopupPickHotkey()

    LockCenterHotkey := "^!l"
    SaveLockCenterHotkey()
    ApplyLockCenterHotkey()

    AudioSwitchHotkey := "^!a"
    SaveAudioSwitcherSettings()
    ApplyAudioSwitchHotkey()

    QuickTextHotkey := "^!q"
    StickyNoteHotkey := "^!n"
    QuickTranslateHotkey := "^!d"
    SaveQuickTextSettings()
    ApplyQuickTextHotkeys()

    SaveMiniAppDashHotkey("")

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
    if !RegExMatch(json, '"' . key . '"\s*:\s*"', &km)
        return ""
    i := km.Pos + km.Len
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
            s := SubStr(json, rawStart, i - rawStart)
            s := StrReplace(s, '\"', '"')
            s := StrReplace(s, "\\", "\")
            return s
        }
        i += 1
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
