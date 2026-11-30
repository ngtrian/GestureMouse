; Menu.ahk - Quản lý Menu Tray, Cài đặt và Giới thiệu (AutoHotkey v2)
#Requires AutoHotkey v2.0

global PhimTatMenu := Menu()
global LangMenuObj := Menu()
global hSettingsGui := 0
global hAboutGui := 0
global hLockOpt := 0
global hAutoLock := 0
global hExcludedGui := 0
global hRunningAppsGui := 0
global hLockCenterGui := 0

InitMenu() {
    ; Khởi tạo ngôn ngữ và các module nền
    InitLanguage()
    InitGestureScroll()
    InitUtilityHotkeys()
    InitExcludedApps()
    InitScreenOff()
    InitAlwaysOnTop()
    InitAppWindowSwitcher()
    InitMicMute()
    InitPopupBlocker()
    InitLockManager()
    InitMoveResize()
    InitMinimizeRestore()

    ; Xây dựng menu khay hệ thống ban đầu
    RebuildTrayMenu()

    ; Đăng ký sự kiện nhấp chuột trên icon khay (Click: Bật/Tắt ngay, Double-click: Mở Cài đặt)
    OnMessage(0x404, AHK_NOTIFYICON)

    ; Cập nhật biểu tượng, tray tip và GUI độ sáng lần đầu
    UpdateTrayIcon()
    UpdateTrayTip()
    InitBrightnessGui()

    ; Khởi tạo sẵn WebView2 Settings ở trạng thái ẩn sau 1.5s để lần mở đầu tiên tức thì
    if (IsSet(PrewarmSettingsWebView) && PrewarmSettingsWebView is Func)
        SetTimer(PrewarmSettingsWebView, -1500)
}

; Cập nhật tray tip tổng hợp
UpdateTrayTip() {
    global Brightness, GuiOn, GestureScrollEnabled, isLocked, mouseLockEnabled, lockMode, focusWndTitle, lockTimerActive
    global AppVersion

    trayTip := L("Tip_Title")
    gestureTip := L("Tip_Gesture") . (GestureScrollEnabled ? L("Tip_On") : L("Tip_Off")) . "`n"
    if (isLocked) {
        if (lockMode == 1) {
            shortTitle := SubStr(focusWndTitle, 1, 20) . (StrLen(focusWndTitle) > 20 ? "..." : "")
            lockKeyboardTip := "Focus Lock: " . shortTitle . "`n"
        } else {
            lockKeyboardTip := L("Tip_LockKB") . L("Tip_On") . "`n"
        }
    } else {
        lockKeyboardTip := L("Tip_LockKB") . L("Tip_Off") . "`n"
    }
    lockMouseTip := L("Tip_LockMouse") . (mouseLockEnabled && isLocked ? L("Tip_On") : L("Tip_Off")) . "`n"
    lockTimerTip := (lockTimerActive) ? (L("Tip_LockTimer") . GetActiveTimerStatusText() . "`n") : ""

    trayTip .= gestureTip . lockKeyboardTip . lockMouseTip . lockTimerTip

    ; Độ sáng
    brightnessPercent := Round((255 - Brightness) / 255 * 100)
    trayTip .= L("Tip_Brightness") . brightnessPercent . "%" . (GuiOn ? L("Tip_GuiOn") : L("Tip_GuiOff"))
    if (IsSet(AOTPinnedWindows) && IsObject(AOTPinnedWindows) && AOTPinnedWindows.Count > 0)
        trayTip .= "`n" . L("AOT_TrayCount") . AOTPinnedWindows.Count

    A_IconTip := trayTip
}

; Xây dựng lại toàn bộ menu khay theo ngôn ngữ hiện tại
RebuildTrayMenu() {
    global GestureScrollEnabled, CurrentLang, PhimTatMenu, LangMenuObj
    global ScreenOffEnabled, ScreenOffHotkey

    try A_TrayMenu.Delete()
    try PhimTatMenu.Delete()
    try LangMenuObj.Delete()

    ; Sub-menu Phím tắt (gắn với GestureScrollEnabled)
    global MicMuteHotkey, PopupBlockerEnabled, PopupPickHotkey
    PhimTatMenu.Add(L("Sub_PlainText"), MenuActionPastePlainText)
    PhimTatMenu.Add(L("Sub_Mute"), MenuActionToggleSystemMute)
    micHkTxt := (MicMuteHotkey != "") ? ("`t" . FormatMicHotkeyText(MicMuteHotkey)) : ""
    PhimTatMenu.Add(L("Sub_MicMute") . micHkTxt, MenuActionToggleMicMute)
    screenHkTxt := (ScreenOffEnabled && ScreenOffHotkey != "") ? ("`t" . FormatScreenOffHotkeyText(ScreenOffHotkey)) : ""
    PhimTatMenu.Add(L("Sub_ScreenOff") . screenHkTxt, MenuActionTurnOffScreen)
    PhimTatMenu.Add()
    PhimTatMenu.Add(L("Sub_PopupBlocker"), MenuActionTogglePopupBlocker)
    if (PopupBlockerEnabled)
        PhimTatMenu.Check(L("Sub_PopupBlocker"))
    else
        PhimTatMenu.Uncheck(L("Sub_PopupBlocker"))
    pickHkTxt := (PopupPickHotkey != "") ? ("`t" . FormatPopupPickHotkeyText(PopupPickHotkey)) : ""
    PhimTatMenu.Add(L("Sub_PopupQuickPick") . pickHkTxt, MenuActionQuickPickPopup)
    PhimTatMenu.Add(L("Sub_PopupBlockerRules"), MenuActionOpenPopupBlocker)
    PhimTatMenu.Add()
    PhimTatMenu.Add(L("Sub_ShortcutSettings"), MenuActionOpenShortcuts)

    ; Sub-menu Ngôn ngữ / Language kèm icon lá cờ
    if (A_IsCompiled) {
        flagVnFile := A_ScriptFullPath, flagVnIcon := -312
        flagEnFile := A_ScriptFullPath, flagEnIcon := -313
    } else {
        flagVnFile := A_ScriptDir . "\image\flag_vn.ico", flagVnIcon := 1
        flagEnFile := A_ScriptDir . "\image\flag_en.ico", flagEnIcon := 1
    }

    LangMenuObj.Add("Tiếng Việt", SetLangVI)
    if (A_IsCompiled || FileExist(flagVnFile))
        LangMenuObj.SetIcon("Tiếng Việt", flagVnFile, flagVnIcon)

    LangMenuObj.Add("English", SetLangEN)
    if (A_IsCompiled || FileExist(flagEnFile))
        LangMenuObj.SetIcon("English", flagEnFile, flagEnIcon)

    if (CurrentLang = "en") {
        LangMenuObj.Check("English")
        LangMenuObj.Uncheck("Tiếng Việt")
    } else {
        LangMenuObj.Check("Tiếng Việt")
        LangMenuObj.Uncheck("English")
    }

    ; Menu Tray chính
    menuGestureText := GestureScrollEnabled ? L("Tray_Enabled") : L("Tray_Disabled")
    A_TrayMenu.Add(menuGestureText, MenuActionToggleGesture)
    A_TrayMenu.Add()
    A_TrayMenu.Add(L("Tray_Settings"), MenuActionSettings)
    lockCenterMenuTxt := RegExReplace(L("Sub_LockCenter"), "\t.*$", "") . ((IsSet(LockCenterHotkey) && LockCenterHotkey != "") ? ("`t" . FormatHotkeyText(LockCenterHotkey)) : "")
    A_TrayMenu.Add(lockCenterMenuTxt, MenuActionLockCenter)

    ; Mục Cài đặt vào hệ thống (chỉ hiển thị khi file .exe chưa nằm trong Program Files)
    isInstalledDir := (InStr(A_ScriptDir, "Program Files") > 0)
    if (!isInstalledDir && A_IsCompiled) {
        A_TrayMenu.Add(L("Tray_Install"), InstallToSystemMenu)
    }

    A_TrayMenu.Add(L("Tray_Shortcuts"), PhimTatMenu)

    ; Menu chọn ngôn ngữ
    langMenuLabel := L("Tray_Language")
    A_TrayMenu.Add(langMenuLabel, LangMenuObj)
    currentFlagFile := (CurrentLang = "en") ? flagEnFile : flagVnFile
    currentFlagIcon := (CurrentLang = "en") ? flagEnIcon : flagVnIcon
    if (A_IsCompiled || FileExist(currentFlagFile))
        A_TrayMenu.SetIcon(langMenuLabel, currentFlagFile, currentFlagIcon)

    A_TrayMenu.Add()
    if (!A_IsCompiled) {
        A_TrayMenu.Add(L("Tray_Reload"), ReloadAppMenu)
        A_TrayMenu.Add()
    }
    A_TrayMenu.Add(L("Tray_About"), ShowAbout)
    A_TrayMenu.Add()
    A_TrayMenu.Add(L("Tray_Exit"), ExitMenu)

    A_TrayMenu.Default := "1&"
    UpdateTrayMenu()
}

; Cập nhật trạng thái và tên menu trên Menu Tray
UpdateTrayMenu() {
    global GestureScrollEnabled
    try {
        menuGestureText := GestureScrollEnabled ? L("Tray_Enabled") : L("Tray_Disabled")
        A_TrayMenu.Rename("1&", menuGestureText)
        if (GestureScrollEnabled) {
            A_TrayMenu.Check("1&")
            try A_TrayMenu.Enable(L("Tray_Shortcuts"))
        } else {
            A_TrayMenu.Uncheck("1&")
            try A_TrayMenu.Disable(L("Tray_Shortcuts"))
        }
        A_TrayMenu.Default := "1&"

        if (IsSet(SyncSettingsWebViewState))
            SyncSettingsWebViewState()
    }
}

; Xử lý sự kiện chuột trên icon khay:
; - Click 1 lần: Bật/Tắt ngay lập tức
; - Double-click: Mở ngay cửa sổ Cài đặt
AHK_NOTIFYICON(wParam, lParam, msg, hwnd) {
    if (lParam = 0x202) { ; WM_LBUTTONUP
        ToggleGestureScroll()
        return 0
    } else if (lParam = 0x203) { ; WM_LBUTTONDBLCLK
        ToggleGestureScroll()
        ToolTip()
        OpenSettings()
        return 0
    }
}

; Menu callbacks
MenuActionToggleGesture(*) {
    ToggleGestureScroll()
}

MenuActionSettings(*) {
    SetTimer(() => OpenSettings(), -30)
}

MenuActionOpenShortcuts(*) {
    SetTimer(() => OpenSettings("shortcuts"), -30)
}

MenuActionPastePlainText(*) {
    Sleep(100)
    ClipSaved := ClipboardAll()
    text := A_Clipboard
    text := RegExReplace(text, "^[\s\r\n]+|[\s\r\n]+$", "")
    A_Clipboard := text
    if (ClipWait(1))
        Send("^v")
    Sleep(50)
    A_Clipboard := ClipSaved
}

MenuActionToggleSystemMute(*) {
    SoundSetMute(-1)
}

MenuActionTurnOffScreen(*) {
    TurnOffMonitor(false)
}

MenuActionToggleMicMute(*) {
    ToggleMicMute(true)
}

MenuActionTogglePopupBlocker(*) {
    TogglePopupBlocker()
    if (IsSet(SyncSettingsWebViewState))
        SyncSettingsWebViewState()
}

MenuActionOpenPopupBlocker(*) {
    if (IsSet(OpenSettingsPopupBlocker) && OpenSettingsPopupBlocker is Func)
        SetTimer(() => OpenSettingsPopupBlocker(), -30)
    else
        OpenPopupBlockerGui()
}

MenuActionQuickPickPopup(*) {
    StartPopupWindowPicker("quick")
}

MenuActionLockCenter(*) {
    SetTimer(() => OpenLockCenterFromUI(), -1)
}

SetLangVI(*) {
    SetLanguage("vi")
}

SetLangEN(*) {
    SetLanguage("en")
}

ReloadAppMenu(*) {
    if (IsSet(SafeReloadApp))
        SafeReloadApp()
    else
        Reload()
}

ExitMenu(*) {
    ExitApp()
}

; Chạy quyền Admin
RunAsAdmin(*) {
    if (A_IsAdmin) {
        MsgBox(L("Admin_Already"), L("Admin_Notice"), "Iconi")
        return
    }
    try {
        if (A_IsCompiled)
            Run('*RunAs "' . A_ScriptFullPath . '" /restart')
        else
            Run('*RunAs "' . A_AhkPath . '" /restart "' . A_ScriptFullPath . '"')
    }
}

InstallToSystemMenu(*) {
    InstallAppToSystem()
}

InstallAppToSystem() {
    if (!A_IsCompiled) {
        MsgBox("Tính năng này chỉ dành cho file .exe đã biên dịch!", "GestureMouse", "Iconi")
        return
    }

    res := MsgBox(L("Install_Confirm"), "GestureMouse", "YesNo Icon?")
    if (res != "Yes")
        return

    if (!A_IsAdmin) {
        try Run('*RunAs "' . A_ScriptFullPath . '" /install')
        return
    }

    PerformInstallation()
}

PerformInstallation() {
    destDir := "C:\Program Files\GestureMouse"
    destExe := destDir . "\GestureMouse.exe"

    TrustEmbeddedCertificate(A_ScriptFullPath)
    DirCreate(destDir)

    currentPid := DllCall("GetCurrentProcessId")
    RunWait(A_ComSpec ' /c powershell -NoProfile -Command "Get-Process -Name GestureMouse -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne ' currentPid ' } | Stop-Process -Force"',, "Hide")
    Sleep(400)

    try {
        FileCopy(A_ScriptFullPath, destExe, 1)
    } catch as err {
        MsgBox(L("Install_Error") . "Không thể sao chép file vào " . destDir . "`n" . err.Message, "GestureMouse", "Iconx")
        return
    }

    startMenuDir := A_AppDataCommon . "\Microsoft\Windows\Start Menu\Programs\GestureMouse"
    DirCreate(startMenuDir)
    FileCreateShortcut(destExe, startMenuDir . "\GestureMouse.lnk", destDir,, "GestureMouse", destExe,, 1)
    FileCreateShortcut(destExe, startMenuDir . "\Uninstall GestureMouse.lnk", destDir, "/uninstall", "Uninstall GestureMouse", A_WinDir . "\System32\shell32.dll",, 32)
    FileCreateShortcut(destExe, destDir . "\Uninstall GestureMouse.lnk", destDir, "/uninstall", "Uninstall GestureMouse", A_WinDir . "\System32\shell32.dll",, 32)

    RegWrite('"' . destExe . '"', "REG_SZ", "HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    Run('"' . destExe . '" /installed_notify')
    ExitApp()
}

UninstallFromSystem(*) {
    UninstallApp()
}

UninstallApp() {
    if (!A_IsCompiled) {
        MsgBox("Tính năng này chỉ dành cho file .exe đã cài đặt!", "GestureMouse", "Iconi")
        return
    }

    res := MsgBox(L("Uninstall_Confirm"), "GestureMouse", "YesNo Icon?")
    if (res != "Yes")
        return

    if (!A_IsAdmin) {
        try Run('*RunAs "' . A_ScriptFullPath . '" /uninstall_confirmed')
        return
    }

    PerformUninstallation()
}

PerformUninstallationCLI(isConfirmed := false) {
    if (!isConfirmed) {
        res := MsgBox(L("Uninstall_Confirm"), "GestureMouse", "YesNo Icon?")
        if (res != "Yes")
            return
    }

    if (!A_IsAdmin) {
        try Run('*RunAs "' . A_ScriptFullPath . '" /uninstall_confirmed')
        return
    }

    PerformUninstallation()
}

PerformUninstallation() {
    destDir := "C:\Program Files\GestureMouse"
    startMenuDir := A_AppDataCommon . "\Microsoft\Windows\Start Menu\Programs\GestureMouse"

    currentPid := DllCall("GetCurrentProcessId")
    RunWait(A_ComSpec ' /c powershell -NoProfile -Command "Get-Process -Name GestureMouse -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne ' currentPid ' } | Stop-Process -Force"',, "Hide")

    try RegDelete("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    try DirDelete(startMenuDir, true)

    MsgBox(L("Uninstall_Success"), "GestureMouse", "Iconi")

    cmdCleanup := 'cmd.exe /c timeout /t 2 /nobreak >nul & rmdir /s /q "' . destDir . '"'
    Run(cmdCleanup,, "Hide")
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
        , "Ptr*", 0, "Ptr*", 0, "Ptr*", 0
        , "Ptr*", &hCertStore, "Ptr*", &hMsg, "Ptr*", 0) {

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
            DllCall("Crypt32\CertCloseStore", "Ptr", hCertStore, "Ptr", 0)
        if (hMsg)
            DllCall("Crypt32\CryptMsgClose", "Ptr", hMsg)
    }
}

CheckUpdates(silentIfLatest := false) {
    global AppVersion, AppGitHubRepo
    repo := (IsSet(AppGitHubRepo) && AppGitHubRepo != "") ? AppGitHubRepo : "ngtrian/GestureMouse"
    currVer := (IsSet(AppVersion) && AppVersion != "") ? AppVersion : "1.2.0"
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
                if (MsgBox(msg, "GestureMouse", "YesNo Icon?") = "Yes")
                    Run("https://github.com/" . repo . "/releases/latest")
                return
            }
        }

        if (!silentIfLatest) {
            msg := StrReplace(L("Update_Latest"), "{ver}", currVer)
            MsgBox(msg, "GestureMouse", "Iconi")
        }
    } catch {
        if (!silentIfLatest)
            MsgBox(L("Update_Failed"), "GestureMouse", "Icon!")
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
            iconPath := A_ScriptDir . "\image\unnamed.ico"
            if FileExist(iconPath) {
                hBig := DllCall("LoadImage", "Ptr", 0, "Str", iconPath, "UInt", 1, "Int", 32, "Int", 32, "UInt", 0x10, "Ptr")
                hSmall := DllCall("LoadImage", "Ptr", 0, "Str", iconPath, "UInt", 1, "Int", 16, "Int", 16, "UInt", 0x10, "Ptr")
            }
        }
    }
    fnSetClass := (A_PtrSize = 8) ? "SetClassLongPtr" : "SetClassLong"
    if (hSmall) {
        try SendMessage(0x80, 0, hSmall, guiHwnd)
        DllCall(fnSetClass, "Ptr", guiHwnd, "Int", -34, "Ptr", hSmall, "Ptr")
    }
    if (hBig) {
        try SendMessage(0x80, 1, hBig, guiHwnd)
        DllCall(fnSetClass, "Ptr", guiHwnd, "Int", -14, "Ptr", hBig, "Ptr")
    }
}

; Giữ icon chính của ứng dụng và các cửa sổ GUI LUÔN là màu vàng
SetScriptYellowIcon() {
    global hSettingsGui, hAboutGui, hLockOpt, hAutoLock, hLockCenterGui, hExcludedGui, hRunningAppsGui
    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    SetGuiYellowIcon(A_ScriptHwnd)
    for hwnd in [hSettingsGui, hAboutGui, hLockOpt, hAutoLock, hLockCenterGui, hExcludedGui, hRunningAppsGui] {
        if (hwnd && WinExist("ahk_id " . hwnd))
            SetGuiYellowIcon(hwnd)
    }
    DetectHiddenWindows(dhw)
}
