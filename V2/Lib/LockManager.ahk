#Warn Unreachable, Off
; LockManager.ahk - Trung tâm Khóa hợp nhất (Khóa phím & chuột, Khóa màn hình Windows, Focus Lock, Hẹn giờ & Lặp lại)
; V1toV2: Removed #NoEnv

#Include "*i Language.ahk"

; ========================================================
; KHAI BÁO BIẾN TOÀN CỤC CHO HỆ THỐNG KHÓA HỢP NHẤT
; ========================================================
global isLocked                  := 0         ; Trạng thái khóa thiết bị (1: Đang khóa, 0: Mở)
global isWindowsSessionLocked    := 0         ; Trạng thái khóa phiên làm việc Windows (Win+L / Lock screen)
global lockMode                  := 0         ; 0: Full Lock, 1: Focus Lock
global hFocusWnd                 := 0         ; HWND cửa sổ đang được Focus Lock
global focusWndTitle             := ""        ; Tiêu đề cửa sổ Focus Lock
global hPendingFocusWnd          := 0         ; HWND cửa sổ active ngay trước khi mở Trung tâm Khóa
global pendingFocusTitle         := ""        ; Tiêu đề cửa sổ mục tiêu tiềm năng

; Cấu hình thiết bị & ngoại lệ (Lưu trong Settings)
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
global preventScreenOff          := 0
global preventSleep              := 1
global preventSleepUnlimited     := 1
global preventSleepHours         := 0
global preventSleepMinutes       := 30
global UNLOCK_KEYWORD            := "unlock"
global KEYWORD_LENGTH            := 6
global requireCodeForTimerEdit   := 1         ; Yêu cầu mã mở khóa khi sửa/hủy hẹn giờ đang chạy
global windowsLogonOnly          := 0         ; Chỉ dùng màn hình khóa Windows để mở khóa (bỏ qua mã riêng)
global alwaysShowLockToast       := 1         ; 1: Luôn hiện thông báo khóa, 0: Tự ẩn sau 4.5 giây

; Cấu hình Trung tâm Khóa gần nhất
global centerLockType            := 0         ; 0: Full Lock, 1: Windows Screen Lock, 2: Focus Lock
global centerUseTimer            := 0         ; 0: Khóa ngay, 1: Hẹn giờ
global centerTimerMinutes        := 5         ; Số phút hẹn giờ mặc định
global centerRepeat              := 0         ; 0: Một lần, 1: Lặp lại định kỳ

; Trạng thái bộ đếm ngược đang chạy
global lockTimerActive           := 0
global lockTimerType             := 0         ; 0: Full Lock, 1: Windows Screen Lock
global lockTimerMinutes          := 5
global lockTimerRepeat           := 0
global lockTimerTargetTick       := 0
global lockTimerLastDisplayed    := ""
global pendingRepeatFullLock     := 0
global pendingRepeatMinutes      := 0

; Handles & UI state
global hKeyboardHook             := 0
global hMouseHook                := 0
global Buffer                    := ""
global hLockCenterGui            := 0
global hLockCountdownGui         := 0
global hToastBannerGui           := 0
global hFocusUnlockGui           := 0
global centerEditUnlocked        := 1
global focusCandidateHwnds       := []
global focusCandidateTitles      := []
global LockCenterTooltips        := Map()
global LastLockCenterTipHwnd     := 0
global isLockCenterBuilding      := 0

; Biến control của GUI Trung tâm Khóa & Mở khóa Focus Lock
global FocusUnlockCodeInput, FocusUnlockErrorTxt
global CenterActiveBanner, CenterType0, CenterType1, CenterType2, CenterIconKB, CenterIconMouse, CenterIconWarn, CenterBtnLockSettings
global hCenterIconKB, hCenterIconMouse, hCenterIconWarn
global CenterTimerGroup, CenterTimingNow, CenterTimingTimer, CenterMinutesInput, CenterMinutesUpDown, CenterMinUnitTxt
global CenterPreset5, CenterPreset15, CenterPreset30, CenterPreset60, CenterRepeatCheck
global CenterFocusInfoGroup, CenterFocusSelectLbl, CenterFocusWndChoice, CenterFocusInfoTxt
global CenterAuthGroup, CenterAuthLabel, CenterAuthInput, CenterAuthBtn
global CenterBtnApply, CenterBtnCancelTimer, CenterBtnClose

; ========================================================
; PHÍM TẮT DUY NHẤT CTRL + ALT + L (HOẠT ĐỘNG MỌI LÚC)
; ========================================================
#HotIf
LockCenterHotkey:
return ; V1toV2: remove if unnecessary
^!l::HK1_l()
return

; ========================================================
; KHỞI TẠO & ĐỌC CẤU HÌNH TỪ REGISTRY
; ========================================================
InitLockManager() {
    LoadLockSettings()
    InitAutoLockTimer()
    ResumePendingRepeatIfNeeded()
}

LoadLockSettings() {
    global
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"

    val := RegRead(regPath, "LockKeyboard")
    lockKeyboardEnabled := (val != "") ? val : 1

    val := RegRead(regPath, "mouseLockEnabled")
    mouseLockEnabled := (val != "") ? val : 1

    val := RegRead(regPath, "LockMouseClick")
    lockMouseClick := (val != "") ? val : 1

    val := RegRead(regPath, "LockMouseWheel")
    lockMouseWheel := (val != "") ? val : 0

    val := RegRead(regPath, "LockMouseMove")
    lockMouseMove := (val != "") ? val : 0

    val := RegRead(regPath, "AllowMouseMove")
    allowMouseMove := (val != "") ? val : 1

    val := RegRead(regPath, "AllowMouseWheel")
    allowMouseWheel := (val != "") ? val : 0

    val := RegRead(regPath, "AllowSpace")
    allowSpace := (val != "") ? val : 0

    val := RegRead(regPath, "AllowMedia")
    allowMedia := (val != "") ? val : 0

    val := RegRead(regPath, "AllowNav")
    allowNav := (val != "") ? val : 0

    val := RegRead(regPath, "AutoLockIdleEnabled")
    autoLockIdleEnabled := (val != "") ? val : 1

    val := RegRead(regPath, "AutoLockIdleMinutes")
    if (val != "")
        autoLockIdleMinutes := val
    else {
        valOld := RegRead(regPath, "AutoLockMinutes")
        autoLockIdleMinutes := (valOld != "") ? valOld : 5
    }

    val := RegRead(regPath, "UnlockKeyword")
    if (val != "")
        UNLOCK_KEYWORD := val
    else if (!UNLOCK_KEYWORD)
        UNLOCK_KEYWORD := "unlock"
    KEYWORD_LENGTH := StrLen(UNLOCK_KEYWORD)

    valLegacy := RegRead(regPath, "DisableAutoLockScreen")
    valScreenOff := RegRead(regPath, "PreventScreenOff")
    if (valScreenOff != "")
        preventScreenOff := valScreenOff ? 1 : 0
    else
        preventScreenOff := 0

    valSleep := RegRead(regPath, "PreventSleep")
    if (valSleep != "")
        preventSleep := valSleep ? 1 : 0
    else
        preventSleep := (valLegacy != "") ? (valLegacy ? 1 : 0) : 1

    valSleepUnlim := RegRead(regPath, "PreventSleepUnlimited")
    preventSleepUnlimited := (valSleepUnlim != "") ? (valSleepUnlim ? 1 : 0) : 1

    valSleepHrs := RegRead(regPath, "PreventSleepHours")
    preventSleepHours := (valSleepHrs != "" && valSleepHrs >= 0 && valSleepHrs <= 24) ? (valSleepHrs + 0) : 0

    valSleepMins := RegRead(regPath, "PreventSleepMinutes")
    preventSleepMinutes := (valSleepMins != "" && valSleepMins >= 0 && valSleepMins <= 59) ? (valSleepMins + 0) : 30

    val := RegRead(regPath, "RequireCodeForTimerEdit")
    requireCodeForTimerEdit := (val != "") ? val : 1

    val := RegRead(regPath, "WindowsLogonOnly")
    windowsLogonOnly := (val != "") ? (val ? 1 : 0) : 0

    val := RegRead(regPath, "AlwaysShowLockToast")
    alwaysShowLockToast := (val != "") ? (val ? 1 : 0) : 1

    val := RegRead(regPath, "CenterLockType")
    centerLockType := (val != "" && val >= 0 && val <= 2) ? val + 0 : 0

    val := RegRead(regPath, "CenterUseTimer")
    centerUseTimer := (val != "") ? (val ? 1 : 0) : 0

    val := RegRead(regPath, "CenterTimerMinutes")
    centerTimerMinutes := (val != "" && val > 0) ? val + 0 : 5

    val := RegRead(regPath, "CenterRepeat")
    centerRepeat := (val != "") ? (val ? 1 : 0) : 0
}

SaveLockCenterPreferences() {
    global centerLockType, centerUseTimer, centerTimerMinutes, centerRepeat
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    RegWrite(centerLockType, "REG_DWORD", regPath, "CenterLockType")
    RegWrite(centerUseTimer, "REG_DWORD", regPath, "CenterUseTimer")
    RegWrite(centerTimerMinutes, "REG_DWORD", regPath, "CenterTimerMinutes")
    RegWrite(centerRepeat, "REG_DWORD", regPath, "CenterRepeat")
}

; ========================================================
; TỰ ĐỘNG KHÓA KHI KHÔNG DÙNG MÁY (IDLE AUTO-LOCK)
; ========================================================
global lastIdleBusyTick := 0

InitAutoLockTimer() {
    global autoLockIdleEnabled, autoLockIdleMinutes, lastIdleBusyTick
    lastIdleBusyTick := A_TickCount
    if (autoLockIdleEnabled && autoLockIdleMinutes > 0)
        SetTimer(CheckAutoLockIdle,4000)
    else
        SetTimer(CheckAutoLockIdle,0)
}

IsWindowsLockScreenActive() {
    global isWindowsSessionLocked
    if (isWindowsSessionLocked)
        return true
    hDesk := DllCall("OpenInputDesktop", "UInt", 0, "Int", 0, "UInt", 0x0001, "Ptr")
    if (!hDesk)
        return true
    nameBuf := Buffer(256, 0) ; V1toV2: if 'nameBuf' is a UTF-16 string, use 'VarSetStrCapacity(&nameBuf, 256)' and replace all instances of 'nameBuf.Ptr' with 'StrPtr(nameBuf)'
    DllCall("GetUserObjectInformationW", "Ptr", hDesk, "Int", 2, "Ptr", nameBuf.Ptr, "UInt", 256, "UInt*", &needed)
    DllCall("CloseDesktop", "Ptr", hDesk)
    deskName := StrGet(nameBuf.Ptr, "UTF-16")
    return (deskName != "" && deskName != "Default")
}

CheckAutoLockIdle:
CheckAutoLockIdle()
return

; Nhận biết người dùng đang xem video / chạy ứng dụng toàn màn hình
IsUserBusyWatchingVideo() {
    ; 1. Đang Fullscreen / Direct3D / Presentation mode (YouTube Fullscreen, VLC Fullscreen, Game...)
    if (IsFullscreenOrPresentationBusy())
        return true

    ; 2. Có ứng dụng yêu cầu giữ màn hình sáng (ES_DISPLAY_REQUIRED): bắt chuẩn video đang phát kể cả khi tắt tiếng (mute) hoặc cửa sổ nhỏ
    if (IsDisplayPowerRequired())
        return true

    return false
}

; Kiểm tra hệ thống có đang nhận yêu cầu giữ màn hình sáng (ES_DISPLAY_REQUIRED = 0x2) hay không
IsDisplayPowerRequired() {
    state := 0
    ; SystemExecutionState = 16
    status := DllCall("powrprof\CallNtPowerInformation", "Int", 16, "Ptr", 0, "UInt", 0, "UInt*", &state, "UInt", 4, "UInt")
    if (status != 0)
        return false
    return ((state & 2) != 0)
}

; Kiểm tra trạng thái Fullscreen / Direct3D Fullscreen / Presentation Mode của Windows
IsFullscreenOrPresentationBusy() {
    state := 0
    hr := DllCall("shell32\SHQueryUserNotificationState", "Int*", &state)
    if (hr != 0)
        return false
    ; 2: QUNS_BUSY (Fullscreen), 3: QUNS_RUNNING_D3D_FULL_SCREEN, 4: QUNS_PRESENTATION_MODE, 7: QUNS_APP
    return (state = 2 || state = 3 || state = 4 || state = 7)
}

; ========================================================
; XỬ LÝ PHÍM TẮT TRUNG TÂM KHÓA & KHÔI PHỤC CHU KỲ LẶP LẠI
; ========================================================
HandleLockCenterHotkey() {
    global isLocked, hLockCenterGui, hPendingFocusWnd, pendingFocusTitle

    if (isLocked) {
        SetTimer(TriggerWindowsAuthPrompt,-1)
        return
    }

    candHwnd := FindBestFocusTarget(WinExist("A"))
    if (candHwnd) {
        hPendingFocusWnd := candHwnd
        pendingFocusTitle := WinGetTitle("ahk_id " hPendingFocusWnd)
    }

    ShowLockCenterGUI()
}

; Gọi từ Settings hoặc Menu Tray để lấy cửa sổ nền bên dưới làm mục tiêu Focus
OpenLockCenterFromUI(hideOwnerGui := "") {
    global hPendingFocusWnd, pendingFocusTitle, isLocked
    if (isLocked) {
        SetTimer(TriggerWindowsAuthPrompt,-1)
        return
    }
    if (hideOwnerGui != "") {
        hideOwnerGui.Hide()
        Sleep(150)
    }
    candHwnd := FindBestFocusTarget(WinExist("A"))
    hPendingFocusWnd := candHwnd
    if (hPendingFocusWnd)
        pendingFocusTitle := WinGetTitle("ahk_id " hPendingFocusWnd)
    else
        pendingFocusTitle := ""
    ShowLockCenterGUI()
}

IsValidFocusTargetWnd(hwnd, allowMinimized := false) {
    global hLockCenterGui, hSettingsGui, hAboutGui, hLockOpt, hAutoLock, hLockCountdownGui, hFocusUnlockGui, hExcludedGui, hWhitelistGui, hChangeCodeGui
    if (!hwnd || !DllCall("IsWindow", "Ptr", hwnd))
        return false
    if (hwnd = hLockCenterGui || hwnd = hSettingsGui || hwnd = hAboutGui || hwnd = hLockOpt || hwnd = hAutoLock || hwnd = hLockCountdownGui || hwnd = hFocusUnlockGui || hwnd = hExcludedGui || hwnd = hWhitelistGui || hwnd = hChangeCodeGui || hwnd = A_ScriptHwnd)
        return false
    if (!DllCall("IsWindowVisible", "Ptr", hwnd))
        return false

    cloaked := 0
    DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "UInt*", &cloaked, "UInt", 4)
    if (cloaked)
        return false

    if (!allowMinimized) {
        mmState := WinGetMinMax("ahk_id " hwnd)
        if (mmState = -1)
            return false
    }

    wClass := WinGetClass("ahk_id " hwnd)
    if (wClass = "Shell_TrayWnd" || wClass = "Shell_SecondaryTrayWnd" || wClass = "NotifyIconOverflowWindow" || wClass = "Progman" || wClass = "WorkerW" || wClass = "#32768" || wClass = "Windows.UI.Core.CoreWindow" || wClass = "DV2ControlHost" || wClass = "TopLevelWindowForOverflowXamlIsland")
        return false

    exStyle := WinGetExStyle("ahk_id " hwnd)
    if (exStyle & 0x00000080) ; WS_EX_TOOLWINDOW
        return false
    if (exStyle & 0x08000000) ; WS_EX_NOACTIVATE
        return false
    if (!(exStyle & 0x00040000)) { ; Nếu không có WS_EX_APPWINDOW, chỉ bỏ qua cửa sổ con có owner đang hiển thị
        ownerHwnd := DllCall("GetWindow", "Ptr", hwnd, "UInt", 4, "Ptr")
        if (ownerHwnd && DllCall("IsWindowVisible", "Ptr", ownerHwnd))
            return false
    }

    wTitle := WinGetTitle("ahk_id " hwnd)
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
    enumState := {hwnds: [], titles: [], seen: Map(), allowMin: false}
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
    if (!state.seen.Has(hwnd) && IsValidFocusTargetWnd(hwnd, state.allowMin)) {
        wTitle := WinGetTitle("ahk_id " hwnd)
        state.hwnds.Push(hwnd)
        state.titles.Push(wTitle)
        state.seen[hwnd] := true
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

    enumState := {hwnds: [], titles: [], seen: Map(), allowMin: true}
    if (IsValidFocusTargetWnd(preferredHwnd, true)) {
        pTitle := WinGetTitle("ahk_id " preferredHwnd)
        enumState.hwnds.Push(preferredHwnd)
        enumState.titles.Push(pTitle)
        enumState.seen[preferredHwnd] := true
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

    ddlList := ""
    for idx, t in focusCandidateTitles {
        cleanT := StrReplace(t, "|", "-")
        if (StrLen(cleanT) > 55)
            cleanT := SubStr(cleanT, 1, 55) . "..."
        ddlList .= (idx > 1 ? "|" : "") . cleanT
    }
    return {list: ddlList, sel: selIdx}
}

ResumePendingRepeatIfNeeded() {
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    resumeNow := RegRead(regPath, "PendingRepeatResumeNow")
    if (resumeNow == 1) {
        rType := RegRead(regPath, "PendingRepeatType")
        rMins := RegRead(regPath, "PendingRepeatMinutes")
        RegWrite(0, "REG_DWORD", regPath, "PendingRepeatResumeNow")
        RegWrite(0, "REG_DWORD", regPath, "PendingRepeatActive")
        rType := (rType = 1) ? 1 : 0
        rMins := (rMins > 0) ? rMins + 0 : 5
        StartLockCountdown(rType, rMins, 1)
    }
}

OnWindowsSessionLocked() {
    global isWindowsSessionLocked, lastIdleBusyTick, hToastBannerGui, hLockCountdownGui
    isWindowsSessionLocked := 1
    lastIdleBusyTick := A_TickCount

    SetTimer(HideNotification,0)
    if (hToastBannerGui) {
        Try Notification.Destroy()
        hToastBannerGui := 0
    }
    if (hLockCountdownGui) {
        Try LockCountdown.Destroy()
        hLockCountdownGui := 0
    }
}

OnWindowsSessionUnlocked() {
    global isLocked, isWindowsSessionLocked, lastIdleBusyTick, pendingRepeatFullLock, pendingRepeatMinutes
    isWindowsSessionLocked := 0
    lastIdleBusyTick := A_TickCount
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"

    waitUnlock := RegRead(regPath, "PendingRepeatActive")
    if (waitUnlock == 1) {
        RegWrite(1, "REG_DWORD", regPath, "PendingRepeatResumeNow")
        RegWrite(0, "REG_DWORD", regPath, "PendingRepeatActive")
    } else if (isLocked && pendingRepeatFullLock && pendingRepeatMinutes > 0) {
        RegWrite(0, "REG_DWORD", regPath, "PendingRepeatType")
        RegWrite(pendingRepeatMinutes, "REG_DWORD", regPath, "PendingRepeatMinutes")
        RegWrite(1, "REG_DWORD", regPath, "PendingRepeatResumeNow")
        pendingRepeatFullLock := 0
    }

    if (isLocked)
        UnlockKeyboard(true)
}

; ========================================================
; GIAO DIỆN TRUNG TÂM KHÓA HỢP NHẤT (LOCK CENTER GUI)
; ========================================================
ShowLockCenterGUI() {
    global
    if (!LangTable || !LangTable.Has("en")) {
        if ((IsSet(InitLanguage) && InitLanguage is Func))
            InitLanguage()
    }
    LoadLockSettings()

    if (hLockCenterGui && WinExist("ahk_id " . hLockCenterGui)) {
        WinActivate("ahk_id " hLockCenterGui)
        return
    }

    ClearLockCenterTooltip()
    Try LockCenter.Destroy()
    LockCenter := Gui("-MaximizeBox -MinimizeBox", L("LC_Title")), hLockCenterGui := LockCenter.Hwnd
    LockCenter.OnEvent("Close", LockCenterGuiClose)
    LockCenter.OnEvent("Escape", LockCenterGuiEscape)
    if ((IsSet(SetGuiYellowIcon) && SetGuiYellowIcon is Func))
        SetGuiYellowIcon(hLockCenterGui)

    isLockCenterBuilding := 1
    LockCenterTooltips := Map()
    LastLockCenterTipHwnd := 0

    LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")

    ; Xác định trạng thái bảo vệ khi đang có hẹn giờ đếm ngược
    centerEditUnlocked := (lockTimerActive && requireCodeForTimerEdit && !windowsLogonOnly) ? 0 : 1

    ; Nếu đang chạy đếm ngược: ưu tiên hiển thị cấu hình đang chạy
    dispType := lockTimerActive ? lockTimerType : centerLockType
    dispTiming := lockTimerActive ? 1 : centerUseTimer
    dispMinutes := lockTimerActive ? lockTimerMinutes : centerTimerMinutes
    dispRepeat := lockTimerActive ? lockTimerRepeat : centerRepeat

    chkType0 := (dispType == 0) ? 1 : 0
    chkType1 := (dispType == 1) ? 1 : 0
    chkType2 := (dispType == 2) ? 1 : 0

    chkTimeNow := (dispTiming == 0) ? 1 : 0
    chkTimeSet := (dispTiming == 1) ? 1 : 0

    yOffset := 12

    ; Banner trạng thái khi đang đếm ngược
    if (lockTimerActive) {
        LockCenter.Add("Progress", "x15 y12 w440 h36 BackgroundE5F1FB cE5F1FB -Theme Disabled", "100")
        LockCenter.Add("Progress", "x15 y12 w4 h36 Background0067C0 c0067C0 -Theme Disabled", "100")
        LockCenter.SetFont("s9.5 Bold c004499", "Segoe UI")
        ogcTextCenterActiveBanner := LockCenter.Add("Text", "x28 y12 w420 h36 +0x200 +0x80 +BackgroundTrans vCenterActiveBanner", "⏱️ " . GetActiveTimerStatusText())
        LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")
        yOffset := 58
    }

    ; Nhóm 1: Kiểu khóa
    LockCenter.SetFont("s9.5 Bold c222222", "Segoe UI")
    LockCenter.Add("GroupBox", "x15 y" . yOffset . " w440 h118", "  🔐 " . L("LC_GroupMode"))
    LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")

    yR1 := yOffset + 26
    yR1Btn := yOffset + 24
    yR1Icon := yOffset + 27
    yR2 := yOffset + 55
    yR3 := yOffset + 84

    ogcRadioCenterType0 := LockCenter.Add("Radio", "x30 y" . yR1 . " w232 h22 vCenterType0 Group Checked" . chkType0, "🔒 " . L("LC_ModeFull"))
    ogcRadioCenterType0.OnEvent("Click", OnLockCenterTypeChange.Bind("Normal"))
    ogcRadioCenterType1 := LockCenter.Add("Radio", "x30 y" . yR2 . " w410 h22 vCenterType1 Checked" . chkType1, "🖥️ " . L("LC_ModeScreen"))
    ogcRadioCenterType1.OnEvent("Click", OnLockCenterTypeChange.Bind("Normal"))
    ogcRadioCenterType2 := LockCenter.Add("Radio", "x30 y" . yR3 . " w410 h22 vCenterType2 Checked" . chkType2, "🎯 " . L("LC_ModeFocus"))
    ogcRadioCenterType2.OnEvent("Click", OnLockCenterTypeChange.Bind("Normal"))

    ; Icon trạng thái thiết bị khóa (chỉ hiển thị khi chọn Khóa bàn phím & chuột, có tooltip giải thích)
    ogcPictureCenterIconKB := LockCenter.Add("Picture", "x266 y" . yR1Icon . " w20 h20 +0x100 vCenterIconKB Icon28", A_WinDir . "\System32\ddores.dll"), hCenterIconKB := ogcPictureCenterIconKB.hwnd
    ogcPictureCenterIconMouse := LockCenter.Add("Picture", "x292 y" . yR1Icon . " w20 h20 +0x100 vCenterIconMouse Icon32", A_WinDir . "\System32\ddores.dll"), hCenterIconMouse := ogcPictureCenterIconMouse.hwnd
    ogcPictureCenterIconWarn := LockCenter.Add("Picture", "x266 y" . yR1Icon . " w20 h20 +0x100 vCenterIconWarn Icon2", A_WinDir . "\System32\user32.dll"), hCenterIconWarn := ogcPictureCenterIconWarn.hwnd
    LockCenterTooltips[hCenterIconKB] := L("LC_TipIconKB") ;  V1toV2: Invalid Index errors?, try 'LockCenterTooltips.Push(<val>)'
    LockCenterTooltips[hCenterIconMouse] := L("LC_TipIconMouse") ;  V1toV2: Invalid Index errors?, try 'LockCenterTooltips.Push(<val>)'
    LockCenterTooltips[hCenterIconWarn] := L("LC_TipNoDevice") ;  V1toV2: Invalid Index errors?, try 'LockCenterTooltips.Push(<val>)'

    LockCenter.SetFont("s8.5 Norm", "Segoe UI")
    ogcButtonCenterBtnLockSettings := LockCenter.Add("Button", "x324 y" . yR1Btn . " w118 h24 vCenterBtnLockSettings", "⚙️ " . L("LC_BtnSettings"))
    ogcButtonCenterBtnLockSettings.OnEvent("Click", OnOpenLockSettingsFromCenter.Bind("Normal"))
    LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")

    focusData := PopulateFocusCandidates(hPendingFocusWnd)

    ; Nhóm 2: Thời gian & Lặp lại (ẩn khi chọn Focus Lock)
    ySec2 := yOffset + 128
    LockCenter.SetFont("s9.5 Bold c222222", "Segoe UI")
    ogcCenterTimerGroup := LockCenter.Add("GroupBox", "x15 y" . ySec2 . " w440 h148 vCenterTimerGroup", "  ⏱️ " . L("LC_GroupTiming"))
    LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")

    yT1 := ySec2 + 28
    yT2 := ySec2 + 58
    yPre := ySec2 + 89
    yRep := ySec2 + 119

    ogcRadioCenterTimingNow := LockCenter.Add("Radio", "x30 y" . yT1 . " w410 h22 vCenterTimingNow Group Checked" . chkTimeNow, "⚡ " . L("LC_TimingNow"))
    ogcRadioCenterTimingNow.OnEvent("Click", OnLockCenterTimingChange.Bind("Normal"))
    ogcRadioCenterTimingTimer := LockCenter.Add("Radio", "x30 y" . yT2 . " w165 h24 vCenterTimingTimer Checked" . chkTimeSet, "⏱️ " . L("LC_TimingTimer"))
    ogcRadioCenterTimingTimer.OnEvent("Click", OnLockCenterTimingChange.Bind("Normal"))
    ogcEditCenterMinutesInput := LockCenter.Add("Edit", "x200 y" . yT2 . " w72 h24 Number vCenterMinutesInput")
    ogcEditCenterMinutesInput.OnEvent("Change", OnLockCenterMinEdit.Bind("Normal"))
    ogcCenterMinutesUpDown := LockCenter.Add("UpDown", "vCenterMinutesUpDown Range1-1440", dispMinutes)
    ogcTextCenterMinUnitTxt := LockCenter.Add("Text", "x278 y" . yT2 . " w60 h24 +0x200 vCenterMinUnitTxt", L("LC_UnitMin"))

    presetUnit := L("LC_PresetSuffix")
    LockCenter.SetFont("s8.5 Norm", "Segoe UI")
    ogcButtonCenterPreset5 := LockCenter.Add("Button", "x200 y" . yPre . " w46 h23 vCenterPreset5", "5" . presetUnit)
    ogcButtonCenterPreset5.OnEvent("Click", OnLockCenterPreset5.Bind("Normal"))
    ogcButtonCenterPreset15 := LockCenter.Add("Button", "x252 y" . yPre . " w46 h23 vCenterPreset15", "15" . presetUnit)
    ogcButtonCenterPreset15.OnEvent("Click", OnLockCenterPreset15.Bind("Normal"))
    ogcButtonCenterPreset30 := LockCenter.Add("Button", "x304 y" . yPre . " w46 h23 vCenterPreset30", "30" . presetUnit)
    ogcButtonCenterPreset30.OnEvent("Click", OnLockCenterPreset30.Bind("Normal"))
    ogcButtonCenterPreset60 := LockCenter.Add("Button", "x356 y" . yPre . " w46 h23 vCenterPreset60", "60" . presetUnit)
    ogcButtonCenterPreset60.OnEvent("Click", OnLockCenterPreset60.Bind("Normal"))
    LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")

    ogcCenterRepeatCheck := LockCenter.Add("Checkbox", "x30 y" . yRep . " w410 h22 vCenterRepeatCheck Checked" . dispRepeat, "🔁 " . L("LC_RepeatCheck"))

    ; Nhóm 2b: Thông tin & Chọn cửa sổ Focus Lock (hiển thị thay cho Thời gian khi chọn Focus Lock)
    LockCenter.SetFont("s9.5 Bold c222222", "Segoe UI")
    ogcCenterFocusInfoGroup := LockCenter.Add("GroupBox", "x15 y" . ySec2 . " w440 h148 vCenterFocusInfoGroup", "  🎯 " . L("LC_GroupFocusInfo"))
    LockCenter.SetFont("s9 Norm c222222", "Segoe UI")
    yFSel := ySec2 + 30
    yFInfo := ySec2 + 66
    ogcTextCenterFocusSelectLbl := LockCenter.Add("Text", "x30 y" . yFSel . " w115 h24 +0x200 vCenterFocusSelectLbl", L("LC_FocusSelectLabel"))
    ddlOpt := (focusData.list != "") ? ("Choose" . focusData.sel) : "Disabled"
    ddlContent := (focusData.list != "") ? focusData.list : L("LC_FocusNoTarget")
    ogcDropDownListCenterFocusWndChoice := LockCenter.Add("DropDownList", "x150 y" . yFSel . " w290 vCenterFocusWndChoice AltSubmit " . ddlOpt, StrSplit(ddlContent, "|")) ; V1toV2: Ensure DropDownList has correct choose value
    ogcDropDownListCenterFocusWndChoice.OnEvent("Change", OnFocusTargetChoiceChange.Bind("Normal"))
    LockCenter.SetFont("s8.5 Norm c555555", "Segoe UI")
    ogcTextCenterFocusInfoTxt := LockCenter.Add("Text", "x30 y" . yFInfo . " w410 h72 vCenterFocusInfoTxt", L("LC_FocusDesc"))
    LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")

    yNext := ySec2 + 158

    ; Nhóm 3 (Tùy chọn): Yêu cầu mã mở khóa khi đang chạy hẹn giờ
    if (lockTimerActive && requireCodeForTimerEdit && !windowsLogonOnly) {
        LockCenter.SetFont("s9.5 Bold c9C4A00", "Segoe UI")
        ogcCenterAuthGroup := LockCenter.Add("GroupBox", "x15 y" . yNext . " w440 h86 vCenterAuthGroup", "  🔑 " . L("LC_AuthPrompt"))
        LockCenter.SetFont("s9.5 Norm c222222", "Segoe UI")
        yAuthCtrl := yNext + 36
        ogcEditCenterAuthInput := LockCenter.Add("Edit", "x30 y" . yAuthCtrl . " w285 h25 Password vCenterAuthInput")
        ogcButtonCenterAuthBtn := LockCenter.Add("Button", "x325 y" . yAuthCtrl . " w115 h26 vCenterAuthBtn Default", L("LC_AuthUnlockBtn"))
        ogcButtonCenterAuthBtn.OnEvent("Click", OnVerifyCenterAuth.Bind("Normal"))
        yBtn := yNext + 98
    } else {
        yBtn := yNext
    }

    ; Nút hành động chân trang
    if (lockTimerActive) {
        defOpt := centerEditUnlocked ? "Default" : ""
        ogcButtonCenterBtnApply := LockCenter.Add("Button", "x130 y" . yBtn . " w100 h32 vCenterBtnApply " . defOpt, "✔ " . L("LC_BtnUpdate"))
        ogcButtonCenterBtnApply.OnEvent("Click", OnLockCenterApply.Bind("Normal"))
        ogcButtonCenterBtnCancelTimer := LockCenter.Add("Button", "x238 y" . yBtn . " w115 h32 vCenterBtnCancelTimer", "⏹ " . L("LC_BtnCancelTimer"))
        ogcButtonCenterBtnCancelTimer.OnEvent("Click", OnLockCenterCancelTimer.Bind("Normal"))
        ogcButtonCenterBtnClose := LockCenter.Add("Button", "x361 y" . yBtn . " w94 h32 vCenterBtnClose", L("LC_BtnClose"))
        ogcButtonCenterBtnClose.OnEvent("Click", LockCenterGuiClose.Bind("Normal"))
    } else {
        ogcButtonCenterBtnApply := LockCenter.Add("Button", "x235 y" . yBtn . " w120 h32 vCenterBtnApply Default", "🔒 " . L("LC_BtnStart"))
        ogcButtonCenterBtnApply.OnEvent("Click", OnLockCenterApply.Bind("Normal"))
        ogcButtonCenterBtnClose := LockCenter.Add("Button", "x363 y" . yBtn . " w92 h32 vCenterBtnClose", L("LC_BtnCancel"))
        ogcButtonCenterBtnClose.OnEvent("Click", LockCenterGuiClose.Bind("Normal"))
    }

    totalH := yBtn + 46
    isLockCenterBuilding := 0
    UpdateLockCenterUIState()

    OnMessage(0x200, WM_MOUSEMOVE_LOCKCENTER)
    LockCenter.Title := L("LC_Title")
    LockCenter.Show("w470 h" . totalH . " Center")
    if ((IsSet(SetGuiYellowIcon) && SetGuiYellowIcon is Func))
        SetGuiYellowIcon(hLockCenterGui)
    WinActivate("ahk_id " hLockCenterGui)

    if (lockTimerActive && requireCodeForTimerEdit && !windowsLogonOnly && !centerEditUnlocked)
        ogcEditCenterAuthInput.Focus()
}

UpdateLockCenterDeviceStatusIcons(showIcons) {
    global lockKeyboardEnabled, mouseLockEnabled
    if (!showIcons) {
        ogcPictureCenterIconKB.Visible := false
        ogcPictureCenterIconMouse.Visible := false
        ogcPictureCenterIconWarn.Visible := false
        return
    }

    if (lockKeyboardEnabled && mouseLockEnabled) {
        ogcPictureCenterIconKB.Move(266)
        ogcPictureCenterIconMouse.Move(292)
        ogcPictureCenterIconKB.Visible := true
        ogcPictureCenterIconMouse.Visible := true
        ogcPictureCenterIconWarn.Visible := false
    } else if (lockKeyboardEnabled) {
        ogcPictureCenterIconKB.Move(266)
        ogcPictureCenterIconKB.Visible := true
        ogcPictureCenterIconMouse.Visible := false
        ogcPictureCenterIconWarn.Visible := false
    } else if (mouseLockEnabled) {
        ogcPictureCenterIconMouse.Move(266)
        ogcPictureCenterIconKB.Visible := false
        ogcPictureCenterIconMouse.Visible := true
        ogcPictureCenterIconWarn.Visible := false
    } else {
        ogcPictureCenterIconKB.Visible := false
        ogcPictureCenterIconMouse.Visible := false
        ogcPictureCenterIconWarn.Visible := true
    }
}

WM_MOUSEMOVE_LOCKCENTER(wParam, lParam, msg, hwnd) {
    global LockCenterTooltips, LastLockCenterTipHwnd, hLockCenterGui
    if (!hLockCenterGui || !WinExist("ahk_id " . hLockCenterGui))
        return

    MouseGetPos(, , &idUnderMouse, &ctrlUnderMouse, 2)
    if (idUnderMouse == hLockCenterGui && ctrlUnderMouse && LockCenterTooltips.Has(ctrlUnderMouse)) {
        if (LastLockCenterTipHwnd != ctrlUnderMouse) {
            LastLockCenterTipHwnd := ctrlUnderMouse
            ToolTip(LockCenterTooltips[ctrlUnderMouse])
            SetTimer(CheckLockCenterTooltipLeave,120)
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
    SetTimer(CheckLockCenterTooltipLeave,0)
}

CheckLockCenterTooltipLeave:
CheckLockCenterTooltipLeave()
return

UpdateLockCenterUIState() {
    global lockTimerActive, centerEditUnlocked, focusCandidateHwnds, lockKeyboardEnabled, mouseLockEnabled
    oSaved := LockCenter.Submit(0)
    Try CenterMinutesUpDown := oSaved.CenterMinutesUpDown
    Try CenterRepeatCheck := oSaved.CenterRepeatCheck
    Try CenterFocusWndChoice := oSaved.CenterFocusWndChoice
    Try CenterAuthInput := oSaved.CenterAuthInput
    Try CenterMinutesInput := oSaved.CenterMinutesInput
    Try CenterTimingNow := oSaved.CenterTimingNow
    Try CenterTimingTimer := oSaved.CenterTimingTimer
    Try CenterType0 := oSaved.CenterType0
    Try CenterType1 := oSaved.CenterType1
    Try CenterType2 := oSaved.CenterType2
    t0 := ogcRadioCenterType0.Value
    t1 := ogcRadioCenterType1.Value
    t2 := ogcRadioCenterType2.Value
    isTimer := ogcRadioCenterTimingTimer.Value

    selType := t2 ? 2 : (t1 ? 1 : 0)
    isFull := (selType == 0)
    isFocus := (selType == 2)
    canEdit := centerEditUnlocked ? 1 : 0

    ; Luôn hiển thị icon trạng thái thiết bị khóa; nút Tùy chọn chỉ bật khi chọn Khóa bàn phím & chuột
    UpdateLockCenterDeviceStatusIcons(true)

    ; Ẩn/Hiện nhóm Thời gian vs Thông tin Focus Lock
    visTimer := isFocus ? "Hide" : "Show"
    visFocus := isFocus ? "Show" : "Hide"

    ogcCenterTimerGroup.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcRadioCenterTimingNow.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcRadioCenterTimingTimer.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcEditCenterMinutesInput.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcCenterMinutesUpDown.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcTextCenterMinUnitTxt.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset5.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset15.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset30.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset60.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcCenterRepeatCheck.%visTimer%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    ogcCenterFocusInfoGroup.%visFocus%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcTextCenterFocusSelectLbl.%visFocus%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcDropDownListCenterFocusWndChoice.%visFocus%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcTextCenterFocusInfoTxt.%visFocus%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    ; Enable/Disable toàn bộ tùy chọn khi đang bảo vệ bằng mã
    enMode := canEdit ? "Enable" : "Disable"
    ogcRadioCenterType0.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcRadioCenterType1.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcRadioCenterType2.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    enSettings := (canEdit && isFull) ? "Enable" : "Disable"
    ogcButtonCenterBtnLockSettings.%enSettings%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcRadioCenterTimingNow.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcRadioCenterTimingTimer.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset5.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset15.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset30.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonCenterPreset60.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    canStart := (canEdit && !(isFull && !lockKeyboardEnabled && !mouseLockEnabled)) ? "Enable" : "Disable"
    ogcButtonCenterBtnApply.%canStart%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    if (focusCandidateHwnds.Length >= 1) ; V1toV2: Verify V2 Length value = V1 MaxIndex
        ogcDropDownListCenterFocusWndChoice.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    if (lockTimerActive)
        ogcButtonCenterBtnCancelTimer.%enMode%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    ; Ô nhập phút luôn cho nhập để tự chuyển sang Hẹn giờ (trừ khi đang khóa mã / Focus Lock)
    enMinEdit := (canEdit && !isFocus) ? "Enable" : "Disable"
    ogcEditCenterMinutesInput.%enMinEdit%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcCenterMinutesUpDown.%enMinEdit%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    enRep := (canEdit && !isFocus && isTimer) ? "Enable" : "Disable"
    ogcCenterRepeatCheck.%enRep%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
}

OnFocusTargetChoiceChange:
OnFocusTargetChoiceChange()
return

OnOpenLockSettingsFromCenter:
OnOpenLockSettingsFromCenter()
return

RefreshLockCenterDeviceIcons() {
    global hLockCenterGui
    if (hLockCenterGui && WinExist("ahk_id " . hLockCenterGui)) {
        UpdateLockCenterUIState()
    }
}

OnLockCenterTypeChange:
OnLockCenterTypeChange()
return

OnLockCenterTimingChange:
OnLockCenterTimingChange()
return

OnLockCenterMinEdit:
OnLockCenterMinEdit()
return

OnLockCenterPreset5:
OnLockCenterPreset5()
return
OnLockCenterPreset15:
OnLockCenterPreset15()
return
OnLockCenterPreset30:
OnLockCenterPreset30()
return
OnLockCenterPreset60:
OnLockCenterPreset60()
return

SetLockCenterPreset(mins) {
    global isLockCenterBuilding
    isLockCenterBuilding := 1
    ogcRadioCenterTimingTimer.Value := 1
    ogcEditCenterMinutesInput.Value := mins
    isLockCenterBuilding := 0
    UpdateLockCenterUIState()
}

OnVerifyCenterAuth:
OnVerifyCenterAuth()
return

OnLockCenterApply:
OnLockCenterApply()
return

OnLockCenterCancelTimer:
OnLockCenterCancelTimer()
return

LockCenterGuiClose:
LockCenterGuiClose()
return
LockCenterGuiEscape:
LockCenterGuiEscape()
return

; ========================================================
; BỘ ĐẾM NGƯỢC HẸN GIỜ & HIỂN THỊ PHÚT -> GIÂY (< 1 PHÚT)
; ========================================================
FormatCountdownUnit(remainingSec) {
    if (remainingSec < 0)
        remainingSec := 0
    if (remainingSec >= 60) {
        mins := Ceil(remainingSec / 60)
        return mins . " " . L("LC_UnitMin")
    }
    return remainingSec . " " . L("LC_UnitSec")
}

GetActiveTimerStatusText() {
    global lockTimerActive, lockTimerType, lockTimerTargetTick, lockTimerRepeat
    if (!lockTimerActive)
        return ""
    remSec := Ceil((lockTimerTargetTick - A_TickCount) / 1000)
    if (remSec < 0)
        remSec := 0
    timeStr := FormatCountdownUnit(remSec)
    modeName := (lockTimerType == 1) ? L("LC_ModeNameScreen") : L("LC_ModeNameFull")
    msg := StrReplace(StrReplace(L("LC_ActiveTimerBanner"), "{mode}", modeName), "{time}", timeStr)
    if (lockTimerRepeat)
        msg .= L("LC_RepeatSuffix")
    return msg
}

StartLockCountdown(type, minutes, repeat := 0) {
    global lockTimerActive, lockTimerType, lockTimerMinutes, lockTimerRepeat
    global lockTimerTargetTick, lockTimerLastDisplayed, hLockCountdownGui
    global pendingRepeatFullLock, pendingRepeatMinutes

    if (minutes <= 0)
        return

    SetTimer(UpdateLockCountdown,0)
    Try LockCountdown.Destroy()
    hLockCountdownGui := 0

    pendingRepeatFullLock := 0
    pendingRepeatMinutes := 0
    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    RegWrite(0, "REG_DWORD", regPath, "PendingRepeatActive")

    lockTimerActive := 1
    lockTimerType := (type == 1) ? 1 : 0
    lockTimerMinutes := minutes + 0
    lockTimerRepeat := repeat ? 1 : 0
    lockTimerTargetTick := A_TickCount + (lockTimerMinutes * 60 * 1000)
    lockTimerLastDisplayed := ""

    UpdateLockCountdown() ; V1toV2: Gosub
    SetTimer(UpdateLockCountdown,1000)

    if (IsSet(UpdateTrayTip) && UpdateTrayTip is Func)
        UpdateTrayTip()
}

MeasureToastTextWidth(hwndCtrl, text) {
    rc := Buffer(16, 0) ; V1toV2: if 'rc' is a UTF-16 string, use 'VarSetStrCapacity(&rc, 16)' and replace all instances of 'rc.Ptr' with 'StrPtr(rc)'
    hdc := DllCall("GetDC", "Ptr", hwndCtrl, "Ptr")
    hFont := DllCall("SendMessage", "Ptr", hwndCtrl, "UInt", 0x0031, "Ptr", 0, "Ptr", 0, "Ptr")
    hOld := hFont ? DllCall("SelectObject", "Ptr", hdc, "Ptr", hFont, "Ptr") : 0
    ; DT_CALCRECT (0x0400) | DT_SINGLELINE (0x0020) | DT_NOPREFIX (0x0800) = 0x0C20
    DllCall("DrawText", "Ptr", hdc, "Str", text, "Int", -1, "Ptr", rc.Ptr, "UInt", 0x0C20)
    w := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
    if (w <= 0) {
        sz := Buffer(8, 0) ; V1toV2: if 'sz' is a UTF-16 string, use 'VarSetStrCapacity(&sz, 8)' and replace all instances of 'sz.Ptr' with 'StrPtr(sz)'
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

    MonitorGetWorkArea(, &waLeft, &waTop, &waRight, &waBottom)
    if (isLocked && lockMode == 1 && hFocusWnd && WinExist("ahk_id " . hFocusWnd)) {
        WinGetPos(&fx, &fy, &fw, &fh, "ahk_id " hFocusWnd)
        if (fw > 0 && fh > 0) {
            cx := fx + (fw // 2)
            cy := fy + (fh // 2)
            monCount := MonitorGetCount()
            Loop monCount {
                MonitorGetWorkArea(A_Index, &mLeft, &mTop, &mRight, &mBottom)
                if (cx >= mLeft && cx < mRight && cy >= mTop && cy < mBottom) {
                    waLeft := mLeft, waTop := mTop, waRight := mRight, waBottom := mBottom
                    break
                }
            }
        }
    }

    if (waRight <= waLeft || waBottom <= waTop) {
        waLeft := 0
        waTop := 0
        waRight := A_ScreenWidth
        waBottom := A_ScreenHeight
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
            WinGetPos(&bx, &by, &bw, &bh, "ahk_id " hToastBannerGui)
            ; Chỉ đẩy lên trên nếu banner đang nằm trên cùng màn hình workarea
            if (bx >= waLeft && bx < waRight && by >= waTop && by < waBottom) {
                candidateY := by - gh - gap
                if (candidateY >= waTop + margin)
                    posY := candidateY
            }
        }
    }
}

RepositionCountdownToast() {
    global hLockCountdownGui
    if (!hLockCountdownGui || !WinExist("ahk_id " . hLockCountdownGui))
        return
    if (!DllCall("IsWindowVisible", "Ptr", hLockCountdownGui))
        return
    WinGetPos(, , &gw, &gh, "ahk_id " hLockCountdownGui)
    if (gw <= 0 || gh <= 0)
        return
    ComputeToastPos(gw, gh, &posX, &posY, true)
    WinMove(posX, posY, , , "ahk_id " hLockCountdownGui)
}

BuildToastGui(guiName, msg, wrapLogicalW, &outGuiHwnd, &outTextHwnd) {
    Try guiName.Destroy()
    guiName := Gui("+LastFound +AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x08000000"), localGui := guiName.Hwnd
    guiName.MarginX := 16, guiName.MarginY := 10
    guiName.BackColor := "1F2421" ; Nền tối sang trọng
    guiName.SetFont("s9.5 Norm cF0F0F0", "Segoe UI")
    textOpt := "Center +0x80 +HwndlocalText"
    if (wrapLogicalW > 0)
        textOpt .= " w" . wrapLogicalW
    guiName.Add("Text", textOpt, msg)
    guiName.Show("Hide")

    outGuiHwnd := localGui
    outTextHwnd := localText
}

FinalizeToastWindow(guiHwnd, gw, gh) {
    WinSetTransparent(235, "ahk_id " guiHwnd)
    WinSetRegion("0-0 w" gw " h" gh " R12-12", "ahk_id " guiHwnd)
}

ShowCountdownToast(msg) {
    global hLockCountdownGui
    static hCountdownText := 0, sPadX := 0, sCurCW := 0, sCurCH := 0, sGw := 0, sGh := 0

    if (IsWindowsLockScreenActive())
        return

    prevGui := A_DefaultGui

    if (!hLockCountdownGui || !WinExist("ahk_id " . hLockCountdownGui) || !hCountdownText) {
        BuildToastGui("LockCountdown", msg, 0, &hLockCountdownGui, &hCountdownText)

        dhw := A_DetectHiddenWindows
        DetectHiddenWindows(true)
        WinGetPos(, , &gw, &gh, "ahk_id " hLockCountdownGui)
        ControlGetPos(, , &cw, &ch, , "ahk_id " hCountdownText)
        DetectHiddenWindows(dhw)

        if (!gw || !gh)
            gw := 300, gh := 38
        if (!cw || !ch)
            cw := gw - 32, ch := gh - 20

        sPadX := gw - cw
        sCurCW := cw
        sCurCH := ch
        sGw := gw
        sGh := gh

        FinalizeToastWindow(hLockCountdownGui, sGw, sGh)
        ComputeToastPos(sGw, sGh, &posX, &posY, true)
        LockCountdown.Show("x" . posX . " y" . posY . " NoActivate")

        if (prevGui != "")
                        {
            V1toV2_LineFill := true ; remove me after inspection
            }
        return
    }

    wantCW := MeasureToastTextWidth(hCountdownText, msg) + 12
    if (wantCW > sCurCW || (sCurCW - wantCW) > 16) {
        sCurCW := wantCW + 8
        sGw := sCurCW + sPadX
        DllCall("SetWindowPos", "Ptr", hCountdownText, "Ptr", 0, "Int", 0, "Int", 0, "Int", sCurCW, "Int", sCurCH, "UInt", 0x16)
        ComputeToastPos(sGw, sGh, &posX, &posY, true)
        WinMove(posX, posY, sGw, sGh, "ahk_id " hLockCountdownGui)
        WinSetRegion("0-0 w" sGw " h" sGh " R12-12", "ahk_id " hLockCountdownGui)
    }
    ogc%hCountdownText%.Value := msg

    if (prevGui != "")
                {
        V1toV2_LineFill := true ; remove me after inspection
        }
}

UpdateLockCountdown:
UpdateLockCountdown()
return

CancelLockCountdown(showNotice := false) {
    global lockTimerActive, lockTimerLastDisplayed, hLockCountdownGui
    global pendingRepeatFullLock, pendingRepeatMinutes

    SetTimer(UpdateLockCountdown,0)
    Try LockCountdown.Destroy()
    hLockCountdownGui := 0
    lockTimerActive := 0
    lockTimerLastDisplayed := ""
    pendingRepeatFullLock := 0
    pendingRepeatMinutes := 0

    regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    RegWrite(0, "REG_DWORD", regPath, "PendingRepeatActive")
    RegWrite(0, "REG_DWORD", regPath, "PendingRepeatResumeNow")

    if (IsSet(UpdateTrayTip) && UpdateTrayTip is Func)
        UpdateTrayTip()

    if (showNotice)
        ShowToastBanner("✔ " . L("LC_TimerCancelled"), 2000)
}

; ========================================================
; THÔNG BÁO TRỰC QUAN (TOAST)
; ========================================================
ShowToastBanner(msg, autoHideMs := 0) {
    global hToastBannerGui

    if (IsWindowsLockScreenActive())
        return

    prevGui := A_DefaultGui
    SetTimer(HideNotification,0)
    Try Notification.Destroy()
    hToastBannerGui := 0

    BuildToastGui("Notification", msg, 0, &hToastBannerGui, &hBannerText)

    dhw := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    WinGetPos(, , &GuiWidth, &GuiHeight, "ahk_id " hToastBannerGui)
    DetectHiddenWindows(dhw)

    GetToastWorkArea(&waLeft, &waTop, &waRight, &waBottom)
    scale := A_ScreenDPI / 96.0
    maxPhysW := Max(Round(320 * scale), Round((waRight - waLeft) * 0.48))
    if (GuiWidth > maxPhysW) {
        wrapLogicalW := Max(220, Round((maxPhysW - Round(32 * scale)) / scale))
        BuildToastGui("Notification", msg, wrapLogicalW, &hToastBannerGui, &hBannerText)
        dhw := A_DetectHiddenWindows
        DetectHiddenWindows(true)
        WinGetPos(, , &GuiWidth, &GuiHeight, "ahk_id " hToastBannerGui)
        DetectHiddenWindows(dhw)
    }

    if (!GuiWidth || !GuiHeight)
        GuiWidth := 320, GuiHeight := 38

    FinalizeToastWindow(hToastBannerGui, GuiWidth, GuiHeight)
    ComputeToastPos(GuiWidth, GuiHeight, &posX, &posY, false)
    Notification.Show("x" . posX . " y" . posY . " NoActivate")

    RepositionCountdownToast()

    if (autoHideMs > 0)
        SetTimer(HideNotification,-autoHideMs)

    if (prevGui != "")
                {
        V1toV2_LineFill := true ; remove me after inspection
        }
}

ShowNotification() {
    global isLocked, lockMode, focusWndTitle, windowsLogonOnly, alwaysShowLockToast

    if (IsWindowsLockScreenActive()) {
        if (IsSet(UpdateTrayTip) && UpdateTrayTip is Func)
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

    if (IsSet(UpdateTrayTip) && UpdateTrayTip is Func)
        UpdateTrayTip()
}

HideNotification:
HideNotification()
return

; ========================================================
; KÍCH HOẠT & MỞ KHÓA THIẾT BỊ (FULL LOCK / FOCUS LOCK)
; ========================================================
ApplyFocusClipCursor() {
    global isLocked, lockMode, hFocusWnd
    if (!isLocked || lockMode != 1 || !hFocusWnd || !WinExist("ahk_id " . hFocusWnd))
        return
    WinGetPos(&fX, &fY, &fW, &fH, "ahk_id " hFocusWnd)
    if (fW > 0 && fH > 0) {
        rect := Buffer(16, 0) ; V1toV2: if 'rect' is a UTF-16 string, use 'VarSetStrCapacity(&rect, 16)' and replace all instances of 'rect.Ptr' with 'StrPtr(rect)'
        NumPut("Int", fX, rect, 0)
        NumPut("Int", fY, rect, 4)
        NumPut("Int", fX + fW, rect, 8)
        NumPut("Int", fY + fH, rect, 12)
        DllCall("ClipCursor", "Ptr", rect.Ptr)
    }
}

ApplyLockPowerPolicy() {
    global isLocked, lockMode, preventScreenOff, preventSleep
    global preventSleepUnlimited, preventSleepHours, preventSleepMinutes

    SetTimer(OnPreventSleepTimeout,0)

    ; Chỉ áp dụng cho Khóa bàn phím & chuột (lockMode = 0) và Focus Lock (lockMode = 1)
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
            SetTimer(OnPreventSleepTimeout,-totalMs)
    }

    flags := 0x80000000 ; ES_CONTINUOUS
    if (usePreventSleep)
        flags |= 0x00000001 ; ES_SYSTEM_REQUIRED
    if (preventScreenOff)
        flags |= 0x00000002 ; ES_DISPLAY_REQUIRED
    DllCall("SetThreadExecutionState", "UInt", flags)
}

ClearLockPowerPolicy() {
    SetTimer(OnPreventSleepTimeout,0)
    DllCall("SetThreadExecutionState", "UInt", 0x80000000) ; ES_CONTINUOUS
}

OnPreventSleepTimeout:
OnPreventSleepTimeout()
return

; Đánh thức màn hình khi người dùng mở khóa trực tiếp bằng mã
WakeDisplayOnUnlock() {
    DllCall("SetThreadExecutionState", "UInt", 0x00000002) ; ES_DISPLAY_REQUIRED (one-shot)
    DllCall("mouse_event", "UInt", 0x0001, "Int", 0, "Int", 0, "UInt", 0, "UPtr", 0) ; MOUSEEVENTF_MOVE (0, 0)
    PostMessage(0x112, 0xF170, -1, , "Program Manager") ; WM_SYSCOMMAND, SC_MONITORPOWER, Monitor On
}

ActivateLock(mode := 0, targetHwnd := 0) {
    global isLocked, hKeyboardHook, hMouseHook, lockMode, hFocusWnd, focusWndTitle
    global lockKeyboardEnabled, mouseLockEnabled, Buffer

    LoadLockSettings()

    lockMode := (mode == 1) ? 1 : 0
    isLocked := 1
    Buffer := ""

    if (lockMode == 1) {
        hFocusWnd := (targetHwnd && WinExist("ahk_id " . targetHwnd)) ? targetHwnd : FindBestFocusTarget(WinExist("A"))
        if (hFocusWnd) {
            mmState := WinGetMinMax("ahk_id " hFocusWnd)
            if (mmState = -1)
                WinRestore("ahk_id " hFocusWnd)
            WinActivate("ahk_id " hFocusWnd)
            Sleep(80)
            focusWndTitle := WinGetTitle("ahk_id " hFocusWnd)
            ApplyFocusClipCursor()
        } else {
            lockMode := 0
        }
    } else {
        hFocusWnd := 0
        focusWndTitle := ""
    }

    if (!hKeyboardHook) {
        hKeyboardHook := DllCall("SetWindowsHookEx", "Int", 13
, "Ptr", CallbackCreate(KeyboardProc, "Fast")
, "Ptr", DllCall("GetModuleHandle", "Ptr", 0, "Ptr")
, "UInt", 0, "Ptr")
        if (!hKeyboardHook) {
            MsgBox(L("Lock_HookError"), "GestureMouse", 16)
            isLocked := 0
            return
        }
    }

    if (!hMouseHook && (mouseLockEnabled || lockMode == 1)) {
        hMouseHook := DllCall("SetWindowsHookEx", "Int", 14
, "Ptr", CallbackCreate(MouseProc, "Fast")
, "Ptr", DllCall("GetModuleHandle", "Ptr", 0, "Ptr")
, "UInt", 0, "Ptr")
    }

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
    global isLocked, hKeyboardHook, hMouseHook, Buffer, hFocusUnlockGui
    global pendingRepeatFullLock, pendingRepeatMinutes

    if (!isLocked)
        return

    isLocked := 0
    Buffer := ""

    DllCall("ClipCursor", "Ptr", 0)

    if (hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui)) {
        Try FocusUnlock.Destroy()
        hFocusUnlockGui := 0
    }

    if (hKeyboardHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hKeyboardHook)
        hKeyboardHook := 0
    }
    if (hMouseHook) {
        DllCall("UnhookWindowsHookEx", "Ptr", hMouseHook)
        hMouseHook := 0
    }

    ClearLockPowerPolicy()

    SendLevel(1)
    SendInput("{Ctrl Up}{Alt Up}")
    SendLevel(0)

    if (!fromWindowsSession)
        WakeDisplayOnUnlock()

    ShowNotification()

    ; Nếu là mở khóa trực tiếp (bằng mã) từ chu kỳ lặp lại -> đếm tiếp chu kỳ mới
    if (!fromWindowsSession && pendingRepeatFullLock && pendingRepeatMinutes > 0) {
        mins := pendingRepeatMinutes
        pendingRepeatFullLock := 0
        pendingRepeatMinutes := 0
        StartLockCountdown(0, mins, 1)
    }

    if (IsSet(UpdateTrayTip) && UpdateTrayTip is Func)
        UpdateTrayTip()
}

; ========================================================
; LOW-LEVEL KEYBOARD HOOK
; ========================================================
; Lấy ký tự thật đang gõ theo layout bàn phím, Shift, CapsLock và NumLock
GetRealTypedChar(vkCode, scanCode, isShift) {
    ; Bỏ qua phím bổ trợ / phím trạng thái đơn lẻ
    if (vkCode = 0x10 || vkCode = 0x11 || vkCode = 0x12 || vkCode = 0x14
        || vkCode = 0x5B || vkCode = 0x5C || vkCode = 0x90 || vkCode = 0x91
        || (vkCode >= 0xA0 && vkCode <= 0xA5))
        return ""

    keyState := Buffer(256, 0) ; V1toV2: if 'keyState' is a UTF-16 string, use 'VarSetStrCapacity(&keyState, 256)' and replace all instances of 'keyState.Ptr' with 'StrPtr(keyState)'
    outBuff := Buffer(8, 0) ; V1toV2: if 'outBuff' is a UTF-16 string, use 'VarSetStrCapacity(&outBuff, 8)' and replace all instances of 'outBuff.Ptr' with 'StrPtr(outBuff)'
    DllCall("GetKeyboardState", "Ptr", keyState.Ptr)

    ; Đồng bộ trạng thái Shift / CapsLock / NumLock thực tế trong ngữ cảnh hook
    NumPut("UChar", isShift ? 0x80 : 0, keyState, 0x10)
    NumPut("UChar", isShift ? 0x80 : 0, keyState, 0xA0)
    NumPut("UChar", isShift ? 0x80 : 0, keyState, 0xA1)
    NumPut("UChar", GetKeyState("CapsLock", "T") ? 0x01 : 0, keyState, 0x14)
    NumPut("UChar", GetKeyState("NumLock", "T") ? 0x01 : 0, keyState, 0x90)

    ; Xóa bit Ctrl/Alt sót lại để ToUnicodeEx không biến chữ cái thành ký tự điều khiển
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
    global isLocked, Buffer, UNLOCK_KEYWORD, KEYWORD_LENGTH, windowsLogonOnly
    global lockMode, hFocusWnd, hFocusUnlockGui, lockKeyboardEnabled, allowSpace, allowMedia, allowNav
    static ctrlState := 0
    static altState := 0
    static lShiftState := 0
    static rShiftState := 0
    Critical()

    if (nCode < 0 || !isLocked) {
        ctrlState := 0
        altState := 0
        lShiftState := 0
        rShiftState := 0
        return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
    }

    vkCode   := NumGet(lParam+0, 0, "UInt")
    scanCode := NumGet(lParam+0, 4, "UInt")
    flags    := NumGet(lParam+0, 8, "UInt")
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
    else if (vkCode = 0x10) {
        lShiftState := isKeyDown
        rShiftState := isKeyDown
    }

    isCtrl  := ctrlState || ((DllCall("GetAsyncKeyState", "Int", 0x11) & 0x8000) != 0) || GetKeyState("Ctrl", "P")
    isAlt   := altState || isAltDown || ((DllCall("GetAsyncKeyState", "Int", 0x12) & 0x8000) != 0) || GetKeyState("Alt", "P")
    isShift := lShiftState || rShiftState || ((DllCall("GetAsyncKeyState", "Int", 0x10) & 0x8000) != 0) || GetKeyState("Shift", "P")

    ; 1. ƯU TIÊN SỐ 1: Bấm Ctrl + Alt + L khi đang khóa
    if (isKeyDown && vkCode = 0x4C && isCtrl && isAlt) {
        static lastHotkeyPress := 0
        if (A_TickCount - lastHotkeyPress > 700) {
            lastHotkeyPress := A_TickCount
            ctrlState := 0
            altState := 0
            lShiftState := 0
            rShiftState := 0
            Buffer := ""
            if (lockMode == 1 && !windowsLogonOnly && !(hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui)))
                SetTimer(TriggerFocusUnlockPrompt,-1)
            else
                SetTimer(TriggerWindowsAuthPrompt,-1)
        }
        return 1
    }

    ; 2. Xử lý Focus Lock (Hướng A: không nghe lén gõ tự do; chỉ mở qua popup Ctrl+Alt+L hoặc khóa Windows)
    if (lockMode == 1 && hFocusWnd) {
        if (vkCode = 0x5B || vkCode = 0x5C || (isAlt && (vkCode = 0x09 || vkCode = 0x1B)) || (vkCode = 0x1B && isCtrl)) {
            return 1
        }
        curActive := WinExist("A")
        if (hFocusUnlockGui && curActive == hFocusUnlockGui) {
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
        }
        if (curActive == hFocusWnd) {
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
        } else {
            if (hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui))
                WinActivate("ahk_id " hFocusUnlockGui)
            else
                WinActivate("ahk_id " hFocusWnd)
            return 1
        }
    }

    ; 3. Bắt mã mở khóa trực tiếp cho Full Lock (lấy ký tự thật, phân biệt hoa/thường đồng nhất với hộp thoại)
    if (!windowsLogonOnly && isKeyDown && !(isCtrl && !isAlt)) {
        char := GetRealTypedChar(vkCode, scanCode, isShift)
        if (char != "") {
            Buffer .= char
            if (StrLen(Buffer) >= KEYWORD_LENGTH) {
                lastChars := SubStr(Buffer, (-KEYWORD_LENGTH + 1)<1 ? (-KEYWORD_LENGTH + 1)-1 : (-KEYWORD_LENGTH + 1))
                if (lastChars == UNLOCK_KEYWORD) {
                    Buffer := ""
                    SetTimer(TriggerDirectUnlock,-1)
                    return 1
                }
            }
            if (StrLen(Buffer) > 50)
                Buffer := SubStr(Buffer, -31)
        }
    }

    ; 4. Kiểm tra Whitelist (Full Lock)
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

TriggerFocusUnlockPrompt:
TriggerFocusUnlockPrompt()
return

ShowFocusUnlockGUI() {
    global hFocusUnlockGui, FocusUnlockCodeInput, FocusUnlockErrorTxt
    if (!isLocked || lockMode != 1)
        return
    if (hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui)) {
        WinActivate("ahk_id " hFocusUnlockGui)
        ogcFocusUnlockCodeInput.Focus()
        return
    }

    ; Tạm giải phóng ClipCursor để chuột thao tác được trên popup mở khóa
    DllCall("ClipCursor", "Ptr", 0)

    Try FocusUnlock.Destroy()
    FocusUnlock := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", L("LC_FocusUnlockTitle")), hFocusUnlockGui := FocusUnlock.Hwnd
    FocusUnlock.OnEvent("Close", FocusUnlockGuiClose)
    FocusUnlock.OnEvent("Escape", FocusUnlockGuiEscape)
    if ((IsSet(SetGuiYellowIcon) && SetGuiYellowIcon is Func))
        SetGuiYellowIcon(hFocusUnlockGui)

    FocusUnlock.SetFont("s9.5 Norm c222222", "Segoe UI")
    FocusUnlock.Add("Text", "x16 y14 w308", "🔑 " . L("LC_FocusUnlockPrompt"))
    ogcEditFocusUnlockCodeInput := FocusUnlock.Add("Edit", "x16 y38 w308 h24 Password vFocusUnlockCodeInput")

    FocusUnlock.SetFont("s8.5 Bold cC62828", "Segoe UI")
    ogcTextFocusUnlockErrorTxt := FocusUnlock.Add("Text", "x16 y66 w308 h16 vFocusUnlockErrorTxt")

    FocusUnlock.SetFont("s9 Norm", "Segoe UI")
    ogcButtonLLC_FocusUnlockBtn := FocusUnlock.Add("Button", "x16 y88 w94 h28 Default", L("LC_FocusUnlockBtn"))
    ogcButtonLLC_FocusUnlockBtn.OnEvent("Click", SubmitFocusUnlock.Bind("Normal"))
    ogcButtonLLC_FocusWinLockBtn := FocusUnlock.Add("Button", "x116 y88 w132 h28", L("LC_FocusWinLockBtn"))
    ogcButtonLLC_FocusWinLockBtn.OnEvent("Click", SwitchFocusToWinLock.Bind("Normal"))
    ogcButtonLLC_BtnCancel := FocusUnlock.Add("Button", "x254 y88 w70 h28", L("LC_BtnCancel"))
    ogcButtonLLC_BtnCancel.OnEvent("Click", FocusUnlockGuiClose.Bind("Normal"))

    FocusUnlock.Title := L("LC_FocusUnlockTitle")
    FocusUnlock.Show("w340 h132 Center")
    if ((IsSet(SetGuiYellowIcon) && SetGuiYellowIcon is Func))
        SetGuiYellowIcon(hFocusUnlockGui)
    WinActivate("ahk_id " hFocusUnlockGui)
    ogcEditFocusUnlockCodeInput.Focus()
}

SubmitFocusUnlock:
SubmitFocusUnlock()
return

SwitchFocusToWinLock:
SwitchFocusToWinLock()
return

FocusUnlockGuiClose:
FocusUnlockGuiClose()
return
FocusUnlockGuiEscape:
FocusUnlockGuiEscape()
return

TriggerDirectUnlock:
TriggerDirectUnlock()
return

TriggerWindowsAuthPrompt:
TriggerWindowsAuthPrompt()
return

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
        ptX := NumGet(lParam+0, 0, "Int")
        ptY := NumGet(lParam+0, 4, "Int")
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
        case 0x0200: ; WM_MOUSEMOVE
            if (allowMouseMove)
                return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
            if (lockMouseMove)
                return 1
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

        case 0x020A, 0x020E: ; WM_MOUSEWHEEL, WM_MOUSEHWHEEL
            if (allowMouseWheel)
                return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
            if (lockMouseWheel || mouseLockEnabled)
                return 1
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)

        default: ; Click chuột
            if (lockMouseClick || mouseLockEnabled)
                return 1
            return DllCall("CallNextHookEx", "Ptr", 0, "Int", nCode, "Ptr", wParam, "Ptr", lParam)
    }
}

; ========================================================
; DỌN DẸP KHI THOÁT SCRIPT
; ========================================================
OnExit(LockCleanup)
LockCleanup(*) {
    global hKeyboardHook, hMouseHook
    DllCall("ClipCursor", "Ptr", 0)
    if (hKeyboardHook)
        DllCall("UnhookWindowsHookEx", "Ptr", hKeyboardHook)
    if (hMouseHook)
        DllCall("UnhookWindowsHookEx", "Ptr", hMouseHook)
    ClearLockPowerPolicy()
}

;###############  V1toV2 FUNCS  ###############
HK1_l() { ; V1toV2: HK->Func
    global
    KeyWait("Ctrl")
    KeyWait("Alt")
    KeyWait("l")
    HandleLockCenterHotkey()
return
}
;##############################################
CheckAutoLockIdle() { ; V1toV2: Lbl->Func
    global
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
        if (idleSeconds >= thresholdSec) {
            ActivateLock(0)
        }
    }
return
}
;##############################################
CheckLockCenterTooltipLeave() { ; V1toV2: Lbl->Func
    global
    MouseGetPos(, , &idUnderMouse, &ctrlUnderMouse, 2)
    if (!hLockCenterGui || idUnderMouse != hLockCenterGui || !LockCenterTooltips.Has(ctrlUnderMouse))
        ClearLockCenterTooltip()
return
}
;##############################################
OnFocusTargetChoiceChange(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := LockCenter.Submit(0)
    Try CenterMinutesUpDown := oSaved.CenterMinutesUpDown
    Try CenterRepeatCheck := oSaved.CenterRepeatCheck
    Try CenterFocusWndChoice := oSaved.CenterFocusWndChoice
    Try CenterAuthInput := oSaved.CenterAuthInput
    Try CenterMinutesInput := oSaved.CenterMinutesInput
    Try CenterTimingNow := oSaved.CenterTimingNow
    Try CenterTimingTimer := oSaved.CenterTimingTimer
    Try CenterType0 := oSaved.CenterType0
    Try CenterType1 := oSaved.CenterType1
    Try CenterType2 := oSaved.CenterType2
return
}
;##############################################
OnOpenLockSettingsFromCenter(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if (lockTimerActive && !centerEditUnlocked)
        return
    ClearLockCenterTooltip()
    currentSettingsTab := 3
    if (IsSet(ShowSettingsGui) && ShowSettingsGui is Func)
        ShowSettingsGui()
    if (hSettingsGui && WinExist(hSettingsGui)) {
        if (IsSet(SwitchSettingsTab) && SwitchSettingsTab is Func)
            SwitchSettingsTab(3)
        WinActivate(hSettingsGui)
    }
return
}
;##############################################
OnLockCenterTypeChange(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    ClearLockCenterTooltip()
    UpdateLockCenterUIState()
return
}
;##############################################
OnLockCenterTimingChange(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    UpdateLockCenterUIState()
return
}
;##############################################
OnLockCenterMinEdit(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if (isLockCenterBuilding)
        return
    isTimerNow := ogcRadioCenterTimingTimer.Value
    if (!isTimerNow) {
        ogcRadioCenterTimingTimer.Value := 1
        UpdateLockCenterUIState()
    }
return
}
;##############################################
OnLockCenterPreset5(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    SetLockCenterPreset(5)
return
}
;##############################################
OnLockCenterPreset15(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    SetLockCenterPreset(15)
return
}
;##############################################
OnLockCenterPreset30(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    SetLockCenterPreset(30)
return
}
;##############################################
OnLockCenterPreset60(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    SetLockCenterPreset(60)
return
}
;##############################################
OnVerifyCenterAuth(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := LockCenter.Submit(0)
    Try CenterMinutesUpDown := oSaved.CenterMinutesUpDown
    Try CenterRepeatCheck := oSaved.CenterRepeatCheck
    Try CenterFocusWndChoice := oSaved.CenterFocusWndChoice
    Try CenterAuthInput := oSaved.CenterAuthInput
    Try CenterMinutesInput := oSaved.CenterMinutesInput
    Try CenterTimingNow := oSaved.CenterTimingNow
    Try CenterTimingTimer := oSaved.CenterTimingTimer
    Try CenterType0 := oSaved.CenterType0
    Try CenterType1 := oSaved.CenterType1
    Try CenterType2 := oSaved.CenterType2
    if (CenterAuthInput == UNLOCK_KEYWORD) {
        centerEditUnlocked := 1
        ogcEditCenterAuthInput.Enabled := false
        ogcButtonCenterAuthBtn.Enabled := false
        ogcEditCenterAuthInput.Value := ""
        ogcButtonCenterAuthBtn.Opt("-Default")
        ogcButtonCenterBtnApply.Opt("+Default")
        UpdateLockCenterUIState()
        ogcButtonCenterBtnApply.Focus()
    } else {
        MsgBox(L("LC_AuthWrong"), L("LC_Title"), 48)
        ogcEditCenterAuthInput.Value := ""
        ogcEditCenterAuthInput.Focus()
    }
return
}
;##############################################
OnLockCenterApply(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if (lockTimerActive && !centerEditUnlocked)
        return

    oSaved := LockCenter.Submit(0)
    Try CenterMinutesUpDown := oSaved.CenterMinutesUpDown
    Try CenterRepeatCheck := oSaved.CenterRepeatCheck
    Try CenterFocusWndChoice := oSaved.CenterFocusWndChoice
    Try CenterAuthInput := oSaved.CenterAuthInput
    Try CenterMinutesInput := oSaved.CenterMinutesInput
    Try CenterTimingNow := oSaved.CenterTimingNow
    Try CenterTimingTimer := oSaved.CenterTimingTimer
    Try CenterType0 := oSaved.CenterType0
    Try CenterType1 := oSaved.CenterType1
    Try CenterType2 := oSaved.CenterType2
    selType := CenterType2 ? 2 : (CenterType1 ? 1 : 0)
    selTimer := CenterTimingTimer ? 1 : 0
    selMins := CenterMinutesInput + 0
    selRepeat := CenterRepeatCheck ? 1 : 0
    selFocusIdx := CenterFocusWndChoice + 0

    if (selType != 2 && selTimer && selMins <= 0) {
        MsgBox(L("LC_ErrMinutes"), L("Hot_ErrTitle"), 48)
        ogcEditCenterMinutesInput.Focus()
        return
    }

    targetFocusHwnd := (selFocusIdx >= 1 && selFocusIdx <= focusCandidateHwnds.Length) ? focusCandidateHwnds[selFocusIdx] : hPendingFocusWnd ; V1toV2: Verify V2 Length value = V1 MaxIndex
    if (selType == 2 && (!targetFocusHwnd || !WinExist("ahk_id " . targetFocusHwnd))) {
        MsgBox(L("LC_FocusNoTarget"), L("LC_Title"), 48)
        return
    }

    if (selType == 0 && !lockKeyboardEnabled && !mouseLockEnabled)
        return

    ; Lưu lựa chọn gần nhất
    centerLockType := selType
    centerUseTimer := (selType == 2) ? 0 : selTimer
    if (selMins > 0)
        centerTimerMinutes := selMins
    centerRepeat := (selType == 2 || !selTimer) ? 0 : selRepeat
    SaveLockCenterPreferences()

    ClearLockCenterTooltip()
    Try LockCenter.Destroy()
    hLockCenterGui := 0

    ; Thực thi kiểu khóa đã chọn
    if (selType == 2) {
        ; Focus Lock: khóa ngay lên cửa sổ mục tiêu đã chọn
        CancelLockCountdown(false)
        TriggerFocusLockDirect(targetFocusHwnd)
        return
    }

    if (!selTimer) {
        ; Khóa ngay lập tức (Full Lock hoặc Windows Screen Lock)
        CancelLockCountdown(false)
        if (selType == 1) {
            ClearLockPowerPolicy()
            DllCall("user32.dll\LockWorkStation")
        } else {
            ActivateLock(0)
        }
        return
    }

    ; Hẹn giờ đếm ngược
    StartLockCountdown(selType, selMins, selRepeat)
return
}
;##############################################
OnLockCenterCancelTimer(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if (lockTimerActive && !centerEditUnlocked)
        return
    CancelLockCountdown(true)
    ClearLockCenterTooltip()
    Try LockCenter.Destroy()
    hLockCenterGui := 0
return
}
;##############################################
LockCenterGuiClose(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
LockCenterGuiEscape()
}
;##############################################
LockCenterGuiEscape(*) { ; V1toV2: Lbl->Func
    global
    ClearLockCenterTooltip()
    Try LockCenter.Destroy()
    hLockCenterGui := 0
return
}
;##############################################
UpdateLockCountdown() { ; V1toV2: Lbl->Func
    global
    if (!lockTimerActive) {
        SetTimer(UpdateLockCountdown,0)
        return
    }

    remMs := lockTimerTargetTick - A_TickCount
    if (remMs <= 0) {
        SetTimer(UpdateLockCountdown,0)
        Try LockCountdown.Destroy()
        hLockCountdownGui := 0

        ; Đóng hộp thoại Lock Center nếu đang mở để tránh kẹt focus
        if (hLockCenterGui && WinExist("ahk_id " . hLockCenterGui)) {
            Try LockCenter.Destroy()
            hLockCenterGui := 0
        }

        execType := lockTimerType
        execMins := lockTimerMinutes
        execRepeat := lockTimerRepeat

        lockTimerActive := 0
        lockTimerLastDisplayed := ""

        if (execType == 1) {
            if (execRepeat) {
                regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
                RegWrite(1, "REG_DWORD", regPath, "PendingRepeatActive")
                RegWrite(1, "REG_DWORD", regPath, "PendingRepeatType")
                RegWrite(execMins, "REG_DWORD", regPath, "PendingRepeatMinutes")
            }
            if (IsSet(UpdateTrayTip) && UpdateTrayTip is Func)
        UpdateTrayTip()
            ClearLockPowerPolicy()
            DllCall("user32.dll\LockWorkStation")
        } else {
            if (execRepeat) {
                pendingRepeatFullLock := 1
                pendingRepeatMinutes := execMins
                regPath := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
                RegWrite(1, "REG_DWORD", regPath, "PendingRepeatActive")
                RegWrite(0, "REG_DWORD", regPath, "PendingRepeatType")
                RegWrite(execMins, "REG_DWORD", regPath, "PendingRepeatMinutes")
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
        if (hLockCenterGui && WinExist("ahk_id " . hLockCenterGui)) {
            ;Gui, LockCenter:Default ; V1toV2: removed, but applied
            V1toV2_LineFill := true ; remove me after inspection
            ogcTextCenterActiveBanner.Value := "⏱️ " . GetActiveTimerStatusText()
        }
    }
return
}
;##############################################
HideNotification() { ; V1toV2: Lbl->Func
    global
    Try Notification.Destroy()
    hToastBannerGui := 0
    RepositionCountdownToast()
return
}
;##############################################
OnPreventSleepTimeout() { ; V1toV2: Lbl->Func
    global
    if (!isLocked || (lockMode != 0 && lockMode != 1))
        return
    flags := 0x80000000 ; ES_CONTINUOUS
    if (preventScreenOff)
        flags |= 0x00000002 ; ES_DISPLAY_REQUIRED
    DllCall("SetThreadExecutionState", "UInt", flags)
return
}
;##############################################
TriggerFocusUnlockPrompt() { ; V1toV2: Lbl->Func
    global
    ShowFocusUnlockGUI()
return
}
;##############################################
SubmitFocusUnlock(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := FocusUnlock.Submit(0)
    Try FocusUnlockCodeInput := oSaved.FocusUnlockCodeInput
    if (FocusUnlockCodeInput == UNLOCK_KEYWORD) {
        Try FocusUnlock.Destroy()
        hFocusUnlockGui := 0
        UnlockKeyboard(false)
    } else {
        ogcTextFocusUnlockErrorTxt.Value := "❌ " . L("LC_AuthWrong")
        ogcEditFocusUnlockCodeInput.Value := ""
        ogcEditFocusUnlockCodeInput.Focus()
    }
return
}
;##############################################
SwitchFocusToWinLock(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    Try FocusUnlock.Destroy()
    hFocusUnlockGui := 0
    TriggerWindowsAuthPrompt() ; V1toV2: Gosub
return
}
;##############################################
FocusUnlockGuiClose(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
FocusUnlockGuiEscape()
}
;##############################################
FocusUnlockGuiEscape(*) { ; V1toV2: Lbl->Func
    global
    Try FocusUnlock.Destroy()
    hFocusUnlockGui := 0
    if (isLocked && lockMode == 1 && hFocusWnd && WinExist("ahk_id " . hFocusWnd)) {
        WinActivate("ahk_id " hFocusWnd)
        ApplyFocusClipCursor()
    }
return
}
;##############################################
TriggerDirectUnlock() { ; V1toV2: Lbl->Func
    global
    UnlockKeyboard(false)
return
}
;##############################################
TriggerWindowsAuthPrompt() { ; V1toV2: Lbl->Func
    global
    if (hFocusUnlockGui && WinExist("ahk_id " . hFocusUnlockGui)) {
        Try FocusUnlock.Destroy()
        hFocusUnlockGui := 0
    }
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
    DllCall("user32.dll\LockWorkStation")
return
}
