; LockManager.ahk - Trung tâm Khóa hợp nhất (Khóa phím & chuột, Khóa màn hình Windows, Focus Lock, Hẹn giờ & Lặp lại) (AutoHotkey v2)
#Requires AutoHotkey v2.0

; ========================================================
; KHAI BÁO BIẾN TOÀN CỤC CHO HỆ THỐNG KHÓA HỢP NHẤT
; ========================================================
global isLocked                  := 0
global isWindowsSessionLocked    := 0
global lockMode                  := 0         ; 0: Full Lock, 1: Focus Lock
global hFocusWnd                 := 0
global focusWndTitle             := ""
global hPendingFocusWnd          := 0
global pendingFocusTitle         := ""

; Cấu hình thiết bị & ngoại lệ
global lockKeyboardEnabled       := 1
global mouseLockEnabled          := 1
global lockMouseClick            := 1
global lockMouseWheel            := 0
global lockMouseMove             := 0
global allowMouseMove            := 1
global allowMouseWheel           := 0
global allowSpace                := 0
global allowMedia                := 0
global allowNav                  := 0
global autoLockIdleEnabled       := 1
global autoLockIdleMinutes       := 5
global showDesktopOnIdleLock     := 0
global idleShowDesktopSavedHwnds := []
global idleShowDesktopActiveHwnd := 0
global idleShowDesktopApplied    := false
global preventScreenOff          := 0
global preventSleep              := 1
global preventSleepUnlimited     := 1
global preventSleepHours         := 0
global preventSleepMinutes       := 30
global lockPowerRequestHandle    := 0
global lockPowerReqSystem        := false
global lockPowerReqDisplay       := false
global UNLOCK_KEYWORD            := "unlock"
global KEYWORD_LENGTH            := 6
global requireCodeForTimerEdit   := 1
global windowsLogonOnly          := 0
global alwaysShowLockToast       := 1

; Cấu hình Trung tâm Khóa gần nhất
global centerLockType            := 0
global centerUseTimer            := 0
global centerTimerMinutes        := 5
global centerRepeat              := 0

; Trạng thái bộ đếm ngược đang chạy
global lockTimerActive           := 0
global lockTimerType             := 0
global lockTimerMinutes          := 5
global lockTimerRepeat           := 0
global lockTimerTargetTick       := 0
global lockTimerLastDisplayed    := ""
global pendingRepeatFullLock     := 0
global pendingRepeatMinutes      := 0

; Handles & UI state
global hKeyboardHook             := 0
global hMouseHook                := 0
global pKeyboardHookCb           := 0
global pMouseHookCb              := 0
global LockUnlockBuffer          := ""
global LockCenterGuiObj          := ""
global hLockCenterGui            := 0
global LockCountdownGuiObj       := ""
global hLockCountdownGui         := 0
global ToastBannerGuiObj         := ""
global hToastBannerGui           := 0
global FocusUnlockGuiObj         := ""
global hFocusUnlockGui           := 0
global FocusShieldGuiObj         := ""
global hFocusShieldGui           := 0
global hPreLockActiveWnd         := 0
global ChangeCodeGuiObj          := ""
global hChangeCodeGui            := 0
global centerEditUnlocked        := 1
global focusCandidateHwnds       := []
global focusCandidateTitles      := []
global LockCenterTooltips        := Map()
global LastLockCenterTipHwnd     := 0
global isLockCenterBuilding      := 0
global lastIdleBusyTick          := 0

; Controls của LockCenter & FocusUnlock
global FocusUnlockCodeInputCtrl := "", FocusUnlockErrorTxtCtrl := ""
global CenterActiveBannerCtrl := "", CenterType0Ctrl := "", CenterType1Ctrl := "", CenterType2Ctrl := ""
global CenterIconKBCtrl := "", CenterIconMouseCtrl := "", CenterIconWarnCtrl := "", CenterBtnLockSettingsCtrl := ""
global CenterTimerGroupCtrl := "", CenterTimingNowCtrl := "", CenterTimingTimerCtrl := ""
global CenterMinutesInputCtrl := "", CenterMinutesUpDownCtrl := "", CenterMinUnitTxtCtrl := ""
global CenterPreset5Ctrl := "", CenterPreset15Ctrl := "", CenterPreset30Ctrl := "", CenterPreset60Ctrl := "", CenterRepeatCheckCtrl := ""
global CenterFocusInfoGroupCtrl := "", CenterFocusSelectLblCtrl := "", CenterFocusWndChoiceCtrl := "", CenterFocusInfoTxtCtrl := ""
global CenterAuthGroupCtrl := "", CenterAuthInputCtrl := "", CenterAuthBtnCtrl := ""
global CenterTimerCardCtrls := [], CenterFocusCardCtrls := []
global CenterBtnApplyCtrl := "", CenterBtnCancelTimerCtrl := "", CenterBtnCloseCtrl := ""
global LockCenterHotkey := "^!l"
global LockCenterRegHk := ""

; ========================================================
; KHỞI TẠO & ĐỌC CẤU HÌNH TỪ REGISTRY
; ========================================================
InitLockManager() {
    LoadLockSettings()
    InitAutoLockTimer()
    ResumePendingRepeatIfNeeded()
    ApplyLockCenterHotkey()
    OnExit(LockCleanup)
}

ApplyLockCenterHotkey() {
    global AllHotkeysEnabled, LockCenterHotkey, LockCenterRegHk
    if (LockCenterRegHk != "") {
        try Hotkey(LockCenterRegHk, LockCenterHotkeyHandler, "Off")
        LockCenterRegHk := ""
    }
    if (AllHotkeysEnabled && LockCenterHotkey != "") {
        try {
            Hotkey(LockCenterHotkey, LockCenterHotkeyHandler, "On")
            LockCenterRegHk := LockCenterHotkey
        }
    }
}

SaveLockCenterHotkey() {
    global LockCenterHotkey
    try RegWrite(LockCenterHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "LockCenterHotkey")
}

LockCenterHotkeyHandler(*) {
    global LockCenterHotkey
    if (InStr(LockCenterHotkey, "^"))
        KeyWait("Ctrl")
    if (InStr(LockCenterHotkey, "!"))
        KeyWait("Alt")
    if (InStr(LockCenterHotkey, "+"))
        KeyWait("Shift")
    if (InStr(LockCenterHotkey, "#")) {
        KeyWait("LWin")
        KeyWait("RWin")
    }
    keyPart := RegExReplace(LockCenterHotkey, "^[*~$#!^+<>]+", "")
    if (keyPart != "")
        try KeyWait(keyPart)
    HandleLockCenterHotkey()
}

LoadLockSettings() {
    global lockKeyboardEnabled, mouseLockEnabled, lockMouseClick, lockMouseWheel, lockMouseMove
    global allowMouseMove, allowMouseWheel, allowSpace, allowMedia, allowNav
    global autoLockIdleEnabled, autoLockIdleMinutes, showDesktopOnIdleLock, UNLOCK_KEYWORD, KEYWORD_LENGTH
    global preventScreenOff, preventSleep, preventSleepUnlimited, preventSleepHours, preventSleepMinutes
    global requireCodeForTimerEdit, windowsLogonOnly, alwaysShowLockToast
    global centerLockType, centerUseTimer, centerTimerMinutes, centerRepeat
    global LockCenterHotkey

    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"

    try {
        savedLcHk := RegRead(regPath, "LockCenterHotkey")
        LockCenterHotkey := savedLcHk
    } catch {
        LockCenterHotkey := "^!l"
    }

    lockKeyboardEnabled := RegReadInt(regPath, "LockKeyboard", 1)
    mouseLockEnabled    := RegReadInt(regPath, "mouseLockEnabled", 1)
    lockMouseClick      := RegReadInt(regPath, "LockMouseClick", 1)
    lockMouseWheel      := RegReadInt(regPath, "LockMouseWheel", 0)
    lockMouseMove       := RegReadInt(regPath, "LockMouseMove", 0)
    allowMouseMove      := RegReadInt(regPath, "AllowMouseMove", 1)
    allowMouseWheel     := RegReadInt(regPath, "AllowMouseWheel", 0)
    allowSpace          := RegReadInt(regPath, "AllowSpace", 0)
    allowMedia          := RegReadInt(regPath, "AllowMedia", 0)
    allowNav            := RegReadInt(regPath, "AllowNav", 0)
    autoLockIdleEnabled := RegReadInt(regPath, "AutoLockIdleEnabled", 1)
    showDesktopOnIdleLock := RegReadInt(regPath, "ShowDesktopOnIdleLock", 0) ? 1 : 0

    val := ""
    try val := RegRead(regPath, "AutoLockIdleMinutes")
    if (val != "") {
        autoLockIdleMinutes := Integer(val)
    } else {
        valOld := ""
        try valOld := RegRead(regPath, "AutoLockMinutes")
        autoLockIdleMinutes := (valOld != "") ? Integer(valOld) : 5
    }

    valKw := ""
    try valKw := RegRead(regPath, "UnlockKeyword")
    if (valKw != "")
        UNLOCK_KEYWORD := valKw
    else if (UNLOCK_KEYWORD = "")
        UNLOCK_KEYWORD := "unlock"
    KEYWORD_LENGTH := StrLen(UNLOCK_KEYWORD)

    valLegacy := ""
    try valLegacy := RegRead(regPath, "DisableAutoLockScreen")
    valScreenOff := ""
    try valScreenOff := RegRead(regPath, "PreventScreenOff")
    preventScreenOff := (valScreenOff != "") ? (valScreenOff ? 1 : 0) : 0

    valSleep := ""
    try valSleep := RegRead(regPath, "PreventSleep")
    if (valSleep != "")
        preventSleep := valSleep ? 1 : 0
    else
        preventSleep := (valLegacy != "") ? (valLegacy ? 1 : 0) : 1

    preventSleepUnlimited := RegReadInt(regPath, "PreventSleepUnlimited", 1) ? 1 : 0
    hrs := RegReadInt(regPath, "PreventSleepHours", 0)
    preventSleepHours := (hrs >= 0 && hrs <= 24) ? hrs : 0
    mins := RegReadInt(regPath, "PreventSleepMinutes", 30)
    preventSleepMinutes := (mins >= 0 && mins <= 59) ? mins : 30

    requireCodeForTimerEdit := RegReadInt(regPath, "RequireCodeForTimerEdit", 1)
    windowsLogonOnly        := RegReadInt(regPath, "WindowsLogonOnly", 0) ? 1 : 0
    alwaysShowLockToast     := RegReadInt(regPath, "AlwaysShowLockToast", 1) ? 1 : 0

    ct := RegReadInt(regPath, "CenterLockType", 0)
    centerLockType := (ct >= 0 && ct <= 2) ? ct : 0
    centerUseTimer := RegReadInt(regPath, "CenterUseTimer", 0) ? 1 : 0
    ctm := RegReadInt(regPath, "CenterTimerMinutes", 5)
    centerTimerMinutes := (ctm > 0) ? ctm : 5
    centerRepeat := RegReadInt(regPath, "CenterRepeat", 0) ? 1 : 0
}

RegReadInt(regPath, valueName, defaultVal) {
    try {
        v := RegRead(regPath, valueName)
        return (v != "") ? Integer(v) : defaultVal
    } catch {
        return defaultVal
    }
}

SaveLockSettings() {
    global lockKeyboardEnabled, mouseLockEnabled, autoLockIdleEnabled, autoLockIdleMinutes, showDesktopOnIdleLock
    global preventScreenOff, preventSleep, windowsLogonOnly, alwaysShowLockToast
    global allowSpace, allowMedia, allowNav, allowMouseMove, allowMouseWheel
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(lockKeyboardEnabled ? 1 : 0, "REG_DWORD", regPath, "LockKeyboard")
    try RegWrite(mouseLockEnabled ? 1 : 0, "REG_DWORD", regPath, "mouseLockEnabled")
    try RegWrite(autoLockIdleEnabled ? 1 : 0, "REG_DWORD", regPath, "AutoLockIdleEnabled")
    try RegWrite(Integer(autoLockIdleMinutes), "REG_DWORD", regPath, "AutoLockIdleMinutes")
    try RegWrite(showDesktopOnIdleLock ? 1 : 0, "REG_DWORD", regPath, "ShowDesktopOnIdleLock")
    try RegWrite(preventScreenOff ? 1 : 0, "REG_DWORD", regPath, "PreventScreenOff")
    try RegWrite(preventSleep ? 1 : 0, "REG_DWORD", regPath, "PreventSleep")
    try RegWrite(windowsLogonOnly ? 1 : 0, "REG_DWORD", regPath, "WindowsLogonOnly")
    try RegWrite(alwaysShowLockToast ? 1 : 0, "REG_DWORD", regPath, "AlwaysShowLockToast")
    try RegWrite(allowSpace ? 1 : 0, "REG_DWORD", regPath, "AllowSpace")
    try RegWrite(allowMedia ? 1 : 0, "REG_DWORD", regPath, "AllowMedia")
    try RegWrite(allowNav ? 1 : 0, "REG_DWORD", regPath, "AllowNav")
    try RegWrite(allowMouseMove ? 1 : 0, "REG_DWORD", regPath, "AllowMouseMove")
    try RegWrite(allowMouseWheel ? 1 : 0, "REG_DWORD", regPath, "AllowMouseWheel")
}

SaveLockCenterPreferences() {
    global centerLockType, centerUseTimer, centerTimerMinutes, centerRepeat
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(centerLockType, "REG_DWORD", regPath, "CenterLockType")
    try RegWrite(centerUseTimer, "REG_DWORD", regPath, "CenterUseTimer")
    try RegWrite(centerTimerMinutes, "REG_DWORD", regPath, "CenterTimerMinutes")
    try RegWrite(centerRepeat, "REG_DWORD", regPath, "CenterRepeat")
}

; ========================================================
; TỰ ĐỘNG KHÓA KHI KHÔNG DÙNG MÁY (IDLE AUTO-LOCK)
; ========================================================
InitAutoLockTimer() {
    global autoLockIdleEnabled, autoLockIdleMinutes, lastIdleBusyTick
    lastIdleBusyTick := A_TickCount
    if (autoLockIdleEnabled && autoLockIdleMinutes > 0)
        SetTimer(CheckAutoLockIdle, 4000)
    else
        SetTimer(CheckAutoLockIdle, 0)
}

IsWindowsLockScreenActive() {
    global isWindowsSessionLocked
    if (isWindowsSessionLocked)
        return true
    hDesk := DllCall("OpenInputDesktop", "UInt", 0, "Int", 0, "UInt", 0x0001, "Ptr")
    if (!hDesk)
        return true
    nameBuf := Buffer(256, 0)
    needed := 0
    DllCall("GetUserObjectInformationW", "Ptr", hDesk, "Int", 2, "Ptr", nameBuf.Ptr, "UInt", 256, "UInt*", &needed)
    DllCall("CloseDesktop", "Ptr", hDesk)
    deskName := StrGet(nameBuf.Ptr, "UTF-16")
    return (deskName != "" && deskName != "Default")
}

CheckAutoLockIdle() {
    global isLocked, lockTimerActive, autoLockIdleEnabled, autoLockIdleMinutes, lastIdleBusyTick
    if (isLocked || lockTimerActive || IsWindowsLockScreenActive()) {
        lastIdleBusyTick := A_TickCount
        return
    }
    if (autoLockIdleEnabled && autoLockIdleMinutes > 0) {
        if (IsUserBusyWatchingVideo()) {
            lastIdleBusyTick := A_TickCount
            return
        }
        idleMs := A_TimeIdlePhysical
        if (lastIdleBusyTick > 0) {
            sinceBusyMs := A_TickCount - lastIdleBusyTick
            if (sinceBusyMs < idleMs)
                idleMs := sinceBusyMs
        }
        idleSeconds := idleMs // 1000
        thresholdSec := autoLockIdleMinutes * 60
        if (idleSeconds >= thresholdSec)
            ActivateLock(0, 0, true)
    }
}

IsUserBusyWatchingVideo() {
    if (IsFullscreenOrPresentationBusy())
        return true
    if (IsDisplayPowerRequired())
        return true
    return false
}

IsDisplayPowerRequired() {
    state := 0
    status := DllCall("powrprof\CallNtPowerInformation", "Int", 16, "Ptr", 0, "UInt", 0, "UInt*", &state, "UInt", 4, "UInt")
    if (status != 0)
        return false
    return ((state & 2) != 0)
}

IsFullscreenOrPresentationBusy() {
    state := 0
    hr := DllCall("shell32\SHQueryUserNotificationState", "Int*", &state)
    if (hr != 0)
        return false
    return (state = 2 || state = 3 || state = 4 || state = 7)
}

; ========================================================
; XỬ LÝ PHÍM TẮT TRUNG TÂM KHÓA & KHÔI PHỤC CHU KỲ LẶP LẠI
; ========================================================
HandleLockCenterHotkey() {
    global isLocked, hPendingFocusWnd, pendingFocusTitle

    if (isLocked) {
        SetTimer(TriggerWindowsAuthPrompt, -1)
        return
    }

    candHwnd := FindBestFocusTarget(WinExist("A"))
    if (candHwnd) {
        hPendingFocusWnd := candHwnd
        try pendingFocusTitle := WinGetTitle("ahk_id " . hPendingFocusWnd)
    }

    ShowLockCenterGUI()
}

OpenLockCenterFromUI(hideOwnerGui := "") {
    global hPendingFocusWnd, pendingFocusTitle, isLocked
    if (isLocked) {
        SetTimer(TriggerWindowsAuthPrompt, -1)
        return
    }
    if (IsObject(hideOwnerGui)) {
        hideOwnerGui.Hide()
        Sleep(20)
    }
    candHwnd := FindBestFocusTarget(WinExist("A"))
    hPendingFocusWnd := candHwnd
    if (hPendingFocusWnd) {
        try pendingFocusTitle := WinGetTitle("ahk_id " . hPendingFocusWnd)
    } else
        pendingFocusTitle := ""
    ShowLockCenterGUI()
}

IsValidFocusTargetWnd(hwnd, allowMinimized := false) {
    global hLockCenterGui, hSettingsGui, hAboutGui, hLockOpt, hAutoLock, hLockCountdownGui, hFocusUnlockGui, hExcludedGui, hChangeCodeGui
    if (!hwnd || !DllCall("IsWindow", "Ptr", hwnd))
        return false
    if (hwnd = hLockCenterGui || hwnd = hSettingsGui || hwnd = hAboutGui || hwnd = hLockOpt || hwnd = hAutoLock || hwnd = hLockCountdownGui || hwnd = hFocusUnlockGui || hwnd = hExcludedGui || hwnd = hChangeCodeGui || hwnd = A_ScriptHwnd)
        return false
    if (!DllCall("IsWindowVisible", "Ptr", hwnd))
        return false

    cloaked := 0
    DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "UInt*", &cloaked, "UInt", 4)
    if (cloaked)
        return false

    if (!allowMinimized) {
        mmState := 0
        try mmState := WinGetMinMax("ahk_id " . hwnd)
        if (mmState = -1)
            return false
    }

    wClass := ""
    try wClass := WinGetClass("ahk_id " . hwnd)
    if (wClass = "Shell_TrayWnd" || wClass = "Shell_SecondaryTrayWnd" || wClass = "NotifyIconOverflowWindow" || wClass = "Progman" || wClass = "WorkerW" || wClass = "#32768" || wClass = "Windows.UI.Core.CoreWindow" || wClass = "DV2ControlHost" || wClass = "TopLevelWindowForOverflowXamlIsland")
        return false

    exStyle := 0
    try exStyle := WinGetExStyle("ahk_id " . hwnd)
    if (exStyle & 0x00000080)
        return false
    if (exStyle & 0x08000000)
        return false
    if (!(exStyle & 0x00040000)) {
        ownerHwnd := DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr")
        if (ownerHwnd && DllCall("IsWindowVisible", "Ptr", ownerHwnd))
            return false
    }

    wTitle := ""
    try wTitle := WinGetTitle("ahk_id " . hwnd)
    if (Trim(wTitle) = "")
        return false
    return true
}

FindBestFocusTarget(preferredHwnd := 0) {
    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    if (IsValidFocusTargetWnd(preferredHwnd, false)) {
        DetectHiddenWindows(dhw)
        return preferredHwnd
    }
    enumState := { hwnds: [], titles: [], seen: Map(), allowMin: false }
    pState := ObjPtrAddRef(enumState)
    static cbBest := 0
    if (!cbBest)
        cbBest := CallbackCreate(EnumFocusWindowsProc, "Fast", 2)
    DllCall("EnumWindows", "Ptr", cbBest, "Ptr", pState)
    ObjRelease(pState)
    DetectHiddenWindows(dhw)
    return (enumState.hwnds.Length >= 1) ? enumState.hwnds[1] : 0
}

EnumFocusWindowsProc(hwnd, lParam) {
    state := ObjFromPtrAddRef(lParam)
    hwndInt := Integer(hwnd)
    if (!state.seen.Has(hwndInt) && IsValidFocusTargetWnd(hwndInt, state.allowMin)) {
        wTitle := ""
        try wTitle := WinGetTitle("ahk_id " . hwndInt)
        state.hwnds.Push(hwndInt)
        state.titles.Push(wTitle)
        state.seen[hwndInt] := true
    }
    return true
}

PopulateFocusCandidates(preferredHwnd := 0) {
    global focusCandidateHwnds, focusCandidateTitles
    focusCandidateHwnds := []
    focusCandidateTitles := []
    selIdx := 1

    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)

    enumState := { hwnds: [], titles: [], seen: Map(), allowMin: true }
    if (IsValidFocusTargetWnd(preferredHwnd, true)) {
        pTitle := ""
        try pTitle := WinGetTitle("ahk_id " . preferredHwnd)
        enumState.hwnds.Push(Integer(preferredHwnd))
        enumState.titles.Push(pTitle)
        enumState.seen[Integer(preferredHwnd)] := true
    }

    pState := ObjPtrAddRef(enumState)
    static cbList := 0
    if (!cbList)
        cbList := CallbackCreate(EnumFocusWindowsProc, "Fast", 2)
    DllCall("EnumWindows", "Ptr", cbList, "Ptr", pState)
    ObjRelease(pState)
    DetectHiddenWindows(dhw)

    focusCandidateHwnds := enumState.hwnds
    focusCandidateTitles := enumState.titles

    items := []
    for t in focusCandidateTitles {
        cleanT := StrReplace(t, "|", "-")
        if (StrLen(cleanT) > 55)
            cleanT := SubStr(cleanT, 1, 55) . "..."
        items.Push(cleanT)
    }
    return { items: items, sel: selIdx }
}

ResumePendingRepeatIfNeeded() {
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    resumeNow := RegReadInt(regPath, "PendingRepeatResumeNow", 0)
    if (resumeNow == 1) {
        rType := RegReadInt(regPath, "PendingRepeatType", 0)
        rMins := RegReadInt(regPath, "PendingRepeatMinutes", 5)
        try RegWrite(0, "REG_DWORD", regPath, "PendingRepeatResumeNow")
        try RegWrite(0, "REG_DWORD", regPath, "PendingRepeatActive")
        rType := (rType = 1) ? 1 : 0
        rMins := (rMins > 0) ? rMins : 5
        StartLockCountdown(rType, rMins, 1)
    }
}

OnWindowsSessionLocked() {
    global isWindowsSessionLocked, lastIdleBusyTick, ToastBannerGuiObj, hToastBannerGui, LockCountdownGuiObj, hLockCountdownGui
    isWindowsSessionLocked := 1
    lastIdleBusyTick := A_TickCount

    SetTimer(HideNotification, 0)
    if (IsObject(ToastBannerGuiObj)) {
        try ToastBannerGuiObj.Destroy()
        ToastBannerGuiObj := ""
    }
    hToastBannerGui := 0
    if (IsObject(LockCountdownGuiObj)) {
        try LockCountdownGuiObj.Destroy()
        LockCountdownGuiObj := ""
    }
    hLockCountdownGui := 0
}

OnWindowsSessionUnlocked() {
    global isLocked, isWindowsSessionLocked, lastIdleBusyTick, pendingRepeatFullLock, pendingRepeatMinutes
    isWindowsSessionLocked := 0
    lastIdleBusyTick := A_TickCount
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"

    waitUnlock := RegReadInt(regPath, "PendingRepeatActive", 0)
    if (waitUnlock == 1) {
        try RegWrite(1, "REG_DWORD", regPath, "PendingRepeatResumeNow")
        try RegWrite(0, "REG_DWORD", regPath, "PendingRepeatActive")
    } else if (isLocked && pendingRepeatFullLock && pendingRepeatMinutes > 0) {
        try RegWrite(0, "REG_DWORD", regPath, "PendingRepeatType")
        try RegWrite(pendingRepeatMinutes, "REG_DWORD", regPath, "PendingRepeatMinutes")
        try RegWrite(1, "REG_DWORD", regPath, "PendingRepeatResumeNow")
        pendingRepeatFullLock := 0
    }

    if (isLocked)
        UnlockKeyboard(true)
}

; ========================================================
; GIAO DIỆN TRUNG TÂM KHÓA HỢP NHẤT (LOCK CENTER GUI)
; ========================================================
ShowLockCenterGUI() {
    global LockCenterGuiObj, hLockCenterGui, LockCenterTooltips, LastLockCenterTipHwnd, isLockCenterBuilding
    global centerEditUnlocked, lockTimerActive, requireCodeForTimerEdit, windowsLogonOnly
    global lockTimerType, centerLockType, centerUseTimer, lockTimerMinutes, centerTimerMinutes, lockTimerRepeat, centerRepeat
    global hPendingFocusWnd
    global CenterActiveBannerCtrl, CenterType0Ctrl, CenterType1Ctrl, CenterType2Ctrl
    global CenterIconKBCtrl, CenterIconMouseCtrl, CenterIconWarnCtrl, CenterBtnLockSettingsCtrl
    global CenterTimerGroupCtrl, CenterTimingNowCtrl, CenterTimingTimerCtrl
    global CenterMinutesInputCtrl, CenterMinutesUpDownCtrl, CenterMinUnitTxtCtrl
    global CenterPreset5Ctrl, CenterPreset15Ctrl, CenterPreset30Ctrl, CenterPreset60Ctrl, CenterRepeatCheckCtrl
    global CenterFocusInfoGroupCtrl, CenterFocusSelectLblCtrl, CenterFocusWndChoiceCtrl, CenterFocusInfoTxtCtrl
    global CenterTimerCardCtrls, CenterFocusCardCtrls
    global CenterAuthGroupCtrl, CenterAuthInputCtrl, CenterAuthBtnCtrl
    global CenterBtnApplyCtrl, CenterBtnCancelTimerCtrl, CenterBtnCloseCtrl
    global CenterTimerCardCtrls, CenterFocusCardCtrls

    if (IsSet(InitLanguage) && (!IsSet(LangTable) || !LangTable.Has("en")))
        InitLanguage()
    LoadLockSettings()

    if (IsObject(LockCenterGuiObj) && hLockCenterGui && WinExist("ahk_id " . hLockCenterGui)) {
        WinActivate("ahk_id " . hLockCenterGui)
        return
    }

    ClearLockCenterTooltip()
    if (IsObject(LockCenterGuiObj))
        try LockCenterGuiObj.Destroy()

    prevWinDelay := SetWinDelay(-1)
    prevCtrlDelay := SetControlDelay(-1)

    isDark := (IsSet(ResolveSettingsIsDark) && ResolveSettingsIsDark is Func) ? ResolveSettingsIsDark() : false
    bgHex      := isDark ? "181A20" : "F5F6FA"
    cardHex    := isDark ? "21242C" : "FFFFFF"
    borderHex  := isDark ? "2F3542" : "CFD7E6"
    textHex    := isDark ? "EDF2F7" : "161E2B"
    mutedHex   := isDark ? "939EB0" : "566376"
    accentHex  := isDark ? "FACC15" : "EAB308"
    accentTxt  := isDark ? "FACC15" : "A16207"
    bannerBg   := isDark ? "2A2515" : "FEF9C3"

    LockCenterGuiObj := Gui("-MaximizeBox -MinimizeBox", L("LC_Title"))
    hLockCenterGui := LockCenterGuiObj.Hwnd
    SetGuiYellowIcon(hLockCenterGui)
    LockCenterGuiObj.BackColor := bgHex
    if (IsSet(ApplySettingsWindowTheme) && ApplySettingsWindowTheme is Func)
        ApplySettingsWindowTheme(hLockCenterGui, isDark)

    isLockCenterBuilding := 1
    LockCenterTooltips := Map()
    LastLockCenterTipHwnd := 0
    CenterTimerCardCtrls := []
    CenterFocusCardCtrls := []

    LockCenterGuiObj.SetFont("s9.5 Norm c" . textHex, "Segoe UI")

    centerEditUnlocked := (lockTimerActive && requireCodeForTimerEdit && !windowsLogonOnly) ? 0 : 1

    dispType := lockTimerActive ? lockTimerType : centerLockType
    dispTiming := lockTimerActive ? 1 : centerUseTimer
    dispMinutes := lockTimerActive ? lockTimerMinutes : centerTimerMinutes
    dispRepeat := lockTimerActive ? lockTimerRepeat : centerRepeat

    chkType0 := (dispType == 0) ? 1 : 0
    chkType1 := (dispType == 1) ? 1 : 0
    chkType2 := (dispType == 2) ? 1 : 0
    chkTimeNow := (dispTiming == 0) ? 1 : 0
    chkTimeSet := (dispTiming == 1) ? 1 : 0

    yOffset := 14

    if (lockTimerActive) {
        LockCenterGuiObj.AddProgress("x16 y14 w446 h38 Background" . borderHex . " c" . borderHex . " -Theme Disabled", 100)
        LockCenterGuiObj.AddProgress("x17 y15 w444 h36 Background" . bannerBg . " c" . bannerBg . " -Theme Disabled", 100)
        LockCenterGuiObj.AddProgress("x16 y14 w4 h38 Background" . accentHex . " c" . accentHex . " -Theme Disabled", 100)
        LockCenterGuiObj.SetFont("s9.5 Bold c" . accentTxt, "Segoe UI")
        CenterActiveBannerCtrl := LockCenterGuiObj.AddText("x28 y14 w424 h38 +0x200 +0x80 +BackgroundTrans", GetActiveTimerStatusText())
        LockCenterGuiObj.SetFont("s9.5 Norm c" . textHex, "Segoe UI")
        yOffset := 62
    } else {
        CenterActiveBannerCtrl := ""
    }

    ; Card 1: Chế độ khóa
    AddLockCenterCard(LockCenterGuiObj, 16, yOffset, 446, 122, L("LC_GroupMode"), cardHex, borderHex, textHex)

    yR1 := yOffset + 32, yR1Btn := yOffset + 30, yR1Icon := yOffset + 33
    yR2 := yOffset + 62, yR3 := yOffset + 92

    CenterType0Ctrl := LockCenterGuiObj.AddRadio("x30 y" . yR1 . " w232 h22 Group Background" . cardHex . " Checked" . chkType0, L("LC_ModeFull"))
    CenterType1Ctrl := LockCenterGuiObj.AddRadio("x30 y" . yR2 . " w414 h22 Background" . cardHex . " Checked" . chkType1, L("LC_ModeScreen"))
    CenterType2Ctrl := LockCenterGuiObj.AddRadio("x30 y" . yR3 . " w414 h22 Background" . cardHex . " Checked" . chkType2, L("LC_ModeFocus"))
    CenterType0Ctrl.OnEvent("Click", OnLockCenterTypeChange)
    CenterType1Ctrl.OnEvent("Click", OnLockCenterTypeChange)
    CenterType2Ctrl.OnEvent("Click", OnLockCenterTypeChange)

    CenterIconKBCtrl := LockCenterGuiObj.AddPicture("x266 y" . yR1Icon . " w20 h20 +0x100 +BackgroundTrans Icon28", A_WinDir . "\System32\ddores.dll")
    CenterIconMouseCtrl := LockCenterGuiObj.AddPicture("x292 y" . yR1Icon . " w20 h20 +0x100 +BackgroundTrans Icon32", A_WinDir . "\System32\ddores.dll")
    CenterIconWarnCtrl := LockCenterGuiObj.AddPicture("x266 y" . yR1Icon . " w20 h20 +0x100 +BackgroundTrans Icon2", A_WinDir . "\System32\user32.dll")
    LockCenterTooltips[CenterIconKBCtrl.Hwnd] := L("LC_TipIconKB")
    LockCenterTooltips[CenterIconMouseCtrl.Hwnd] := L("LC_TipIconMouse")
    LockCenterTooltips[CenterIconWarnCtrl.Hwnd] := L("LC_TipNoDevice")

    LockCenterGuiObj.SetFont("s8.5 Norm c" . textHex, "Segoe UI")
    CenterBtnLockSettingsCtrl := LockCenterGuiObj.AddButton("x326 y" . yR1Btn . " w120 h25", L("LC_BtnSettings"))
    CenterBtnLockSettingsCtrl.OnEvent("Click", OnOpenLockSettingsFromCenter)
    LockCenterGuiObj.SetFont("s9.5 Norm c" . textHex, "Segoe UI")

    focusData := PopulateFocusCandidates(hPendingFocusWnd)

    ySec2 := yOffset + 134
    ; Card 2A: Thời gian & Hẹn giờ
    CenterTimerCardCtrls := AddLockCenterCard(LockCenterGuiObj, 16, ySec2, 446, 152, L("LC_GroupTiming"), cardHex, borderHex, textHex)
    CenterTimerGroupCtrl := ""

    yT1 := ySec2 + 32, yT2 := ySec2 + 62, yPre := ySec2 + 94, yRep := ySec2 + 124

    CenterTimingNowCtrl := LockCenterGuiObj.AddRadio("x30 y" . yT1 . " w414 h22 Group Background" . cardHex . " Checked" . chkTimeNow, L("LC_TimingNow"))
    CenterTimingTimerCtrl := LockCenterGuiObj.AddRadio("x30 y" . yT2 . " w168 h24 Background" . cardHex . " Checked" . chkTimeSet, L("LC_TimingTimer"))
    CenterTimingNowCtrl.OnEvent("Click", OnLockCenterTimingChange)
    CenterTimingTimerCtrl.OnEvent("Click", OnLockCenterTimingChange)

    CenterMinutesInputCtrl := LockCenterGuiObj.AddEdit("x202 y" . yT2 . " w72 h24 Number")
    CenterMinutesUpDownCtrl := LockCenterGuiObj.AddUpDown("Range1-1440", dispMinutes)
    CenterMinutesInputCtrl.OnEvent("Change", OnLockCenterMinEdit)
    CenterMinUnitTxtCtrl := LockCenterGuiObj.AddText("x280 y" . yT2 . " w60 h24 +0x200 +BackgroundTrans", L("LC_UnitMin"))

    presetUnit := L("LC_PresetSuffix")
    LockCenterGuiObj.SetFont("s8.5 Norm c" . textHex, "Segoe UI")
    CenterPreset5Ctrl  := LockCenterGuiObj.AddButton("x202 y" . yPre . " w48 h24", "5" . presetUnit)
    CenterPreset15Ctrl := LockCenterGuiObj.AddButton("x255 y" . yPre . " w48 h24", "15" . presetUnit)
    CenterPreset30Ctrl := LockCenterGuiObj.AddButton("x308 y" . yPre . " w48 h24", "30" . presetUnit)
    CenterPreset60Ctrl := LockCenterGuiObj.AddButton("x361 y" . yPre . " w48 h24", "60" . presetUnit)
    CenterPreset5Ctrl.OnEvent("Click", (*) => SetLockCenterPreset(5))
    CenterPreset15Ctrl.OnEvent("Click", (*) => SetLockCenterPreset(15))
    CenterPreset30Ctrl.OnEvent("Click", (*) => SetLockCenterPreset(30))
    CenterPreset60Ctrl.OnEvent("Click", (*) => SetLockCenterPreset(60))
    LockCenterGuiObj.SetFont("s9.5 Norm c" . textHex, "Segoe UI")

    CenterRepeatCheckCtrl := LockCenterGuiObj.AddCheckbox("x30 y" . yRep . " w414 h22 Background" . cardHex . " Checked" . dispRepeat, L("LC_RepeatCheck"))

    ; Card 2B: Khóa tập trung cửa sổ
    CenterFocusCardCtrls := AddLockCenterCard(LockCenterGuiObj, 16, ySec2, 446, 152, L("LC_GroupFocusInfo"), cardHex, borderHex, textHex)
    CenterFocusInfoGroupCtrl := ""
    LockCenterGuiObj.SetFont("s9 Norm c" . textHex, "Segoe UI")
    yFSel := ySec2 + 34, yFInfo := ySec2 + 70
    CenterFocusSelectLblCtrl := LockCenterGuiObj.AddText("x30 y" . yFSel . " w115 h24 +0x200 +BackgroundTrans", L("LC_FocusSelectLabel"))
    hasFocusItems := (focusData.items.Length > 0)
    ddlOpt := hasFocusItems ? ("Choose" . focusData.sel) : "Disabled"
    ddlContent := hasFocusItems ? focusData.items : [L("LC_FocusNoTarget")]
    CenterFocusWndChoiceCtrl := LockCenterGuiObj.AddDropDownList("x150 y" . yFSel . " w296 " . ddlOpt, ddlContent)
    LockCenterGuiObj.SetFont("s8.5 Norm c" . mutedHex, "Segoe UI")
    CenterFocusInfoTxtCtrl := LockCenterGuiObj.AddText("x30 y" . yFInfo . " w416 h72 +BackgroundTrans", L("LC_FocusDesc"))
    LockCenterGuiObj.SetFont("s9.5 Norm c" . textHex, "Segoe UI")

    yNext := ySec2 + 164
    if (lockTimerActive && requireCodeForTimerEdit && !windowsLogonOnly) {
        AddLockCenterCard(LockCenterGuiObj, 16, yNext, 446, 84, L("LC_AuthPrompt"), cardHex, borderHex, accentTxt)
        yAuthCtrl := yNext + 36
        CenterAuthInputCtrl := LockCenterGuiObj.AddEdit("x30 y" . yAuthCtrl . " w292 h26 Password")
        CenterAuthBtnCtrl := LockCenterGuiObj.AddButton("x330 y" . yAuthCtrl . " w116 h26 Default", L("LC_AuthUnlockBtn"))
        CenterAuthBtnCtrl.OnEvent("Click", OnVerifyCenterAuth)
        yBtn := yNext + 96
    } else {
        CenterAuthGroupCtrl := "", CenterAuthInputCtrl := "", CenterAuthBtnCtrl := ""
        yBtn := yNext
    }

    if (lockTimerActive) {
        defOpt := centerEditUnlocked ? " Default" : ""
        CenterBtnApplyCtrl := LockCenterGuiObj.AddButton("x136 y" . yBtn . " w102 h32" . defOpt, L("LC_BtnUpdate"))
        CenterBtnCancelTimerCtrl := LockCenterGuiObj.AddButton("x244 y" . yBtn . " w118 h32", L("LC_BtnCancelTimer"))
        CenterBtnCloseCtrl := LockCenterGuiObj.AddButton("x368 y" . yBtn . " w94 h32", L("LC_BtnClose"))
        CenterBtnApplyCtrl.OnEvent("Click", OnLockCenterApply)
        CenterBtnCancelTimerCtrl.OnEvent("Click", OnLockCenterCancelTimer)
        CenterBtnCloseCtrl.OnEvent("Click", CloseLockCenterGui)
    } else {
        CenterBtnApplyCtrl := LockCenterGuiObj.AddButton("x242 y" . yBtn . " w120 h32 Default", L("LC_BtnStart"))
        CenterBtnCancelTimerCtrl := ""
        CenterBtnCloseCtrl := LockCenterGuiObj.AddButton("x368 y" . yBtn . " w94 h32", L("LC_BtnCancel"))
        CenterBtnApplyCtrl.OnEvent("Click", OnLockCenterApply)
        CenterBtnCloseCtrl.OnEvent("Click", CloseLockCenterGui)
    }

    if (isDark) {
        for ctrl in [CenterType0Ctrl, CenterType1Ctrl, CenterType2Ctrl, CenterTimingNowCtrl, CenterTimingTimerCtrl, CenterRepeatCheckCtrl] {
            if (IsObject(ctrl))
                try DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", "", "Str", "")
        }
        for ctrl in [CenterBtnLockSettingsCtrl, CenterPreset5Ctrl, CenterPreset15Ctrl, CenterPreset30Ctrl, CenterPreset60Ctrl, CenterBtnApplyCtrl, CenterBtnCancelTimerCtrl, CenterBtnCloseCtrl, CenterAuthBtnCtrl, CenterMinutesInputCtrl, CenterFocusWndChoiceCtrl, CenterAuthInputCtrl] {
            if (IsObject(ctrl))
                try DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
        }
    }

    LockCenterGuiObj.OnEvent("Close", CloseLockCenterGui)
    LockCenterGuiObj.OnEvent("Escape", CloseLockCenterGui)

    totalH := yBtn + 46
    isLockCenterBuilding := 0
    UpdateLockCenterUIState()

    OnMessage(0x200, WM_MOUSEMOVE_LOCKCENTER)
    LockCenterGuiObj.Show("w478 h" . totalH . " Center")
    WinActivate("ahk_id " . hLockCenterGui)
    SetWinDelay(prevWinDelay)
    SetControlDelay(prevCtrlDelay)

    if (lockTimerActive && requireCodeForTimerEdit && !windowsLogonOnly && !centerEditUnlocked && IsObject(CenterAuthInputCtrl))
        CenterAuthInputCtrl.Focus()
}

AddLockCenterCard(guiObj, x, y, w, h, title, cardHex, borderHex, titleHex) {
    cBorder := guiObj.AddProgress("x" . x . " y" . y . " w" . w . " h" . h . " Background" . borderHex . " c" . borderHex . " -Theme Disabled", 100)
    cFill   := guiObj.AddProgress("x" . (x + 1) . " y" . (y + 1) . " w" . (w - 2) . " h" . (h - 2) . " Background" . cardHex . " c" . cardHex . " -Theme Disabled", 100)
    guiObj.SetFont("s9.5 Bold c" . titleHex, "Segoe UI")
    cTitle  := guiObj.AddText("x" . (x + 14) . " y" . (y + 8) . " w" . (w - 28) . " h20 +BackgroundTrans", title)
    guiObj.SetFont("s9.5 Norm c" . titleHex, "Segoe UI")
    return [cBorder, cFill, cTitle]
}

UpdateLockCenterDeviceStatusIcons(showIcons) {
    global lockKeyboardEnabled, mouseLockEnabled, CenterIconKBCtrl, CenterIconMouseCtrl, CenterIconWarnCtrl
    if (!showIcons) {
        CenterIconKBCtrl.Visible := false
        CenterIconMouseCtrl.Visible := false
        CenterIconWarnCtrl.Visible := false
        return
    }
    if (lockKeyboardEnabled && mouseLockEnabled) {
        CenterIconKBCtrl.Move(266)
        CenterIconMouseCtrl.Move(292)
        CenterIconKBCtrl.Visible := true
        CenterIconMouseCtrl.Visible := true
        CenterIconWarnCtrl.Visible := false
    } else if (lockKeyboardEnabled) {
        CenterIconKBCtrl.Move(266)
        CenterIconKBCtrl.Visible := true
        CenterIconMouseCtrl.Visible := false
        CenterIconWarnCtrl.Visible := false
    } else if (mouseLockEnabled) {
        CenterIconMouseCtrl.Move(266)
        CenterIconKBCtrl.Visible := false
        CenterIconMouseCtrl.Visible := true
        CenterIconWarnCtrl.Visible := false
    } else {
        CenterIconKBCtrl.Visible := false
        CenterIconMouseCtrl.Visible := false
        CenterIconWarnCtrl.Visible := true
    }
}

WM_MOUSEMOVE_LOCKCENTER(wParam, lParam, msg, hwnd) {
    global LockCenterTooltips, LastLockCenterTipHwnd, hLockCenterGui
    if (!hLockCenterGui || !WinExist("ahk_id " . hLockCenterGui))
        return
    MouseGetPos(,, &idUnderMouse, &ctrlUnderMouse, 2)
    ctrlHwnd := IsInteger(ctrlUnderMouse) ? Integer(ctrlUnderMouse) : 0
    if (idUnderMouse == hLockCenterGui && ctrlHwnd && LockCenterTooltips.Has(ctrlHwnd)) {
        if (LastLockCenterTipHwnd != ctrlHwnd) {
            LastLockCenterTipHwnd := ctrlHwnd
            ToolTip(LockCenterTooltips[ctrlHwnd])
            SetTimer(CheckLockCenterTooltipLeave, 120)
        }
    } else if (LastLockCenterTipHwnd) {
        ClearLockCenterTooltip()
    }
}

ClearLockCenterTooltip() {
    global LastLockCenterTipHwnd
    if (LastLockCenterTipHwnd) {
        ToolTip()
        LastLockCenterTipHwnd := 0
    }
    SetTimer(CheckLockCenterTooltipLeave, 0)
}

CheckLockCenterTooltipLeave() {
    global hLockCenterGui, LockCenterTooltips
    MouseGetPos(,, &idUnderMouse, &ctrlUnderMouse, 2)
    ctrlHwnd := IsInteger(ctrlUnderMouse) ? Integer(ctrlUnderMouse) : 0
    if (!hLockCenterGui || idUnderMouse != hLockCenterGui || !ctrlHwnd || !LockCenterTooltips.Has(ctrlHwnd))
        ClearLockCenterTooltip()
}

UpdateLockCenterUIState() {
    global lockTimerActive, centerEditUnlocked, focusCandidateHwnds, lockKeyboardEnabled, mouseLockEnabled
    global CenterType0Ctrl, CenterType1Ctrl, CenterType2Ctrl, CenterTimingNowCtrl, CenterTimingTimerCtrl
    global CenterBtnLockSettingsCtrl, CenterTimerGroupCtrl, CenterMinutesInputCtrl, CenterMinutesUpDownCtrl, CenterMinUnitTxtCtrl
    global CenterPreset5Ctrl, CenterPreset15Ctrl, CenterPreset30Ctrl, CenterPreset60Ctrl, CenterRepeatCheckCtrl
    global CenterFocusInfoGroupCtrl, CenterFocusSelectLblCtrl, CenterFocusWndChoiceCtrl, CenterFocusInfoTxtCtrl
    global CenterTimerCardCtrls, CenterFocusCardCtrls
    global CenterBtnApplyCtrl, CenterBtnCancelTimerCtrl

    selType := CenterType2Ctrl.Value ? 2 : (CenterType1Ctrl.Value ? 1 : 0)
    isTimer := CenterTimingTimerCtrl.Value ? true : false
    isFull := (selType == 0)
    isFocus := (selType == 2)
    canEdit := centerEditUnlocked ? true : false

    UpdateLockCenterDeviceStatusIcons(true)

    for c in [CenterTimingNowCtrl, CenterTimingTimerCtrl, CenterMinutesInputCtrl, CenterMinutesUpDownCtrl, CenterMinUnitTxtCtrl, CenterPreset5Ctrl, CenterPreset15Ctrl, CenterPreset30Ctrl, CenterPreset60Ctrl, CenterRepeatCheckCtrl]
        if (IsObject(c))
            c.Visible := !isFocus
    for c in CenterTimerCardCtrls
        if (IsObject(c))
            c.Visible := !isFocus

    for c in [CenterFocusSelectLblCtrl, CenterFocusWndChoiceCtrl, CenterFocusInfoTxtCtrl]
        if (IsObject(c))
            c.Visible := isFocus
    for c in CenterFocusCardCtrls
        if (IsObject(c))
            c.Visible := isFocus

    CenterType0Ctrl.Enabled := canEdit
    CenterType1Ctrl.Enabled := canEdit
    CenterType2Ctrl.Enabled := canEdit
    CenterBtnLockSettingsCtrl.Enabled := (canEdit && isFull)
    CenterTimingNowCtrl.Enabled := canEdit
    CenterTimingTimerCtrl.Enabled := canEdit
    CenterPreset5Ctrl.Enabled := canEdit
    CenterPreset15Ctrl.Enabled := canEdit
    CenterPreset30Ctrl.Enabled := canEdit
    CenterPreset60Ctrl.Enabled := canEdit

    CenterBtnApplyCtrl.Enabled := (canEdit && !(isFull && !lockKeyboardEnabled && !mouseLockEnabled))
    if (focusCandidateHwnds.Length >= 1)
        CenterFocusWndChoiceCtrl.Enabled := canEdit
    if (lockTimerActive && IsObject(CenterBtnCancelTimerCtrl))
        CenterBtnCancelTimerCtrl.Enabled := canEdit

    CenterMinutesInputCtrl.Enabled := (canEdit && !isFocus)
    CenterMinutesUpDownCtrl.Enabled := (canEdit && !isFocus)
    CenterRepeatCheckCtrl.Enabled := (canEdit && !isFocus && isTimer)
}

OnOpenLockSettingsFromCenter(*) {
    global lockTimerActive, centerEditUnlocked
    if (lockTimerActive && !centerEditUnlocked)
        return
    ClearLockCenterTooltip()
    OpenSettings("lock")
}

RefreshLockCenterDeviceIcons() {
    global hLockCenterGui
    if (hLockCenterGui && WinExist("ahk_id " . hLockCenterGui))
        UpdateLockCenterUIState()
}

OnLockCenterTypeChange(*) {
    ClearLockCenterTooltip()
    UpdateLockCenterUIState()
}

OnLockCenterTimingChange(*) {
    UpdateLockCenterUIState()
}

OnLockCenterMinEdit(*) {
    global isLockCenterBuilding, CenterTimingTimerCtrl
    if (isLockCenterBuilding)
        return
    if (!CenterTimingTimerCtrl.Value) {
        CenterTimingTimerCtrl.Value := 1
        UpdateLockCenterUIState()
    }
}

SetLockCenterPreset(mins) {
    global isLockCenterBuilding, CenterTimingTimerCtrl, CenterMinutesInputCtrl
    isLockCenterBuilding := 1
    CenterTimingTimerCtrl.Value := 1
    CenterMinutesInputCtrl.Value := mins
    isLockCenterBuilding := 0
    UpdateLockCenterUIState()
}

OnVerifyCenterAuth(*) {
    global UNLOCK_KEYWORD, centerEditUnlocked, CenterAuthInputCtrl, CenterAuthBtnCtrl, CenterBtnApplyCtrl
    if (CenterAuthInputCtrl.Value == UNLOCK_KEYWORD) {
        centerEditUnlocked := 1
        CenterAuthInputCtrl.Enabled := false
        CenterAuthBtnCtrl.Enabled := false
        CenterAuthInputCtrl.Value := ""
        CenterAuthBtnCtrl.Opt("-Default")
        CenterBtnApplyCtrl.Opt("+Default")
        UpdateLockCenterUIState()
        CenterBtnApplyCtrl.Focus()
    } else {
        MsgBox(L("LC_AuthWrong"), L("LC_Title"), "Icon!")
        CenterAuthInputCtrl.Value := ""
        CenterAuthInputCtrl.Focus()
    }
}

OnLockCenterApply(*) {
    global lockTimerActive, centerEditUnlocked, focusCandidateHwnds, hPendingFocusWnd
    global lockKeyboardEnabled, mouseLockEnabled, centerLockType, centerUseTimer, centerTimerMinutes, centerRepeat
    global CenterType1Ctrl, CenterType2Ctrl, CenterTimingTimerCtrl, CenterMinutesInputCtrl, CenterRepeatCheckCtrl, CenterFocusWndChoiceCtrl

    if (lockTimerActive && !centerEditUnlocked)
        return

    selType := CenterType2Ctrl.Value ? 2 : (CenterType1Ctrl.Value ? 1 : 0)
    selTimer := CenterTimingTimerCtrl.Value ? 1 : 0
    selMins := (CenterMinutesInputCtrl.Value != "") ? Integer(CenterMinutesInputCtrl.Value) : 0
    selRepeat := CenterRepeatCheckCtrl.Value ? 1 : 0
    selFocusIdx := CenterFocusWndChoiceCtrl.Value

    if (selType != 2 && selTimer && selMins <= 0) {
        MsgBox(L("LC_ErrMinutes"), L("Hot_ErrTitle"), "Icon!")
        CenterMinutesInputCtrl.Focus()
        return
    }

    targetFocusHwnd := (selFocusIdx >= 1 && selFocusIdx <= focusCandidateHwnds.Length) ? focusCandidateHwnds[selFocusIdx] : hPendingFocusWnd
    if (selType == 2 && (!targetFocusHwnd || !WinExist("ahk_id " . targetFocusHwnd))) {
        MsgBox(L("LC_FocusNoTarget"), L("LC_Title"), "Icon!")
        return
    }

    if (selType == 0 && !lockKeyboardEnabled && !mouseLockEnabled)
        return

    centerLockType := selType
    centerUseTimer := (selType == 2) ? 0 : selTimer
    if (selMins > 0)
        centerTimerMinutes := selMins
    centerRepeat := (selType == 2 || !selTimer) ? 0 : selRepeat
    SaveLockCenterPreferences()

    CloseLockCenterGui()

    if (selType == 2) {
        CancelLockCountdown(false)
        TriggerFocusLockDirect(targetFocusHwnd)
        return
    }

    if (!selTimer) {
        CancelLockCountdown(false)
        if (selType == 1) {
            ClearLockPowerPolicy()
            DllCall("user32.dll\LockWorkStation")
        } else {
            ActivateLock(0)
        }
        return
    }

    StartLockCountdown(selType, selMins, selRepeat)
}

OnLockCenterCancelTimer(*) {
    global lockTimerActive, centerEditUnlocked
    if (lockTimerActive && !centerEditUnlocked)
        return
    CancelLockCountdown(true)
    CloseLockCenterGui()
}

CloseLockCenterGui(*) {
    global LockCenterGuiObj, hLockCenterGui
    ClearLockCenterTooltip()
    OnMessage(0x200, WM_MOUSEMOVE_LOCKCENTER, 0)
    if (IsObject(LockCenterGuiObj)) {
        try LockCenterGuiObj.Destroy()
        LockCenterGuiObj := ""
    }
    hLockCenterGui := 0
}

; ========================================================
; BỘ ĐẾM NGƯỢC HẸN GIỜ & HIỂN THỊ PHÚT -> GIÂY
; ========================================================
FormatCountdownUnit(remainingSec) {
    if (remainingSec < 0)
        remainingSec := 0
    if (remainingSec >= 60)
        return Ceil(remainingSec / 60) . " " . L("LC_UnitMin")
    return remainingSec . " " . L("LC_UnitSec")
}

GetActiveTimerStatusText() {
    global lockTimerActive, lockTimerType, lockTimerTargetTick, lockTimerRepeat
    if (!lockTimerActive)
        return ""
    remSec := Max(0, Ceil((lockTimerTargetTick - A_TickCount) / 1000))
    timeStr := FormatCountdownUnit(remSec)
    modeName := (lockTimerType == 1) ? L("LC_ModeNameScreen") : L("LC_ModeNameFull")
    msg := StrReplace(StrReplace(L("LC_ActiveTimerBanner"), "{mode}", modeName), "{time}", timeStr)
    if (lockTimerRepeat)
        msg .= L("LC_RepeatSuffix")
    return msg
}

StartLockCountdown(type, minutes, repeat := 0) {
    global lockTimerActive, lockTimerType, lockTimerMinutes, lockTimerRepeat
    global lockTimerTargetTick, lockTimerLastDisplayed, LockCountdownGuiObj, hLockCountdownGui
    global pendingRepeatFullLock, pendingRepeatMinutes

    if (minutes <= 0)
        return

    SetTimer(UpdateLockCountdown, 0)
    if (IsObject(LockCountdownGuiObj)) {
        try LockCountdownGuiObj.Destroy()
        LockCountdownGuiObj := ""
    }
    hLockCountdownGui := 0

    pendingRepeatFullLock := 0
    pendingRepeatMinutes := 0
    try RegWrite(0, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PendingRepeatActive")

    lockTimerActive := 1
    lockTimerType := (type == 1) ? 1 : 0
    lockTimerMinutes := Integer(minutes)
    lockTimerRepeat := repeat ? 1 : 0
    lockTimerTargetTick := A_TickCount + (lockTimerMinutes * 60 * 1000)
    lockTimerLastDisplayed := ""

    UpdateLockCountdown()
    SetTimer(UpdateLockCountdown, 1000)

    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
    SetTimer(FocusShieldPostUnlockSweep, -120)
}

MeasureToastTextWidth(hwndCtrl, text) {
    rc := Buffer(16, 0)
    hdc := DllCall("GetDC", "Ptr", hwndCtrl, "Ptr")
    hFont := DllCall("SendMessage", "Ptr", hwndCtrl, "UInt", 0x0031, "Ptr", 0, "Ptr", 0, "Ptr")
    hOld := hFont ? DllCall("SelectObject", "Ptr", hdc, "Ptr", hFont, "Ptr") : 0
    DllCall("DrawText", "Ptr", hdc, "Str", text, "Int", -1, "Ptr", rc.Ptr, "UInt", 0x0C20)
    w := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
    if (w <= 0) {
        sz := Buffer(8, 0)
        DllCall("GetTextExtentPoint32", "Ptr", hdc, "Str", text, "Int", StrLen(text), "Ptr", sz.Ptr)
        w := NumGet(sz, 0, "Int")
    }
    if (hOld)
        DllCall("SelectObject", "Ptr", hdc, "Ptr", hOld, "Ptr")
    DllCall("ReleaseDC", "Ptr", hwndCtrl, "Ptr", hdc)
    return w
}

GetToastWorkArea(&waLeft, &waTop, &waRight, &waBottom) {
    global isLocked, lockMode, hFocusWnd
    MonitorGetWorkArea(1, &waLeft, &waTop, &waRight, &waBottom)
    if (isLocked && lockMode == 1 && hFocusWnd && WinExist("ahk_id " . hFocusWnd)) {
        try {
            WinGetPos(&fx, &fy, &fw, &fh, "ahk_id " . hFocusWnd)
            if (fw > 0 && fh > 0) {
                cx := fx + (fw // 2)
                cy := fy + (fh // 2)
                Loop MonitorGetCount() {
                    MonitorGetWorkArea(A_Index, &mLeft, &mTop, &mRight, &mBottom)
                    if (cx >= mLeft && cx < mRight && cy >= mTop && cy < mBottom) {
                        waLeft := mLeft, waTop := mTop, waRight := mRight, waBottom := mBottom
                        break
                    }
                }
            }
        }
    }
    if (waRight <= waLeft || waBottom <= waTop) {
        waLeft := 0, waTop := 0, waRight := A_ScreenWidth, waBottom := A_ScreenHeight
    }
}

ComputeToastPos(gw, gh, &posX, &posY, stackAboveBanner := false) {
    global hToastBannerGui
    GetToastWorkArea(&waLeft, &waTop, &waRight, &waBottom)
    scale := A_ScreenDPI / 96.0
    margin := Round(16 * scale)
    gap := Round(8 * scale)
    posX := waRight - gw - margin
    posY := waBottom - gh - margin

    if (stackAboveBanner && hToastBannerGui) {
        if (WinExist("ahk_id " . hToastBannerGui) && DllCall("IsWindowVisible", "Ptr", hToastBannerGui)) {
            try {
                WinGetPos(&bx, &by, &bw, &bh, "ahk_id " . hToastBannerGui)
                if (bx >= waLeft && bx < waRight && by >= waTop && by < waBottom) {
                    candidateY := by - gh - gap
                    if (candidateY >= waTop + margin)
                        posY := candidateY
                }
            }
        }
    }
}

RepositionCountdownToast() {
    global hLockCountdownGui
    if (!hLockCountdownGui || !WinExist("ahk_id " . hLockCountdownGui) || !DllCall("IsWindowVisible", "Ptr", hLockCountdownGui))
        return
    try {
        WinGetPos(,, &gw, &gh, "ahk_id " . hLockCountdownGui)
        if (gw <= 0 || gh <= 0)
            return
        ComputeToastPos(gw, gh, &posX, &posY, true)
        WinMove(posX, posY,,, "ahk_id " . hLockCountdownGui)
    }
}

BuildToastGui(msg, wrapLogicalW, &outGuiObj, &outTextCtrl) {
    if (IsObject(outGuiObj))
        try outGuiObj.Destroy()
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x08000000")
    g.MarginX := 16, g.MarginY := 10
    g.BackColor := "1F2421"
    g.SetFont("s9.5 Norm cF0F0F0", "Segoe UI")
    textOpt := "Center +0x80" . (wrapLogicalW > 0 ? (" w" . wrapLogicalW) : "")
    txt := g.AddText(textOpt, msg)
    g.Show("Hide")
    outGuiObj := g
    outTextCtrl := txt
}

FinalizeToastWindow(guiHwnd, gw, gh) {
    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    try {
        WinSetTransparent(235, "ahk_id " . guiHwnd)
        WinSetRegion("0-0 w" . gw . " h" . gh . " R12-12", "ahk_id " . guiHwnd)
    }
    DetectHiddenWindows(dhw)
}

ShowCountdownToast(msg) {
    global LockCountdownGuiObj, hLockCountdownGui
    static sTextCtrl := "", sPadX := 0, sCurCW := 0, sCurCH := 0, sGw := 0, sGh := 0

    if (IsWindowsLockScreenActive())
        return

    if (!IsObject(LockCountdownGuiObj) || !hLockCountdownGui || !WinExist("ahk_id " . hLockCountdownGui) || !IsObject(sTextCtrl)) {
        BuildToastGui(msg, 0, &LockCountdownGuiObj, &sTextCtrl)
        hLockCountdownGui := LockCountdownGuiObj.Hwnd

        dhw := A_DetectHiddenWindows
        DetectHiddenWindows(true)
        gw := 300, gh := 38, cw := 268, ch := 18
        try WinGetPos(,, &gw, &gh, "ahk_id " . hLockCountdownGui)
        try sTextCtrl.GetPos(,, &cw, &ch)
        DetectHiddenWindows(dhw)

        sPadX := gw - cw, sCurCW := cw, sCurCH := ch, sGw := gw, sGh := gh
        FinalizeToastWindow(hLockCountdownGui, sGw, sGh)
        ComputeToastPos(sGw, sGh, &posX, &posY, true)
        LockCountdownGuiObj.Show("x" . posX . " y" . posY . " NoActivate")
        return
    }

    wantCW := MeasureToastTextWidth(sTextCtrl.Hwnd, msg) + 12
    if (wantCW > sCurCW || (sCurCW - wantCW) > 16) {
        sCurCW := wantCW + 8
        sGw := sCurCW + sPadX
        DllCall("SetWindowPos", "Ptr", sTextCtrl.Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", sCurCW, "Int", sCurCH, "UInt", 0x16)
        ComputeToastPos(sGw, sGh, &posX, &posY, true)
        WinMove(posX, posY, sGw, sGh, "ahk_id " . hLockCountdownGui)
        WinSetRegion("0-0 w" . sGw . " h" . sGh . " R12-12", "ahk_id " . hLockCountdownGui)
    }
    sTextCtrl.Value := msg
}

UpdateLockCountdown() {
    global lockTimerActive, lockTimerTargetTick, lockTimerType, lockTimerMinutes, lockTimerRepeat, lockTimerLastDisplayed
    global LockCountdownGuiObj, hLockCountdownGui, hLockCenterGui, CenterActiveBannerCtrl
    global pendingRepeatFullLock, pendingRepeatMinutes

    if (!lockTimerActive) {
        SetTimer(UpdateLockCountdown, 0)
        return
    }

    remMs := lockTimerTargetTick - A_TickCount
    if (remMs <= 0) {
        SetTimer(UpdateLockCountdown, 0)
        if (IsObject(LockCountdownGuiObj)) {
            try LockCountdownGuiObj.Destroy()
            LockCountdownGuiObj := ""
        }
        hLockCountdownGui := 0

        if (hLockCenterGui && WinExist("ahk_id " . hLockCenterGui))
            CloseLockCenterGui()

        execType := lockTimerType
        execMins := lockTimerMinutes
        execRepeat := lockTimerRepeat
        lockTimerActive := 0
        lockTimerLastDisplayed := ""

        regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
        if (execType == 1) {
            if (execRepeat) {
                try RegWrite(1, "REG_DWORD", regPath, "PendingRepeatActive")
                try RegWrite(1, "REG_DWORD", regPath, "PendingRepeatType")
                try RegWrite(execMins, "REG_DWORD", regPath, "PendingRepeatMinutes")
            }
            if (IsSet(UpdateTrayTip))
                UpdateTrayTip()
            ClearLockPowerPolicy()
            DllCall("user32.dll\LockWorkStation")
        } else {
            if (execRepeat) {
                pendingRepeatFullLock := 1
                pendingRepeatMinutes := execMins
                try RegWrite(1, "REG_DWORD", regPath, "PendingRepeatActive")
                try RegWrite(0, "REG_DWORD", regPath, "PendingRepeatType")
                try RegWrite(execMins, "REG_DWORD", regPath, "PendingRepeatMinutes")
            }
            ActivateLock(0)
        }
        return
    }

    remSec := Ceil(remMs / 1000)
    timeStr := FormatCountdownUnit(remSec)
    tpl := (lockTimerType == 1) ? L("LC_CountdownScreen") : L("LC_CountdownFull")
    msg := (lockTimerType == 1 ? "🖥️ " : "🔒 ") . StrReplace(tpl, "{time}", timeStr)
    if (lockTimerRepeat)
        msg .= " 🔁"

    if (msg != lockTimerLastDisplayed) {
        lockTimerLastDisplayed := msg
        ShowCountdownToast(msg)
        if (hLockCenterGui && WinExist("ahk_id " . hLockCenterGui) && IsObject(CenterActiveBannerCtrl))
            CenterActiveBannerCtrl.Value := "⏱️ " . GetActiveTimerStatusText()
    }
}

CancelLockCountdown(showNotice := false) {
    global lockTimerActive, lockTimerLastDisplayed, LockCountdownGuiObj, hLockCountdownGui
    global pendingRepeatFullLock, pendingRepeatMinutes

    SetTimer(UpdateLockCountdown, 0)
    if (IsObject(LockCountdownGuiObj)) {
        try LockCountdownGuiObj.Destroy()
        LockCountdownGuiObj := ""
    }
    hLockCountdownGui := 0
    lockTimerActive := 0
    lockTimerLastDisplayed := ""
    pendingRepeatFullLock := 0
    pendingRepeatMinutes := 0

    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(0, "REG_DWORD", regPath, "PendingRepeatActive")
    try RegWrite(0, "REG_DWORD", regPath, "PendingRepeatResumeNow")

    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
    if (showNotice)
        ShowToastBanner("✔ " . L("LC_TimerCancelled"), 2000)
}

; ========================================================
; THÔNG BÁO TRỰC QUAN (TOAST)
; ========================================================
ShowToastBanner(msg, autoHideMs := 0) {
    global ToastBannerGuiObj, hToastBannerGui

    if (IsWindowsLockScreenActive())
        return

    SetTimer(HideNotification, 0)
    if (IsObject(ToastBannerGuiObj)) {
        try ToastBannerGuiObj.Destroy()
        ToastBannerGuiObj := ""
    }
    hToastBannerGui := 0

    txtCtrl := ""
    BuildToastGui(msg, 0, &ToastBannerGuiObj, &txtCtrl)
    hToastBannerGui := ToastBannerGuiObj.Hwnd

    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    GuiWidth := 320, GuiHeight := 38
    try WinGetPos(,, &GuiWidth, &GuiHeight, "ahk_id " . hToastBannerGui)
    DetectHiddenWindows(dhw)

    GetToastWorkArea(&waLeft, &waTop, &waRight, &waBottom)
    scale := A_ScreenDPI / 96.0
    maxPhysW := Max(Round(320 * scale), Round((waRight - waLeft) * 0.48))
    if (GuiWidth > maxPhysW) {
        wrapLogicalW := Max(220, Round((maxPhysW - Round(32 * scale)) / scale))
        BuildToastGui(msg, wrapLogicalW, &ToastBannerGuiObj, &txtCtrl)
        hToastBannerGui := ToastBannerGuiObj.Hwnd
        dhw := A_DetectHiddenWindows
        DetectHiddenWindows(true)
        try WinGetPos(,, &GuiWidth, &GuiHeight, "ahk_id " . hToastBannerGui)
        DetectHiddenWindows(dhw)
    }

    FinalizeToastWindow(hToastBannerGui, GuiWidth, GuiHeight)
    ComputeToastPos(GuiWidth, GuiHeight, &posX, &posY, false)
    ToastBannerGuiObj.Show("x" . posX . " y" . posY . " NoActivate")
    RepositionCountdownToast()

    if (autoHideMs > 0)
        SetTimer(HideNotification, -autoHideMs)
}

ShowNotification() {
    global isLocked, lockMode, focusWndTitle, windowsLogonOnly, alwaysShowLockToast

    if (IsWindowsLockScreenActive()) {
        if (IsSet(UpdateTrayTip))
            UpdateTrayTip()
        return
    }

    if (isLocked) {
        if (lockMode == 1) {
            shortTitle := (focusWndTitle != "") ? (": " . SubStr(focusWndTitle, 1, 24) . (StrLen(focusWndTitle) > 24 ? "..." : "")) : ""
            hint := windowsLogonOnly ? L("Lock_FocusToastHintWinOnly") : L("Lock_FocusToastHint")
            msg := "🎯 " . L("Lock_NotificationFocus") . shortTitle . " — " . hint
        } else {
            hint := windowsLogonOnly ? L("Lock_ToastHintWinOnly") : L("Lock_ToastHint")
            msg := "🔒 " . L("Lock_NotificationFull") . " — " . hint
        }
        autoHideMs := alwaysShowLockToast ? 0 : 4500
        ShowToastBanner(msg, autoHideMs)
    } else {
        ShowToastBanner("✔ " . L("Lock_Unlocked"), 2500)
    }

    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
    SetTimer(FocusShieldPostUnlockSweep, -120)
}

HideNotification() {
    global ToastBannerGuiObj, hToastBannerGui
    if (IsObject(ToastBannerGuiObj)) {
        try ToastBannerGuiObj.Destroy()
        ToastBannerGuiObj := ""
    }
    hToastBannerGui := 0
    RepositionCountdownToast()
}

; ========================================================
; KÍCH HOẠT & MỞ KHÓA THIẾT BỊ (FULL LOCK / FOCUS LOCK)
; ========================================================
ApplyFocusClipCursor() {
    global isLocked, lockMode, hFocusWnd
    if (!isLocked || lockMode != 1 || !hFocusWnd || !WinExist("ahk_id " . hFocusWnd))
        return
    try {
        WinGetPos(&fX, &fY, &fW, &fH, "ahk_id " . hFocusWnd)
        if (fW > 0 && fH > 0) {
            rect := Buffer(16, 0)
            NumPut("Int", fX, "Int", fY, "Int", fX + fW, "Int", fY + fH, rect)
            DllCall("ClipCursor", "Ptr", rect.Ptr)
        }
    }
}

SetLockPowerRequestFlags(needSystem, needDisplay) {
    global lockPowerRequestHandle, lockPowerReqSystem, lockPowerReqDisplay

    if ((needSystem || needDisplay) && !lockPowerRequestHandle) {
        reasonStr := "GestureMouse LockManager"
        strBuf := Buffer(StrPut(reasonStr, "UTF-16"), 0)
        StrPut(reasonStr, strBuf, "UTF-16")
        ctx := Buffer(8 + A_PtrSize, 0)
        NumPut("UInt", 0, ctx, 0)
        NumPut("UInt", 0x1, ctx, 4)
        NumPut("Ptr", strBuf.Ptr, ctx, 8)
        try {
            h := DllCall("Kernel32\PowerCreateRequest", "Ptr", ctx.Ptr, "Ptr")
            if (h && h != -1)
                lockPowerRequestHandle := h
        }
    }

    if (lockPowerRequestHandle) {
        if (needSystem && !lockPowerReqSystem) {
            try {
                if (DllCall("Kernel32\PowerSetRequest", "Ptr", lockPowerRequestHandle, "Int", 1, "Int"))
                    lockPowerReqSystem := true
            }
        } else if (!needSystem && lockPowerReqSystem) {
            try DllCall("Kernel32\PowerClearRequest", "Ptr", lockPowerRequestHandle, "Int", 1, "Int")
            lockPowerReqSystem := false
        }

        if (needDisplay && !lockPowerReqDisplay) {
            try {
                if (DllCall("Kernel32\PowerSetRequest", "Ptr", lockPowerRequestHandle, "Int", 0, "Int"))
                    lockPowerReqDisplay := true
            }
        } else if (!needDisplay && lockPowerReqDisplay) {
            try DllCall("Kernel32\PowerClearRequest", "Ptr", lockPowerRequestHandle, "Int", 0, "Int")
            lockPowerReqDisplay := false
        }

        if (!needSystem && !needDisplay) {
            try DllCall("Kernel32\CloseHandle", "Ptr", lockPowerRequestHandle)
            lockPowerRequestHandle := 0
        }
    }
}

ApplyLockPowerPolicy() {
    global isLocked, lockMode, preventScreenOff, preventSleep
    global preventSleepUnlimited, preventSleepHours, preventSleepMinutes

    SetTimer(OnPreventSleepTimeout, 0)
    if (!isLocked || (lockMode != 0 && lockMode != 1)) {
        ClearLockPowerPolicy()
        return
    }

    usePreventSleep := preventSleep ? 1 : 0
    if (usePreventSleep && !preventSleepUnlimited) {
        totalMs := (preventSleepHours * 3600 + preventSleepMinutes * 60) * 1000
        if (totalMs <= 0)
            usePreventSleep := 0
        else
            SetTimer(OnPreventSleepTimeout, -totalMs)
    }

    SetLockPowerRequestFlags(usePreventSleep ? true : false, preventScreenOff ? true : false)

    flags := 0x80000000
    if (usePreventSleep)
        flags |= 0x00000001
    if (preventScreenOff)
        flags |= 0x00000002
    DllCall("SetThreadExecutionState", "UInt", flags)
}

ClearLockPowerPolicy() {
    SetTimer(OnPreventSleepTimeout, 0)
    SetLockPowerRequestFlags(false, false)
    DllCall("SetThreadExecutionState", "UInt", 0x80000000)
}

OnPreventSleepTimeout() {
    global isLocked, lockMode, preventScreenOff
    if (!isLocked || (lockMode != 0 && lockMode != 1))
        return
    SetLockPowerRequestFlags(false, preventScreenOff ? true : false)
    flags := 0x80000000
    if (preventScreenOff)
        flags |= 0x00000002
    DllCall("SetThreadExecutionState", "UInt", flags)
}

WakeDisplayOnUnlock() {
    DllCall("SetThreadExecutionState", "UInt", 0x00000002)
    DllCall("mouse_event", "UInt", 0x0001, "Int", 0, "Int", 0, "UInt", 0, "UPtr", 0)
    try PostMessage(0x112, 0xF170, -1,, "Program Manager")
}

MinimizeWindowsForIdleLock() {
    global idleShowDesktopSavedHwnds, idleShowDesktopActiveHwnd, idleShowDesktopApplied

    idleShowDesktopSavedHwnds := []
    idleShowDesktopActiveHwnd := 0
    try idleShowDesktopActiveHwnd := WinGetID("A")

    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    enumState := { hwnds: [], titles: [], seen: Map(), allowMin: false }
    pState := ObjPtrAddRef(enumState)
    static cbIdleEnum := 0
    if (!cbIdleEnum)
        cbIdleEnum := CallbackCreate(EnumFocusWindowsProc, "Fast", 2)
    DllCall("EnumWindows", "Ptr", cbIdleEnum, "Ptr", pState)
    ObjRelease(pState)
    DetectHiddenWindows(dhw)

    curPid := DllCall("GetCurrentProcessId", "UInt")
    for _, hwnd in enumState.hwnds {
        winPid := 0
        try winPid := WinGetPID("ahk_id " . hwnd)
        if (winPid = curPid)
            continue
        idleShowDesktopSavedHwnds.Push(hwnd)
        DllCall("ShowWindowAsync", "Ptr", hwnd, "Int", 6) ; SW_MINIMIZE
    }
    idleShowDesktopApplied := true
}

RestoreWindowsAfterIdleLock() {
    global idleShowDesktopSavedHwnds, idleShowDesktopActiveHwnd, idleShowDesktopApplied

    if (!idleShowDesktopApplied)
        return

    savedHwnds := idleShowDesktopSavedHwnds
    activeHwnd := idleShowDesktopActiveHwnd
    idleShowDesktopSavedHwnds := []
    idleShowDesktopActiveHwnd := 0
    idleShowDesktopApplied := false

    if (savedHwnds.Length = 0)
        return

    ; Khôi phục theo thứ tự ngược lại (từ dưới lên trên) để giữ nguyên Z-order ban đầu
    idx := savedHwnds.Length
    while (idx >= 1) {
        hwnd := savedHwnds[idx]
        if (hwnd && DllCall("IsWindow", "Ptr", hwnd) && DllCall("IsIconic", "Ptr", hwnd))
            DllCall("ShowWindowAsync", "Ptr", hwnd, "Int", 9) ; SW_RESTORE
        idx--
    }

    if (activeHwnd && DllCall("IsWindow", "Ptr", activeHwnd)) {
        Sleep(40)
        try WinActivate("ahk_id " . activeHwnd)
    }
}

ActivateLock(mode := 0, targetHwnd := 0, fromIdle := false) {
    global isLocked, hKeyboardHook, hMouseHook, pKeyboardHookCb, pMouseHookCb
    global lockMode, hFocusWnd, focusWndTitle, mouseLockEnabled, LockUnlockBuffer, showDesktopOnIdleLock

    LoadLockSettings()

    lockMode := (mode == 1) ? 1 : 0
    isLocked := 1
    LockUnlockBuffer := ""

    if (lockMode == 1) {
        hFocusWnd := (targetHwnd && WinExist("ahk_id " . targetHwnd)) ? targetHwnd : FindBestFocusTarget(WinExist("A"))
        if (hFocusWnd) {
            try {
                if (WinGetMinMax("ahk_id " . hFocusWnd) = -1)
                    WinRestore("ahk_id " . hFocusWnd)
                WinActivate("ahk_id " . hFocusWnd)
                Sleep(80)
                focusWndTitle := WinGetTitle("ahk_id " . hFocusWnd)
                ApplyFocusClipCursor()
            } catch {
                lockMode := 0
            }
        } else {
            lockMode := 0
        }
    } else {
        hFocusWnd := 0
        focusWndTitle := ""
    }

    if (lockMode == 0 && !HasUIAccessOrAdmin()) {
        curFg := WinExist("A")
        if (curFg && curFg != A_ScriptHwnd && curFg != hFocusShieldGui && IsElevatedOrTaskManager(curFg)) {
            hPreLockActiveWnd := curFg
            EnsureFocusShieldActive(true)
        } else {
            hPreLockActiveWnd := 0
        }
        SetTimer(EnforceFocusShieldIfElevated, 180)
    } else {
        DestroyFocusShield(false)
    }

    if (!pKeyboardHookCb)
        pKeyboardHookCb := CallbackCreate(KeyboardProc, "Fast", 3)
    if (!hKeyboardHook) {
        hKeyboardHook := DllCall("SetWindowsHookEx", "Int", 13, "Ptr", pKeyboardHookCb, "Ptr", DllCall("GetModuleHandle", "Ptr", 0, "Ptr"), "UInt", 0, "Ptr")
        if (!hKeyboardHook) {
            DestroyFocusShield(false)
            MsgBox(L("Lock_HookError"), "GestureMouse", "Iconx")
            isLocked := 0
            return
        }
    }

    if (!pMouseHookCb)
        pMouseHookCb := CallbackCreate(MouseProc, "Fast", 3)
    if (!hMouseHook && (mouseLockEnabled || lockMode == 1))
        hMouseHook := DllCall("SetWindowsHookEx", "Int", 14, "Ptr", pMouseHookCb, "Ptr", DllCall("GetModuleHandle", "Ptr", 0, "Ptr"), "UInt", 0, "Ptr")

    if (lockMode == 0 && fromIdle && showDesktopOnIdleLock)
        MinimizeWindowsForIdleLock()

    ApplyLockPowerPolicy()
    ShowNotification()
}

TriggerFocusLockDirect(targetHwnd := 0) {
    ActivateLock(1, targetHwnd)
}

ToggleLock(forceState := -1) {
    global isLocked, lockMode
    targetState := (forceState != -1) ? forceState : (!isLocked)
    if (!targetState)
        UnlockKeyboard()
    else
        ActivateLock(lockMode)
}

UnlockKeyboard(fromWindowsSession := false) {
    global isLocked, hKeyboardHook, hMouseHook, LockUnlockBuffer, FocusUnlockGuiObj, hFocusUnlockGui
    global pendingRepeatFullLock, pendingRepeatMinutes

    if (!isLocked)
        return

    isLocked := 0
    SetTimer(EnforceFocusShieldIfElevated, 0)
    LockUnlockBuffer := ""
    DllCall("ClipCursor", "Ptr", 0)

    if (IsObject(FocusUnlockGuiObj)) {
        try FocusUnlockGuiObj.Destroy()
        FocusUnlockGuiObj := ""
    }
    hFocusUnlockGui := 0

    if (hKeyboardHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hKeyboardHook)
        hKeyboardHook := 0
    }
    if (hMouseHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hMouseHook)
        hMouseHook := 0
    }

    ClearLockPowerPolicy()

    DestroyFocusShield(!fromWindowsSession)

    SendLevel(1)
    SendInput("{Ctrl Up}{Alt Up}")
    SendLevel(0)

    RestoreWindowsAfterIdleLock()

    if (!fromWindowsSession)
        WakeDisplayOnUnlock()

    ShowNotification()

    if (!fromWindowsSession && pendingRepeatFullLock && pendingRepeatMinutes > 0) {
        mins := pendingRepeatMinutes
        pendingRepeatFullLock := 0
        pendingRepeatMinutes := 0
        StartLockCountdown(0, mins, 1)
    }

    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
    SetTimer(FocusShieldPostUnlockSweep, -120)
}

; ========================================================
; LOW-LEVEL KEYBOARD HOOK
; ========================================================
GetRealTypedChar(vkCode, scanCode, isShift) {
    if (vkCode = 0x10 || vkCode = 0x11 || vkCode = 0x12 || vkCode = 0x14
        || vkCode = 0x5B || vkCode = 0x5C || vkCode = 0x90 || vkCode = 0x91
        || (vkCode >= 0xA0 && vkCode <= 0xA5))
        return ""

    keyState := Buffer(256, 0)
    outBuff := Buffer(8, 0)
    DllCall("GetKeyboardState", "Ptr", keyState.Ptr)

    NumPut("UChar", isShift ? 0x80 : 0, keyState, 0x10)
    NumPut("UChar", isShift ? 0x80 : 0, keyState, 0xA0)
    NumPut("UChar", isShift ? 0x80 : 0, keyState, 0xA1)
    NumPut("UChar", GetKeyState("CapsLock", "T") ? 0x01 : 0, keyState, 0x14)
    NumPut("UChar", GetKeyState("NumLock", "T") ? 0x01 : 0, keyState, 0x90)

    NumPut("UChar", 0, keyState, 0x11)
    NumPut("UChar", 0, keyState, 0xA2)
    NumPut("UChar", 0, keyState, 0xA3)
    NumPut("UChar", 0, keyState, 0x12)
    NumPut("UChar", 0, keyState, 0xA4)
    NumPut("UChar", 0, keyState, 0xA5)

    fgWnd := WinExist("A")
    tid := fgWnd ? DllCall("GetWindowThreadProcessId", "Ptr", fgWnd, "Ptr", 0, "UInt") : 0
    kbLayout := DllCall("GetKeyboardLayout", "UInt", tid, "Ptr")
    if (!kbLayout)
        kbLayout := DllCall("GetKeyboardLayout", "UInt", 0, "Ptr")

    res := DllCall("ToUnicodeEx", "UInt", vkCode, "UInt", scanCode, "Ptr", keyState.Ptr, "Ptr", outBuff.Ptr, "Int", 4, "UInt", 0, "Ptr", kbLayout)
    if (res > 0) {
        ch := StrGet(outBuff.Ptr, res, "UTF-16")
        if (ch != "" && Ord(SubStr(ch, 1, 1)) >= 32)
            return ch
    }
    return ""
}

KeyboardProc(nCode, wParam, lParam) {
    global isLocked, LockUnlockBuffer, UNLOCK_KEYWORD, KEYWORD_LENGTH, windowsLogonOnly
    global lockMode, hFocusWnd, hFocusUnlockGui, lockKeyboardEnabled, allowSpace, allowMedia, allowNav
    static ctrlState := 0, altState := 0, lShiftState := 0, rShiftState := 0, lastHotkeyPress := 0
    Critical()

    if (nCode < 0 || !isLocked) {
        ctrlState := 0, altState := 0, lShiftState := 0, rShiftState := 0
        return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
    }

    vkCode   := NumGet(lParam, 0, "UInt")
    scanCode := NumGet(lParam, 4, "UInt")
    flags    := NumGet(lParam, 8, "UInt")
    isKeyDown := (wParam = 0x100 || wParam = 0x104)
    isAltDown := (flags & 0x20) != 0

    if (vkCode = 0x11 || vkCode = 0xA2 || vkCode = 0xA3)
        ctrlState := isKeyDown
    if (vkCode = 0x12 || vkCode = 0xA4 || vkCode = 0xA5)
        altState := isKeyDown
    if (vkCode = 0xA0)
        lShiftState := isKeyDown
    else if (vkCode = 0xA1)
        rShiftState := isKeyDown
    else if (vkCode = 0x10)
        lShiftState := isKeyDown, rShiftState := isKeyDown

    isCtrl  := ctrlState || ((DllCall("GetAsyncKeyState", "Int", 0x11) & 0x8000) != 0) || GetKeyState("Ctrl", "P")
    isAlt   := altState || isAltDown || ((DllCall("GetAsyncKeyState", "Int", 0x12) & 0x8000) != 0) || GetKeyState("Alt", "P")
    isShift := lShiftState || rShiftState || ((DllCall("GetAsyncKeyState", "Int", 0x10) & 0x8000) != 0) || GetKeyState("Shift", "P")

    if (isKeyDown && vkCode = 0x4C && isCtrl && isAlt) {
        if (A_TickCount - lastHotkeyPress > 700) {
            lastHotkeyPress := A_TickCount
            ctrlState := 0, altState := 0, lShiftState := 0, rShiftState := 0
            LockUnlockBuffer := ""
            if (lockMode == 1 && !windowsLogonOnly && !(hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui)))
                SetTimer(ShowFocusUnlockGUI, -1)
            else
                SetTimer(TriggerWindowsAuthPrompt, -1)
        }
        return 1
    }

    if (lockMode == 1 && hFocusWnd) {
        if (vkCode = 0x5B || vkCode = 0x5C || (isAlt && (vkCode = 0x09 || vkCode = 0x1B)) || (vkCode = 0x1B && isCtrl))
            return 1
        curActive := WinExist("A")
        if (hFocusUnlockGui && curActive == hFocusUnlockGui)
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
        if (curActive == hFocusWnd)
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
        if (hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui)) {
            try WinActivate("ahk_id " . hFocusUnlockGui)
        } else
            try WinActivate("ahk_id " . hFocusWnd)
        return 1
    }

    if (!windowsLogonOnly && isKeyDown && !(isCtrl && !isAlt)) {
        char := GetRealTypedChar(vkCode, scanCode, isShift)
        if (char != "") {
            LockUnlockBuffer .= char
            if (StrLen(LockUnlockBuffer) >= KEYWORD_LENGTH) {
                lastChars := SubStr(LockUnlockBuffer, -KEYWORD_LENGTH)
                if (lastChars == UNLOCK_KEYWORD) {
                    LockUnlockBuffer := ""
                    SetTimer(TriggerDirectUnlock, -1)
                    return 1
                }
            }
            if (StrLen(LockUnlockBuffer) > 50)
                LockUnlockBuffer := SubStr(LockUnlockBuffer, -30)
        }
    }

    if (isKeyDown) {
        if (allowSpace && vkCode = 0x20)
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
        if (allowMedia && (vkCode >= 0xAD && vkCode <= 0xB3))
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
        if (allowNav && (vkCode >= 0x25 && vkCode <= 0x28 || vkCode = 0x0D || vkCode = 0x1B))
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
    }

    if (!lockKeyboardEnabled)
        return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

    return 1
}

ShowFocusUnlockGUI() {
    global isLocked, lockMode, FocusUnlockGuiObj, hFocusUnlockGui, FocusUnlockCodeInputCtrl, FocusUnlockErrorTxtCtrl
    if (!isLocked || lockMode != 1)
        return
    if (IsObject(FocusUnlockGuiObj) && hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui)) {
        WinActivate("ahk_id " . hFocusUnlockGui)
        FocusUnlockCodeInputCtrl.Focus()
        return
    }

    DllCall("ClipCursor", "Ptr", 0)

    if (IsObject(FocusUnlockGuiObj))
        try FocusUnlockGuiObj.Destroy()
    FocusUnlockGuiObj := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", L("LC_FocusUnlockTitle"))
    hFocusUnlockGui := FocusUnlockGuiObj.Hwnd
    SetGuiYellowIcon(hFocusUnlockGui)

    FocusUnlockGuiObj.SetFont("s9.5 Norm c222222", "Segoe UI")
    FocusUnlockGuiObj.AddText("x16 y14 w308", "🔑 " . L("LC_FocusUnlockPrompt"))
    FocusUnlockCodeInputCtrl := FocusUnlockGuiObj.AddEdit("x16 y38 w308 h24 Password")

    FocusUnlockGuiObj.SetFont("s8.5 Bold cC62828", "Segoe UI")
    FocusUnlockErrorTxtCtrl := FocusUnlockGuiObj.AddText("x16 y66 w308 h16", "")

    FocusUnlockGuiObj.SetFont("s9 Norm", "Segoe UI")
    FocusUnlockGuiObj.AddButton("x16 y88 w94 h28 Default", L("LC_FocusUnlockBtn")).OnEvent("Click", SubmitFocusUnlock)
    FocusUnlockGuiObj.AddButton("x116 y88 w132 h28", L("LC_FocusWinLockBtn")).OnEvent("Click", SwitchFocusToWinLock)
    FocusUnlockGuiObj.AddButton("x254 y88 w70 h28", L("LC_BtnCancel")).OnEvent("Click", CloseFocusUnlockGui)

    FocusUnlockGuiObj.OnEvent("Close", CloseFocusUnlockGui)
    FocusUnlockGuiObj.OnEvent("Escape", CloseFocusUnlockGui)
    FocusUnlockGuiObj.Show("w340 h132 Center")
    WinActivate("ahk_id " . hFocusUnlockGui)
    FocusUnlockCodeInputCtrl.Focus()
}

SubmitFocusUnlock(*) {
    global UNLOCK_KEYWORD, FocusUnlockCodeInputCtrl, FocusUnlockErrorTxtCtrl, FocusUnlockGuiObj, hFocusUnlockGui
    if (FocusUnlockCodeInputCtrl.Value == UNLOCK_KEYWORD) {
        if (IsObject(FocusUnlockGuiObj)) {
            try FocusUnlockGuiObj.Destroy()
            FocusUnlockGuiObj := ""
        }
        hFocusUnlockGui := 0
        UnlockKeyboard(false)
    } else {
        FocusUnlockErrorTxtCtrl.Value := "❌ " . L("LC_AuthWrong")
        FocusUnlockCodeInputCtrl.Value := ""
        FocusUnlockCodeInputCtrl.Focus()
    }
}

SwitchFocusToWinLock(*) {
    global FocusUnlockGuiObj, hFocusUnlockGui
    if (IsObject(FocusUnlockGuiObj)) {
        try FocusUnlockGuiObj.Destroy()
        FocusUnlockGuiObj := ""
    }
    hFocusUnlockGui := 0
    TriggerWindowsAuthPrompt()
}

CloseFocusUnlockGui(*) {
    global FocusUnlockGuiObj, hFocusUnlockGui, isLocked, lockMode, hFocusWnd
    if (IsObject(FocusUnlockGuiObj)) {
        try FocusUnlockGuiObj.Destroy()
        FocusUnlockGuiObj := ""
    }
    hFocusUnlockGui := 0
    if (isLocked && lockMode == 1 && hFocusWnd && WinExist("ahk_id " . hFocusWnd)) {
        try WinActivate("ahk_id " . hFocusWnd)
        ApplyFocusClipCursor()
    }
}

TriggerDirectUnlock() {
    UnlockKeyboard(false)
}

TriggerWindowsAuthPrompt() {
    global FocusUnlockGuiObj, hFocusUnlockGui, hKeyboardHook, hMouseHook
    if (IsObject(FocusUnlockGuiObj)) {
        try FocusUnlockGuiObj.Destroy()
        FocusUnlockGuiObj := ""
    }
    hFocusUnlockGui := 0
    if (hKeyboardHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hKeyboardHook)
        hKeyboardHook := 0
    }
    if (hMouseHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hMouseHook)
        hMouseHook := 0
    }
    DllCall("ClipCursor", "Ptr", 0)
    ClearLockPowerPolicy()
    DestroyFocusShield(false)
    DllCall("user32.dll\LockWorkStation")
}

; ========================================================
; LÁ CHẮN FOCUS KHI CHẠY QUYỀN THƯỜNG GẶP CỬA SỔ ADMIN
; ========================================================
EnsureFocusShieldActive(forceActivate := true) {
    global isLocked, lockMode, FocusShieldGuiObj, hFocusShieldGui
    Critical()
    if (!isLocked || lockMode != 0 || HasUIAccessOrAdmin()) {
        DestroyFocusShield(false)
        return
    }
    if (!IsObject(FocusShieldGuiObj) || !hFocusShieldGui || !WinExist("ahk_id " . hFocusShieldGui)) {
        FocusShieldGuiObj := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale", "")
        FocusShieldGuiObj.BackColor := "000000"
        FocusShieldGuiObj.OnEvent("Escape", FocusShieldFailSafe)
        hFocusShieldGui := FocusShieldGuiObj.Hwnd
        prevDHW := DetectHiddenWindows(true)
        try WinSetTransparent(1, hFocusShieldGui)
        DetectHiddenWindows(prevDHW)

        vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)
        if (vw <= 0 || vh <= 0)
            vx := 0, vy := 0, vw := A_ScreenWidth, vh := A_ScreenHeight
        FocusShieldGuiObj.Show("x" . vx . " y" . vy . " w" . vw . " h" . vh)
        try WinSetTransparent(1, hFocusShieldGui)
        if (!isLocked || lockMode != 0) {
            DestroyFocusShield(false)
            return
        }
    }
    if (forceActivate && hFocusShieldGui && isLocked && lockMode == 0) {
        try WinActivate("ahk_id " . hFocusShieldGui)
    }
}

EnforceFocusShieldIfElevated() {
    global isLocked, lockMode, hFocusShieldGui, hPreLockActiveWnd
    Critical()
    if (!isLocked || lockMode != 0 || HasUIAccessOrAdmin()) {
        SetTimer(EnforceFocusShieldIfElevated, 0)
        DestroyFocusShield(false)
        return
    }
    curFg := WinExist("A")
    if (curFg && curFg != hFocusShieldGui && IsElevatedOrTaskManager(curFg)) {
        if (!isLocked || lockMode != 0) {
            SetTimer(EnforceFocusShieldIfElevated, 0)
            DestroyFocusShield(false)
            return
        }
        if (!hPreLockActiveWnd)
            hPreLockActiveWnd := curFg
        EnsureFocusShieldActive(true)
    }
}

DestroyFocusShield(restorePrev := false) {
    global FocusShieldGuiObj, hFocusShieldGui, hPreLockActiveWnd
    Critical()
    SetTimer(EnforceFocusShieldIfElevated, 0)
    oldHwnd := hFocusShieldGui
    if (IsObject(FocusShieldGuiObj)) {
        try FocusShieldGuiObj.Hide()
        try FocusShieldGuiObj.Destroy()
        FocusShieldGuiObj := ""
    }
    hFocusShieldGui := 0
    if (oldHwnd && DllCall("IsWindow", "Ptr", oldHwnd)) {
        try WinHide("ahk_id " . oldHwnd)
        try DllCall("DestroyWindow", "Ptr", oldHwnd)
    }
    if (restorePrev && hPreLockActiveWnd && WinExist("ahk_id " . hPreLockActiveWnd)) {
        try WinActivate("ahk_id " . hPreLockActiveWnd)
    }
    hPreLockActiveWnd := 0
}

FocusShieldFailSafe(*) {
    global isLocked
    if (!isLocked)
        DestroyFocusShield(false)
}

FocusShieldPostUnlockSweep() {
    global isLocked
    if (!isLocked)
        DestroyFocusShield(false)
}

; ========================================================
; HỘP THOẠI ĐỔI MÃ MỞ KHÓA (GỌI TỪ SETTINGS WEBVIEW2)
; ========================================================
ShowChangeUnlockCodeDialog() {
    global ChangeCodeGuiObj, hChangeCodeGui, hSettingsGui, UNLOCK_KEYWORD
    if (IsObject(ChangeCodeGuiObj) && hChangeCodeGui && WinExist("ahk_id " . hChangeCodeGui)) {
        WinActivate("ahk_id " . hChangeCodeGui)
        return
    }
    ownerOpt := (hSettingsGui && WinExist("ahk_id " . hSettingsGui)) ? ("+Owner" . hSettingsGui . " ") : ""
    ChangeCodeGuiObj := Gui(ownerOpt . "+AlwaysOnTop -MaximizeBox -MinimizeBox", L("Set_ChangeUnlockBtn"))
    hChangeCodeGui := ChangeCodeGuiObj.Hwnd
    SetGuiYellowIcon(hChangeCodeGui)
    ChangeCodeGuiObj.SetFont("s9.5 Norm c222222", "Segoe UI")

    ChangeCodeGuiObj.AddText("x16 y14 w300", L("Unlock_PromptNew"))
    edNew := ChangeCodeGuiObj.AddEdit("x16 y38 w300 h25 Password")
    ChangeCodeGuiObj.AddText("x16 y72 w300", L("Unlock_PromptConfirm"))
    edConf := ChangeCodeGuiObj.AddEdit("x16 y96 w300 h25 Password")

    btnOk := ChangeCodeGuiObj.AddButton("x126 y134 w90 h28 Default", "OK")
    btnCancel := ChangeCodeGuiObj.AddButton("x226 y134 w90 h28", L("LC_BtnCancel"))

    btnOk.OnEvent("Click", OnSaveNewCode)
    btnCancel.OnEvent("Click", CloseChangeCodeGui)
    ChangeCodeGuiObj.OnEvent("Close", CloseChangeCodeGui)
    ChangeCodeGuiObj.OnEvent("Escape", CloseChangeCodeGui)
    ChangeCodeGuiObj.Show("w332 h176 Center")
    edNew.Focus()

    OnSaveNewCode(*) {
        c1 := edNew.Value
        c2 := edConf.Value
        if (StrLen(c1) < 3) {
            MsgBox(L("Unlock_ErrTooShort"), L("Set_ChangeUnlockBtn"), "Icon!")
            edNew.Focus()
            return
        }
        if (c1 !== c2) {
            MsgBox(L("Unlock_ErrMismatch"), L("Set_ChangeUnlockBtn"), "Icon!")
            edConf.Value := ""
            edConf.Focus()
            return
        }
        UNLOCK_KEYWORD := c1
        global KEYWORD_LENGTH := StrLen(UNLOCK_KEYWORD)
        try RegWrite(UNLOCK_KEYWORD, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "UnlockKeyword")
        CloseChangeCodeGui()
        MsgBox(L("Unlock_Success"), L("Set_ChangeUnlockBtn"), "Iconi")
    }

    CloseChangeCodeGui(*) {
        if (IsObject(ChangeCodeGuiObj)) {
            try ChangeCodeGuiObj.Destroy()
            ChangeCodeGuiObj := ""
        }
        hChangeCodeGui := 0
    }
}

; ========================================================
; LOW-LEVEL MOUSE HOOK
; ========================================================
MouseProc(nCode, wParam, lParam) {
    global isLocked, lockMode, hFocusWnd, hFocusUnlockGui, mouseLockEnabled, lockMouseClick
    global lockMouseWheel, lockMouseMove, allowMouseMove, allowMouseWheel
    Critical()

    if (nCode < 0 || !isLocked)
        return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

    if (lockMode == 1 && hFocusWnd) {
        ptX := NumGet(lParam, 0, "Int")
        ptY := NumGet(lParam, 4, "Int")
        ptWnd := DllCall("WindowFromPoint", "Int64", (ptY << 32) | (ptX & 0xFFFFFFFF), "Ptr")
        rootWnd := DllCall("GetAncestor", "Ptr", ptWnd, "UInt", 2, "Ptr")

        if (hFocusUnlockGui && (ptWnd == hFocusUnlockGui || rootWnd == hFocusUnlockGui))
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

        if (ptWnd != hFocusWnd && rootWnd != hFocusWnd)
            return 1
        return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
    }

    if (!mouseLockEnabled)
        return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

    switch wParam {
        case 0x0200:
            if (allowMouseMove)
                return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
            if (lockMouseMove)
                return 1
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

        case 0x020A, 0x020E:
            if (allowMouseWheel)
                return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
            if (lockMouseWheel || mouseLockEnabled)
                return 1
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

        default:
            if (lockMouseClick || mouseLockEnabled)
                return 1
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
    }
}

; ========================================================
; DỌN DẸP KHI THOÁT SCRIPT
; ========================================================
LockCleanup(*) {
    global hKeyboardHook, hMouseHook, pKeyboardHookCb, pMouseHookCb
    DllCall("ClipCursor", "Ptr", 0)
    if (hKeyboardHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hKeyboardHook)
        hKeyboardHook := 0
    }
    if (hMouseHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hMouseHook)
        hMouseHook := 0
    }
    if (pKeyboardHookCb) {
        CallbackFree(pKeyboardHookCb)
        pKeyboardHookCb := 0
    }
    if (pMouseHookCb) {
        CallbackFree(pMouseHookCb)
        pMouseHookCb := 0
    }
    ClearLockPowerPolicy()
    DestroyFocusShield(false)
    RestoreWindowsAfterIdleLock()
}
