#Requires AutoHotkey v2.0
; Menu.ahk - Quản lý Menu Tray, Cài đặt và Giới thiệu

global LockOptionsGui := 0
global hLockOpt := 0
global chkLockMouseCtrl := 0
global chkPreventAutoLockCtrl := 0
global PhimTatMenu := 0
global LangSubMenu := 0

InitMenu() {
    global hSettingsGui, hAboutGui, hLockOpt, hAutoLock, hExcludedGui, hRunningAppsGui
    hSettingsGui := 0
    hAboutGui := 0
    hLockOpt := 0
    hAutoLock := 0
    hExcludedGui := 0
    hRunningAppsGui := 0

    InitLanguage()
    InitGestureScroll()
    InitExcludedApps()
    if (IsSet(InitMoveResize) && InitMoveResize is Func)
        InitMoveResize()
    if (IsSet(InitLockManager) && InitLockManager is Func)
        InitLockManager()
    if (IsSet(InitAlwaysOnTop) && InitAlwaysOnTop is Func)
        InitAlwaysOnTop()
    if (IsSet(InitAppWindowSwitcher) && InitAppWindowSwitcher is Func)
        InitAppWindowSwitcher()
    if (IsSet(InitMicMute) && InitMicMute is Func)
        InitMicMute()
    if (IsSet(InitScreenOff) && InitScreenOff is Func)
        InitScreenOff()
    if (IsSet(InitPopupBlocker) && InitPopupBlocker is Func)
        InitPopupBlocker()
    if (IsSet(InitMinimizeRestore) && InitMinimizeRestore is Func)
        InitMinimizeRestore()

    RebuildTrayMenu()
    OnMessage(0x404, AHK_NOTIFYICON)

    UpdateTrayIcon()
    UpdateTrayTip()
    if (IsSet(InitBrightnessGui) && InitBrightnessGui is Func)
        InitBrightnessGui()
}

; Cập nhật tray tip tổng hợp
UpdateTrayTip() {
    global Brightness, GuiOn, isLocked, mouseLockEnabled, GestureScrollEnabled, lockMode, focusWndTitle, lockTimerActive
    global AOTPinnedWindows

    TrayTip := L("Tip_Title")
    GestureTip := L("Tip_Gesture") . (GestureScrollEnabled ? L("Tip_On") : L("Tip_Off")) . "`n"
    if (IsSet(isLocked) && isLocked) {
        if (IsSet(lockMode) && lockMode == 1) {
            shortTitle := SubStr(focusWndTitle, 1, 20) . (StrLen(focusWndTitle) > 20 ? "..." : "")
            LockKeyboardTip := "Focus Lock: " . shortTitle . "`n"
        } else {
            LockKeyboardTip := L("Tip_LockKB") . L("Tip_On") . "`n"
        }
    } else {
        LockKeyboardTip := L("Tip_LockKB") . L("Tip_Off") . "`n"
    }
    LockMouseTip := L("Tip_LockMouse") . ((IsSet(mouseLockEnabled) && mouseLockEnabled && IsSet(isLocked) && isLocked) ? L("Tip_On") : L("Tip_Off")) . "`n"
    LockTimerTip := (IsSet(lockTimerActive) && lockTimerActive && IsSet(GetActiveTimerStatusText) && GetActiveTimerStatusText is Func)
        ? (L("Tip_LockTimer") . GetActiveTimerStatusText() . "`n") : ""

    TrayTip .= GestureTip . LockKeyboardTip . LockMouseTip . LockTimerTip

    bVal := IsSet(Brightness) ? Brightness : 0
    bPercent := Round((255 - bVal) / 255 * 100)
    TrayTip .= L("Tip_Brightness") . bPercent . "%" . ((IsSet(GuiOn) && GuiOn) ? L("Tip_GuiOn") : L("Tip_GuiOff"))
    if (IsSet(AOTPinnedWindows) && IsObject(AOTPinnedWindows) && AOTPinnedWindows.Count > 0)
        TrayTip .= "`n" . L("AOT_TrayCount") . AOTPinnedWindows.Count
    A_IconTip := TrayTip
}

; Xây dựng lại toàn bộ menu khay theo ngôn ngữ hiện tại
RebuildTrayMenu() {
    global GestureScrollEnabled, CurrentLang, PhimTatMenu, LangSubMenu
    global MicMuteHotkey, ScreenOffEnabled, ScreenOffHotkey, PopupBlockerEnabled, PopupPickHotkey

    Tray := A_TrayMenu
    Tray.Delete()
    PhimTatMenu := Menu()
    LangSubMenu := Menu()

    ; Sub-menu Phím tắt
    PhimTatMenu.Add(L("Sub_PlainText"), (*) => (IsSet(PastePlainTextAction) && PastePlainTextAction is Func ? PastePlainTextAction() : 0))
    PhimTatMenu.Add(L("Sub_Mute"), (*) => SoundSetMute(-1))
    micHkTxt := (IsSet(FormatMicHotkeyText) && FormatMicHotkeyText is Func && IsSet(MicMuteHotkey) && MicMuteHotkey != "")
        ? ("`t" . FormatMicHotkeyText(MicMuteHotkey)) : ""
    PhimTatMenu.Add(L("Sub_MicMute") . micHkTxt, MenuActionToggleMicMute)
    screenHkTxt := (IsSet(ScreenOffEnabled) && ScreenOffEnabled && IsSet(FormatScreenOffHotkeyText) && FormatScreenOffHotkeyText is Func && IsSet(ScreenOffHotkey) && ScreenOffHotkey != "")
        ? ("`t" . FormatScreenOffHotkeyText(ScreenOffHotkey)) : ""
    PhimTatMenu.Add(L("Sub_ScreenOff") . screenHkTxt, MenuActionTurnOffScreen)
    PhimTatMenu.Add()
    PhimTatMenu.Add(L("Sub_PopupBlocker"), MenuActionTogglePopupBlocker)
    if (IsSet(PopupBlockerEnabled) && PopupBlockerEnabled)
        PhimTatMenu.Check(L("Sub_PopupBlocker"))
    else
        PhimTatMenu.Uncheck(L("Sub_PopupBlocker"))
    pickHkTxt := (IsSet(FormatPopupPickHotkeyText) && FormatPopupPickHotkeyText is Func && IsSet(PopupPickHotkey) && PopupPickHotkey != "")
        ? ("`t" . FormatPopupPickHotkeyText(PopupPickHotkey)) : ""
    PhimTatMenu.Add(L("Sub_PopupQuickPick") . pickHkTxt, MenuActionQuickPickPopup)
    PhimTatMenu.Add(L("Sub_PopupBlockerRules"), MenuActionOpenPopupBlocker)
    PhimTatMenu.Add()
    PhimTatMenu.Add(L("Sub_ShortcutSettings"), MenuActionOpenShortcuts)

    ; Sub-menu Ngôn ngữ / Language kèm icon lá cờ
    if (A_IsCompiled) {
        flagVnFile := A_ScriptFullPath, flagVnIcon := -312
        flagEnFile := A_ScriptFullPath, flagEnIcon := -313
    } else {
        flagVnFile := FileExist(A_ScriptDir "\image\flag_vn.ico") ? (A_ScriptDir "\image\flag_vn.ico") : (A_ScriptDir "\..\image\flag_vn.ico")
        flagEnFile := FileExist(A_ScriptDir "\image\flag_en.ico") ? (A_ScriptDir "\image\flag_en.ico") : (A_ScriptDir "\..\image\flag_en.ico")
        flagVnIcon := 1, flagEnIcon := 1
    }

    LangSubMenu.Add("Tiếng Việt", (*) => SetLanguage("vi"))
    if (A_IsCompiled || FileExist(flagVnFile))
        LangSubMenu.SetIcon("Tiếng Việt", flagVnFile, flagVnIcon)

    LangSubMenu.Add("English", (*) => SetLanguage("en"))
    if (A_IsCompiled || FileExist(flagEnFile))
        LangSubMenu.SetIcon("English", flagEnFile, flagEnIcon)

    if (CurrentLang = "en") {
        LangSubMenu.Check("English")
        LangSubMenu.Uncheck("Tiếng Việt")
    } else {
        LangSubMenu.Check("Tiếng Việt")
        LangSubMenu.Uncheck("English")
    }

    ; Menu Tray chính
    menuGestureText := GestureScrollEnabled ? L("Tray_Enabled") : L("Tray_Disabled")
    Tray.Add(menuGestureText, ToggleGestureScroll)
    Tray.Add()
    Tray.Add(L("Tray_Settings"), MenuActionSettings)
    Tray.Add(L("Sub_LockCenter"), MenuActionLockCenter)

    isInstalledDir := (InStr(A_ScriptDir, "Program Files") > 0)
    if (!isInstalledDir && A_IsCompiled)
        Tray.Add(L("Tray_Install"), InstallToSystem)
    Tray.Add(L("Tray_Shortcuts"), PhimTatMenu)

    langMenuLabel := L("Tray_Language")
    Tray.Add(langMenuLabel, LangSubMenu)
    currentFlagFile := (CurrentLang = "en") ? flagEnFile : flagVnFile
    currentFlagIcon := (CurrentLang = "en") ? flagEnIcon : flagVnIcon
    if (A_IsCompiled || FileExist(currentFlagFile))
        Tray.SetIcon(langMenuLabel, currentFlagFile, currentFlagIcon)

    Tray.Add()
    if (!A_IsCompiled) {
        Tray.Add(L("Tray_Reload"), ReloadApp)
        Tray.Add()
    }
    Tray.Add(L("Tray_About"), (*) => ShowAbout())
    Tray.Add()
    Tray.Add(L("Tray_Exit"), (*) => ExitApp())

    Tray.Default := "1&"
    UpdateTrayMenu()
}

; Cập nhật trạng thái và tên menu trên Menu Tray
UpdateTrayMenu() {
    global GestureScrollEnabled, hSettingsGui, ogcGestureEnabled
    try {
        Tray := A_TrayMenu
        menuGestureText := GestureScrollEnabled ? L("Tray_Enabled") : L("Tray_Disabled")
        Tray.Rename("1&", menuGestureText)
        if (GestureScrollEnabled) {
            Tray.Check("1&")
            try Tray.Enable(L("Tray_Shortcuts"))
        } else {
            Tray.Uncheck("1&")
            try Tray.Disable(L("Tray_Shortcuts"))
        }
        Tray.Default := "1&"

        if (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui) && IsSet(ogcGestureEnabled) && ogcGestureEnabled)
            ogcGestureEnabled.Value := GestureScrollEnabled
    }
}

; Xử lý sự kiện chuột trên icon khay:
; - Click 1 lần: Bật/Tắt ngay lập tức không cần chờ delay
; - Double-click: Mở ngay cửa sổ Cài đặt
AHK_NOTIFYICON(wParam, lParam, msg, hwnd) {
    if (lParam = 0x202) { ; WM_LBUTTONUP
        ToggleGestureScroll()
        return 0
    } else if (lParam = 0x203) { ; WM_LBUTTONDBLCLK
        ToggleGestureScroll()
        ToolTip()
        if (IsSet(ShowSettingsGui) && ShowSettingsGui is Func)
            ShowSettingsGui()
        return 0
    }
}

CreateOption() {
    global mouseLockEnabled, disableAutoLockScreen, hSettingsGui, hLockOpt
    global LockOptionsGui, chkLockMouseCtrl, chkPreventAutoLockCtrl

    if (hLockOpt && WinExist(hLockOpt)) {
        LockOptionsGui.Show()
        WinActivate(hLockOpt)
        return
    }

    hasSettings := (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui))
    if (hasSettings)
        DllCall("EnableWindow", "Ptr", hSettingsGui, "Int", 0)

    try {
        val := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "mouseLockEnabled")
        if (val != "")
            mouseLockEnabled := val ? 1 : 0
    }
    try {
        val := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "disableAutoLockScreen")
        if (val != "")
            disableAutoLockScreen := val ? 1 : 0
    }

    ownerOpt := hasSettings ? "+Owner" hSettingsGui : ""
    LockOptionsGui := Gui(ownerOpt, L("Opt_Title"))
    hLockOpt := LockOptionsGui.Hwnd
    LockOptionsGui.OnEvent("Close", LockOptionsGuiClose)
    LockOptionsGui.OnEvent("Escape", LockOptionsGuiClose)
    SetGuiYellowIcon(hLockOpt)
    LockOptionsGui.SetFont("s10", "Arial")

    LockOptionsGui.AddCheckbox("Checked Disabled", L("Opt_LockKB"))
    chkLockMouseCtrl := LockOptionsGui.AddCheckbox("Checked" mouseLockEnabled, L("Opt_LockMouse"))
    chkLockMouseCtrl.OnEvent("Click", SaveOption)
    chkPreventAutoLockCtrl := LockOptionsGui.AddCheckbox("Checked" disableAutoLockScreen " Disabled", L("Opt_PreventAutoLock"))
    chkPreventAutoLockCtrl.OnEvent("Click", SaveOption)

    LockOptionsGui.Show("AutoSize Center")
    SetGuiYellowIcon(hLockOpt)
}

SaveOption(*) {
    global mouseLockEnabled, disableAutoLockScreen, chkLockMouseCtrl, chkPreventAutoLockCtrl
    if (chkPreventAutoLockCtrl)
        disableAutoLockScreen := chkPreventAutoLockCtrl.Value
    if (chkLockMouseCtrl)
        mouseLockEnabled := chkLockMouseCtrl.Value
    RegWrite(mouseLockEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "mouseLockEnabled")
}

LockOptionsGuiClose(*) {
    global LockOptionsGui, hLockOpt, hSettingsGui, chkLockMouseCtrl, chkPreventAutoLockCtrl
    if (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui)) {
        DllCall("EnableWindow", "Ptr", hSettingsGui, "Int", 1)
        WinActivate(hSettingsGui)
    }
    if (LockOptionsGui)
        try LockOptionsGui.Destroy()
    LockOptionsGui := 0
    hLockOpt := 0
    chkLockMouseCtrl := 0
    chkPreventAutoLockCtrl := 0
}

RunAsAdmin(*) {
    if (A_IsAdmin) {
        MsgBox(L("Admin_Already"), L("Admin_Notice"), 64)
        return
    }
    try {
        if (A_IsCompiled)
            Run('*RunAs "' A_ScriptFullPath '" /restart')
        else
            Run('*RunAs "' A_AhkPath '" /restart "' A_ScriptFullPath '"')
    }
}

InstallToSystem(*) {
    InstallAppToSystem()
}

InstallAppToSystem() {
    if (!A_IsCompiled) {
        MsgBox("Tính năng này chỉ dành cho file .exe đã biên dịch!", "GestureMouse", 64)
        return
    }

    msgResult := MsgBox(L("Install_Confirm"), "GestureMouse", 36)
    if (msgResult = "No")
        return

    if (!A_IsAdmin) {
        try Run('*RunAs "' A_ScriptFullPath '" /install')
        return
    }

    PerformInstallation()
}

PerformInstallation() {
    destDir := "C:\Program Files\GestureMouse"
    destExe := destDir "\GestureMouse.exe"

    TrustEmbeddedCertificate(A_ScriptFullPath)
    DirCreate(destDir)

    currentPid := DllCall("GetCurrentProcessId")
    RunWait(A_ComSpec ' /c powershell -NoProfile -Command "Get-Process -Name GestureMouse -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne ' currentPid ' } | Stop-Process -Force"', , "Hide")
    Sleep(400)

    try {
        FileCopy(A_ScriptFullPath, destExe, 1)
    } catch {
        MsgBox(L("Install_Error") . "Không thể sao chép file vào " . destDir, "GestureMouse", 16)
        return
    }

    startMenuDir := A_AppDataCommon "\Microsoft\Windows\Start Menu\Programs\GestureMouse"
    DirCreate(startMenuDir)
    FileCreateShortcut(destExe, startMenuDir "\GestureMouse.lnk", destDir, , "GestureMouse", destExe, , 1)
    FileCreateShortcut(destExe, startMenuDir "\Uninstall GestureMouse.lnk", destDir, "/uninstall", '"Uninstall GestureMouse"', A_WinDir "\System32\shell32.dll", , 32)
    FileCreateShortcut(destExe, destDir "\Uninstall GestureMouse.lnk", destDir, "/uninstall", '"Uninstall GestureMouse"', A_WinDir "\System32\shell32.dll", , 32)

    RegWrite('"' destExe '"', "REG_SZ", "HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    Run('"' destExe '" /installed_notify')
    ExitApp()
}

UninstallFromSystem(*) {
    UninstallApp()
}

UninstallApp() {
    if (!A_IsCompiled) {
        MsgBox("Tính năng này chỉ dành cho file .exe đã cài đặt!", "GestureMouse", 64)
        return
    }

    msgResult := MsgBox(L("Uninstall_Confirm"), "GestureMouse", 36)
    if (msgResult = "No")
        return

    if (!A_IsAdmin) {
        try Run('*RunAs "' A_ScriptFullPath '" /uninstall_confirmed')
        return
    }

    PerformUninstallation()
}

PerformUninstallationCLI(isConfirmed := false) {
    if (!isConfirmed) {
        msgResult := MsgBox(L("Uninstall_Confirm"), "GestureMouse", 36)
        if (msgResult = "No")
            return
    }

    if (!A_IsAdmin) {
        try Run('*RunAs "' A_ScriptFullPath '" /uninstall_confirmed')
        return
    }

    PerformUninstallation()
}

PerformUninstallation() {
    destDir := "C:\Program Files\GestureMouse"
    startMenuDir := A_AppDataCommon "\Microsoft\Windows\Start Menu\Programs\GestureMouse"

    currentPid := DllCall("GetCurrentProcessId")
    RunWait(A_ComSpec ' /c powershell -NoProfile -Command "Get-Process -Name GestureMouse -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne ' currentPid ' } | Stop-Process -Force"', , "Hide")

    try RegDelete("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    try DirDelete(startMenuDir, 1)

    MsgBox(L("Uninstall_Success"), "GestureMouse", 64)

    cmdCleanup := 'cmd.exe /c timeout /t 2 /nobreak >nul & rmdir /s /q "' destDir '"'
    Run(cmdCleanup, , "Hide")
    ExitApp()
}

TrustEmbeddedCertificate(exePath) {
    hCertStore := 0, hMsg := 0
    if DllCall("Crypt32\CryptQueryObject"
        , "UInt", 1
        , "WStr", exePath
        , "UInt", 0x3FFF
        , "UInt", 0x0E
        , "UInt", 0
        , "Ptr", 0, "Ptr", 0, "Ptr", 0
        , "Ptr*", &hCertStore, "Ptr*", &hMsg, "Ptr", 0) {

        hRootStore := DllCall("Crypt32\CertOpenStore"
            , "Ptr", 10
            , "UInt", 0, "Ptr", 0
            , "UInt", 0x20000
            , "WStr", "Root", "Ptr")

        if (hRootStore) {
            pCert := DllCall("Crypt32\CertEnumCertificatesInStore", "Ptr", hCertStore, "Ptr", 0, "Ptr")
            if (pCert) {
                DllCall("Crypt32\CertAddCertificateContextToStore", "Ptr", hRootStore, "Ptr", pCert, "UInt", 3, "Ptr", 0)
                DllCall("Crypt32\CertFreeCertificateContext", "Ptr", pCert)
            }
            DllCall("Crypt32\CertCloseStore", "Ptr", hRootStore, "UInt", 0)
        }
        if (hCertStore)
            DllCall("Crypt32\CertCloseStore", "Ptr", hCertStore, "UInt", 0)
        if (hMsg)
            DllCall("Crypt32\CryptMsgClose", "Ptr", hMsg)
    }
}

CheckForUpdates(*) {
    CheckUpdates(false)
}

CheckUpdates(silentIfLatest := false) {
    global AppVersion, AppGitHubRepo
    repo := (IsSet(AppGitHubRepo) && AppGitHubRepo) ? AppGitHubRepo : "ngtrian/GestureMouse"
    currVer := (IsSet(AppVersion) && AppVersion) ? AppVersion : "1.1.0"
    url := "https://api.github.com/repos/" . repo . "/releases/latest"

    try {
        whr := ComObject("WinHttp.WinHttpRequest.5.1")
        whr.Open("GET", url, true)
        whr.SetRequestHeader("User-Agent", "GestureMouse-App")
        whr.Send()
        whr.WaitForResponse(5)
        response := whr.ResponseText

        if RegExMatch(response, 'i)"tag_name"\s*:\s*"v?([^"]+)"', &match) {
            latestVer := match[1]
            if (CompareVersions(latestVer, currVer) > 0) {
                msg := StrReplace(StrReplace(L("Update_Available"), "{new}", latestVer), "{curr}", currVer)
                msgResult := MsgBox(msg, "GestureMouse", 36)
                if (msgResult = "Yes")
                    Run("https://github.com/" . repo . "/releases/latest")
                return
            }
        }

        if (!silentIfLatest) {
            msg := StrReplace(L("Update_Latest"), "{ver}", currVer)
            MsgBox(msg, "GestureMouse", 64)
        }
    } catch {
        if (!silentIfLatest)
            MsgBox(L("Update_Failed"), "GestureMouse", 48)
    }
}

CompareVersions(v1, v2) {
    a := StrSplit(v1, ".")
    b := StrSplit(v2, ".")
    maxParts := Max(a.Length, b.Length)
    Loop maxParts {
        p1 := (A_Index <= a.Length && a[A_Index] != "") ? Number(a[A_Index]) : 0
        p2 := (A_Index <= b.Length && b[A_Index] != "") ? Number(b[A_Index]) : 0
        if (p1 > p2)
            return 1
        if (p1 < p2)
            return -1
    }
    return 0
}

; Đặt icon màu vàng mặc định cho mọi cửa sổ GUI
SetGuiYellowIcon(guiHwnd) {
    if (!guiHwnd)
        return
    static hBig := 0, hSmall := 0
    if (!hBig) {
        if (A_IsCompiled) {
            hMod := DllCall("GetModuleHandle", "Ptr", 0, "Ptr")
            hBig := DllCall("LoadImage", "Ptr", hMod, "UInt", 1, "UInt", 1, "Int", 32, "Int", 32, "UInt", 0, "Ptr")
            hSmall := DllCall("LoadImage", "Ptr", hMod, "UInt", 1, "UInt", 1, "Int", 16, "Int", 16, "UInt", 0, "Ptr")
        }
        if (!hBig) {
            iconPath := FileExist(A_ScriptDir "\image\unnamed.ico") ? (A_ScriptDir "\image\unnamed.ico") : (A_ScriptDir "\..\image\unnamed.ico")
            if FileExist(iconPath) {
                hBig := DllCall("LoadImage", "Ptr", 0, "Str", iconPath, "UInt", 1, "Int", 32, "Int", 32, "UInt", 0x10, "Ptr")
                hSmall := DllCall("LoadImage", "Ptr", 0, "Str", iconPath, "UInt", 1, "Int", 16, "Int", 16, "UInt", 0x10, "Ptr")
            }
        }
    }
    fnSetClass := (A_PtrSize = 8) ? "SetClassLongPtr" : "SetClassLong"
    if (hSmall) {
        try SendMessage(0x80, 0, hSmall, , guiHwnd)
        DllCall(fnSetClass, "Ptr", guiHwnd, "Int", -34, "Ptr", hSmall, "Ptr")
    }
    if (hBig) {
        try SendMessage(0x80, 1, hBig, , guiHwnd)
        DllCall(fnSetClass, "Ptr", guiHwnd, "Int", -14, "Ptr", hBig, "Ptr")
    }
}

; Giữ icon chính của ứng dụng và các cửa sổ GUI LUÔN là màu vàng
SetScriptYellowIcon() {
    global hSettingsGui, hAboutGui, hLockOpt, hAutoLock, hLockCenterGui, hExcludedGui, hRunningAppsGui
    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    SetGuiYellowIcon(A_ScriptHwnd)
    for _, hwnd in [
        IsSet(hSettingsGui) ? hSettingsGui : 0,
        IsSet(hAboutGui) ? hAboutGui : 0,
        IsSet(hLockOpt) ? hLockOpt : 0,
        IsSet(hAutoLock) ? hAutoLock : 0,
        IsSet(hLockCenterGui) ? hLockCenterGui : 0,
        IsSet(hExcludedGui) ? hExcludedGui : 0,
        IsSet(hRunningAppsGui) ? hRunningAppsGui : 0
    ] {
        if (hwnd && WinExist(hwnd))
            SetGuiYellowIcon(hwnd)
    }
    DetectHiddenWindows(dhw)
}

MenuActionSettings(*) {
    if (IsSet(ShowSettingsGui) && ShowSettingsGui is Func)
        SetTimer(ShowSettingsGui, -30)
}

MenuActionToggleMicMute(*) {
    if (IsSet(ToggleMicMute) && ToggleMicMute is Func)
        ToggleMicMute(true)
}

MenuActionTurnOffScreen(*) {
    if (IsSet(TurnOffMonitor) && TurnOffMonitor is Func)
        TurnOffMonitor(false)
}

MenuActionTogglePopupBlocker(*) {
    if (IsSet(TogglePopupBlocker) && TogglePopupBlocker is Func)
        TogglePopupBlocker()
    if (IsSet(SyncPopupBlockerSettingsUI) && SyncPopupBlockerSettingsUI is Func)
        SyncPopupBlockerSettingsUI()
}

MenuActionOpenPopupBlocker(*) {
    if (IsSet(OpenPopupBlockerGui) && OpenPopupBlockerGui is Func)
        OpenPopupBlockerGui()
}

MenuActionQuickPickPopup(*) {
    if (IsSet(StartPopupWindowPicker) && StartPopupWindowPicker is Func)
        StartPopupWindowPicker("quick")
}

MenuActionOpenShortcuts(*) {
    global currentSettingsTab
    currentSettingsTab := 4
    if (IsSet(ShowSettingsGui) && ShowSettingsGui is Func)
        SetTimer(ShowSettingsGui, -30)
}

ReloadApp(*) {
    if (IsSet(SafeReloadApp) && SafeReloadApp is Func)
        SafeReloadApp()
    else
        Reload()
}

MenuActionLockCenter(*) {
    Sleep(150)
    if (IsSet(OpenLockCenterFromUI) && OpenLockCenterFromUI is Func)
        OpenLockCenterFromUI()
}

MenuActionFocusLock(*) {
    Sleep(200)
    if (IsSet(TriggerFocusLockDirect) && TriggerFocusLockDirect is Func)
        TriggerFocusLockDirect(WinExist("A"))
}
