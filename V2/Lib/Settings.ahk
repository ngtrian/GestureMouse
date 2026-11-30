#Requires AutoHotkey v2.0
; Settings.ahk - Quản lý Giao diện Cài đặt (Settings GUI) phong cách Windows 11 Fluent Cards

#Include "*i Language.ahk"

global currentSettingsTab   := 1
global isCodeRevealed       := 0
global hChangeCodeGui       := 0
global SettingsTooltips     := Map()
global LastSettingsTipHwnd  := 0
global SidebarNavBitmaps    := Map()
global SidebarIconHwnds     := Map()
global SidebarCtrlToIdx     := Map()
global hoverSidebarTab      := 0
global LockTabIcons         := Map()
global GestureBadgeBitmaps  := Map()
global hBtnToggleReveal     := 0
global hAboutHeroBmp        := 0
global SettingsPreloadOnly  := false
global hSettingsSep         := 0
global hShortcutsScroll     := 0
global TabScrollNames       := ["Tab1Scroll", "Tab2Scroll", "Tab3Scroll", "ShortcutsScroll", "Tab5Panel"]
global TabScrollHwnds       := [0, 0, 0, 0, 0]
global TabScrollHwndToNum   := Map()
global TabCards             := [[], [], [], []]
global TabScrollPos         := [0, 0, 0, 0, 0]
global TabContentH          := [0, 0, 0, 0, 0]
global TabStaticColors      := [Map(), Map(), Map(), Map()]
global Settings             := 0

; ========================================================
; HELPER DỰNG LAYOUT THỐNG NHẤT CHO CÁC TAB & CONTROL
; ========================================================
AddSidebarNav(idx, yPos, iconChar, labelText) {
    global NavBg1, NavBg2, NavBg3, NavBg4, NavBg5
    global NavInd1, NavInd2, NavInd3, NavInd4, NavInd5
    global NavIco1, NavIco2, NavIco3, NavIco4, NavIco5
    global NavTxt1, NavTxt2, NavTxt3, NavTxt4, NavTxt5
    global SidebarNavBitmaps, SidebarIconHwnds, SidebarCtrlToIdx
    indY := yPos + 7
    Settings.SetFont("s9.5 Norm c444444", "Segoe UI")
    ogcProgressNavBgidx := Settings.Add("Progress", "x10 y" . yPos . " w192 h34 BackgroundEAEAEA cEAEAEA vNavBg" . idx . " -Theme Disabled", "100"), hBg := ogcProgressNavBgidx.hwnd
    ogcProgressNavIndidx := Settings.Add("Progress", "x10 y" . indY . " w3 h20 Background0067C0 c0067C0 vNavInd" . idx . " -Theme Disabled", "100")
    SidebarCtrlToIdx[hBg] := idx ;  V1toV2: Invalid Index errors?, try 'SidebarCtrlToIdx.Push(<val>)'
    if (SidebarNavBitmaps.Has(idx)) {
        hBmpInit := SidebarNavBitmaps[idx].inactive
        ogcPictureNavIcoidx := Settings.Add("Picture", "x22 y" . indY . " +0x100 vNavIco" . idx, "HBITMAP:*" . hBmpInit), hIco := ogcPictureNavIcoidx.hwnd
        SidebarIconHwnds[idx] := hIco ;  V1toV2: Invalid Index errors?, try 'SidebarIconHwnds.Push(<val>)'
        SidebarCtrlToIdx[hIco] := idx ;  V1toV2: Invalid Index errors?, try 'SidebarCtrlToIdx.Push(<val>)'
        ogcTextNavTxtidx := Settings.Add("Text", "x48 y" . yPos . " w150 h34 +0x200 +BackgroundTrans vNavTxt" . idx, labelText), hTxt := ogcTextNavTxtidx.hwnd
        SidebarCtrlToIdx[hTxt] := idx ;  V1toV2: Invalid Index errors?, try 'SidebarCtrlToIdx.Push(<val>)'
    } else {
        ogcTextNavTxtidx := Settings.Add("Text", "x20 y" . yPos . " w180 h34 +0x200 +BackgroundTrans vNavTxt" . idx, "  " . iconChar . "  " . labelText), hTxt := ogcTextNavTxtidx.hwnd
        SidebarCtrlToIdx[hTxt] := idx ;  V1toV2: Invalid Index errors?, try 'SidebarCtrlToIdx.Push(<val>)'
    }
}

AddSettingsTabHeader(titleKey, subKey, titleWidth := 536) {
    Settings.SetFont("s13 Bold c004499", "Segoe UI")
    Settings.Add("Text", "x228 y12 w" . titleWidth, L(titleKey))
    Settings.SetFont("s8.5 Norm c666666", "Segoe UI")
    Settings.Add("Text", "x228 y35 w" . titleWidth, L(subKey))
}

GetSettingsGuiObj(guiRef) {
    global Settings, Tab1Scroll, Tab2Scroll, Tab3Scroll, ShortcutsScroll, Tab5Panel
    if (guiRef is Gui)
        return guiRef
    switch String(guiRef) {
        case "Tab1Scroll": return Tab1Scroll
        case "Tab2Scroll": return Tab2Scroll
        case "Tab3Scroll": return Tab3Scroll
        case "ShortcutsScroll": return ShortcutsScroll
        case "Tab5Panel": return Tab5Panel
        default: return Settings
    }
}

AddSettingsIcon(x, y, w, h, relPath, resId := 0, guiName := "Settings") {
    guiObj := GetSettingsGuiObj(guiName)
    hPic := 0
    if (A_IsCompiled && resId > 0) {
        ogcA_ScriptFullPathhPic := guiObj.Add("Picture", "x" . x . " y" . y . " w" . w . " h" . h . " Icon-" . resId, A_ScriptFullPath), hPic := ogcA_ScriptFullPathhPic.hwnd
    } else {
        fullPath := A_ScriptDir . "\" . relPath
        if (!FileExist(fullPath))
            fullPath := A_ScriptDir . "\..\" . relPath
        if (FileExist(fullPath))
            ogcfullPathhPic := guiObj.Add("Picture", "x" . x . " y" . y . " w" . w . " h" . h, fullPath), hPic := ogcfullPathhPic.hwnd
    }
    return hPic
}

AddMouseActionRow(card, icoRelPath, resId, labelKey, descKey) {
    global Tab2Scroll
    yPos := card.curY
    icoY := yPos - 1
    hIco := AddSettingsIcon(28, icoY, 20, 20, icoRelPath, resId, "Tab2Scroll")
    CardAddItem(card, hIco, icoY)
    Tab2Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcLlabelKeyhLbl := Tab2Scroll.Add("Text", "x58 y" . yPos . " w154", L(labelKey)), hLbl := ogcLlabelKeyhLbl.hwnd
    Tab2Scroll.SetFont("s8.5 Norm c555555", "Segoe UI")
    ogcLdescKeyhDesc := Tab2Scroll.Add("Text", "x216 y" . yPos . " w306", "→ " . L(descKey)), hDesc := ogcLdescKeyhDesc.hwnd
    CardAddItem(card, hLbl, yPos)
    CardAddItem(card, hDesc, yPos)
    card.curY += 26
}

AddBrowserGestureRow(card, hBmp1, labelKey1, tipKey1, hBmp2, labelKey2, tipKey2) {
    global SettingsTooltips, Tab2Scroll
    yPos := card.curY
    badgeY := yPos - 2
    Tab2Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcLlabelKey1hLbl1 := Tab2Scroll.Add("Text", "x28 y" . yPos . " w154", L(labelKey1)), hLbl1 := ogcLlabelKey1hLbl1.hwnd
    CardAddItem(card, hLbl1, yPos)
    if (hBmp1) {
        ogcHBITMAPhBmp1hBadge1 := Tab2Scroll.Add("Picture", "x186 y" . badgeY . " +0x100", "HBITMAP:*" . hBmp1), hBadge1 := ogcHBITMAPhBmp1hBadge1.hwnd
        SettingsTooltips[hBadge1] := L(tipKey1) ;  V1toV2: Invalid Index errors?, try 'SettingsTooltips.Push(<val>)'
        CardAddItem(card, hBadge1, badgeY)
    }

    Tab2Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcLlabelKey2hLbl2 := Tab2Scroll.Add("Text", "x274 y" . yPos . " w166", L(labelKey2)), hLbl2 := ogcLlabelKey2hLbl2.hwnd
    CardAddItem(card, hLbl2, yPos)
    if (hBmp2) {
        ogcHBITMAPhBmp2hBadge2 := Tab2Scroll.Add("Picture", "x446 y" . badgeY . " +0x100", "HBITMAP:*" . hBmp2), hBadge2 := ogcHBITMAPhBmp2hBadge2.hwnd
        SettingsTooltips[hBadge2] := L(tipKey2) ;  V1toV2: Invalid Index errors?, try 'SettingsTooltips.Push(<val>)'
        CardAddItem(card, hBadge2, badgeY)
    }
    card.curY += 24
}

WM_MOUSEMOVE_SETTINGS(wParam, lParam, msg, hwnd) {
    global SettingsTooltips, LastSettingsTipHwnd, hSettingsGui, SidebarCtrlToIdx, currentSettingsTab
    if (!hSettingsGui || !WinExist("ahk_id " . hSettingsGui))
        return

    MouseGetPos(, , &idUnderMouse, &ctrlUnderMouse, 2)
    if (idUnderMouse == hSettingsGui && ctrlUnderMouse && SettingsTooltips.Has(ctrlUnderMouse)) {
        if (LastSettingsTipHwnd != ctrlUnderMouse) {
            LastSettingsTipHwnd := ctrlUnderMouse
            ToolTip(SettingsTooltips[ctrlUnderMouse])
            SetTimer(CheckSettingsTooltipLeave,120)
        }
    } else if (LastSettingsTipHwnd) {
        ClearSettingsTooltip()
    }

    newHoverIdx := 0
    if (idUnderMouse == hSettingsGui) {
        if (ctrlUnderMouse && SidebarCtrlToIdx.Has(ctrlUnderMouse)) {
            newHoverIdx := SidebarCtrlToIdx[ctrlUnderMouse]
        } else {
            newHoverIdx := GetSidebarTabAtCursor()
        }
        if (newHoverIdx == currentSettingsTab)
            newHoverIdx := 0
    }
    SetSidebarHover(newHoverIdx)
}

GetSidebarTabAtCursor() {
    global hSettingsGui
    if (!hSettingsGui)
        return 0
    pt := Buffer(8, 0) ; V1toV2: if 'pt' is a UTF-16 string, use 'VarSetStrCapacity(&pt, 8)' and replace all instances of 'pt.Ptr' with 'StrPtr(pt)'
    DllCall("GetCursorPos", "Ptr", pt.Ptr)
    DllCall("ScreenToClient", "Ptr", hSettingsGui, "Ptr", pt.Ptr)
    scale := A_ScreenDPI / 96.0
    lx := NumGet(pt, 0, "Int") / scale
    ly := NumGet(pt, 4, "Int") / scale
    if (lx < 10 || lx > 202)
        return 0
    Loop 5 {
        yTop := 16 + (A_Index - 1) * 40
        if (ly >= yTop && ly <= yTop + 34)
            return A_Index
    }
    return 0
}

SetSidebarHover(idx) {
    global hoverSidebarTab, currentSettingsTab, hSettingsGui, SidebarNavBitmaps, SidebarIconHwnds
    if (idx == hoverSidebarTab)
        return
    prev := hoverSidebarTab
    hoverSidebarTab := idx
    if (!hSettingsGui)
        return

    ;Gui, Settings:Default ; V1toV2: removed, but applied
    V1toV2_LineFill := true ; remove me after inspection
    if (prev > 0 && prev != currentSettingsTab) {
        ogcNavBg%prev%.Visible := false
        Settings.SetFont("s9.5 Norm c444444", "Segoe UI")
        ogcNavTxt%prev%.SetFont("s9.5 Norm c444444", "Segoe UI")
        if (SidebarIconHwnds.Has(prev) && SidebarNavBitmaps.Has(prev))
            DllCall("SendMessage", "Ptr", SidebarIconHwnds[prev], "UInt", 0x0172, "Ptr", 0, "Ptr", SidebarNavBitmaps[prev].inactive)
    }

    if (idx > 0 && idx != currentSettingsTab) {
        ogcNavBg%idx%.Opt("+BackgroundE8E8E8 +cE8E8E8")
        ogcNavBg%idx%.Visible := true
        Settings.SetFont("s9.5 Norm c222222", "Segoe UI")
        ogcNavTxt%idx%.SetFont("s9.5 Norm c222222", "Segoe UI")
        if (SidebarIconHwnds.Has(idx) && SidebarNavBitmaps.Has(idx))
            DllCall("SendMessage", "Ptr", SidebarIconHwnds[idx], "UInt", 0x0172, "Ptr", 0, "Ptr", SidebarNavBitmaps[idx].hover)
        SetTimer(CheckSidebarHoverLeave,80)
    } else {
        SetTimer(CheckSidebarHoverLeave,0)
    }

    scale := A_ScreenDPI / 96.0
    rcSide := Buffer(16, 0) ; V1toV2: if 'rcSide' is a UTF-16 string, use 'VarSetStrCapacity(&rcSide, 16)' and replace all instances of 'rcSide.Ptr' with 'StrPtr(rcSide)'
    NumPut("Int", Round(8 * scale), rcSide, 0)
    NumPut("Int", Round(12 * scale), rcSide, 4)
    NumPut("Int", Round(206 * scale), rcSide, 8)
    NumPut("Int", Round(216 * scale), rcSide, 12)
    DllCall("RedrawWindow", "Ptr", hSettingsGui, "Ptr", rcSide.Ptr, "Ptr", 0, "UInt", 0x0185)
}

CheckSidebarHoverLeave:
CheckSidebarHoverLeave()
return

ClearSettingsTooltip() {
    global LastSettingsTipHwnd
    if (LastSettingsTipHwnd) {
        ToolTip()
        LastSettingsTipHwnd := 0
    }
    SetTimer(CheckSettingsTooltipLeave,0)
}

CheckSettingsTooltipLeave:
CheckSettingsTooltipLeave()
return

GetIdleMinuteIndex(mins) {
    static minuteOptions := [1, 3, 5, 10, 15, 30, 60]
    for idx, val in minuteOptions {
        if (mins == val)
            return idx
    }
    return 3 ; Mặc định 5 phút
}

; ========================================================
; HÀM CẬP NHẬT NHANH CÁC CONTROL KHI TÁI SỬ DỤNG GUI (SINGLETON)
; ========================================================
UpdateSettingsGuiControls() {
    global

    ; Đọc trạng thái khởi động cùng Windows
    AutoStart := ""
    try AutoStart := RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    AutoStart := (AutoStart != "") ? 1 : 0
    ogcAutoStart.Value := AutoStart

    ; Đọc phương pháp cuộn chuột
    ScrollStyle := ""
    try ScrollStyle := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "ScrollStyle")
    if (ScrollStyle = "" || ScrollStyle < 1 || ScrollStyle > 2)
        ScrollStyle := 1
    chkS1 := (ScrollStyle = 1) ? 1 : 0
    chkS2 := (ScrollStyle = 2) ? 1 : 0
    ogcScrollStyle1.Value := chkS1
    ogcScrollStyle2.Value := chkS2

    ; Đọc trạng thái Cử chỉ chuột
    ogcGestureEnabled.Value := GestureScrollEnabled

    ; Cập nhật cấu hình khóa
    if ((IsSet(LoadLockSettings) && LoadLockSettings is Func))
        LoadLockSettings()

    ogclockKeyboardEnabled.Value := lockKeyboardEnabled
    ogcmouseLockEnabled.Value := mouseLockEnabled

    ogcautoLockIdleEnabled.Value := autoLockIdleEnabled
    ogcautoLockIdleMinutesChoice.%"Enable" autoLockIdleEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    selIdleIdx := GetIdleMinuteIndex(autoLockIdleMinutes)
    ogcautoLockIdleMinutesChoice.Choose(selIdleIdx)

    ogcpreventScreenOff.Value := preventScreenOff
    ogcpreventSleep.Value := preventSleep
    ogcpreventSleepUnlimited.Value := preventSleepUnlimited
    ogcpreventSleepHours.Value := preventSleepHours
    ogcpreventSleepMinutes.Value := preventSleepMinutes
    UpdatePreventSleepControlsState()
    ogcalwaysShowLockToast.Value := alwaysShowLockToast
    ogcrequireCodeForTimerEdit.Value := requireCodeForTimerEdit
    ogcUnlockCodeDisplay.Value := UNLOCK_KEYWORD
    UpdateLockAuthControlsState(windowsLogonOnly)

    chkVI := (CurrentLang = "vi") ? 1 : 0
    chkEN := (CurrentLang = "en") ? 1 : 0
    ogcLangVI.Value := chkVI
    ogcLangEN.Value := chkEN

    ogcAOTEnabled.Value := AOTEnabled
    ogcAOTBorderEnabled.Value := AOTBorderEnabled
    if ((IsSet(FormatAOTHotkeyText) && FormatAOTHotkeyText is Func))
        ogcAOTHotkeyBtn.Value := FormatAOTHotkeyText(AOTHotkey)
    ogcAOTHotkeyBtn.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAOTBorderEnabled.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAOTUnpinAllBtn.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    ogcScreenOffEnabled.Value := ScreenOffEnabled
    if ((IsSet(FormatScreenOffHotkeyText) && FormatScreenOffHotkeyText is Func))
        ogcScreenOffHotkeyBtn.Value := FormatScreenOffHotkeyText(ScreenOffHotkey)
    ogcScreenOffHotkeyBtn.%"Enable" ScreenOffEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    ogcAppWinSwitchEnabled.Value := AppWinSwitchEnabled
    ogcAppWinSwitchShowPreview.Value := AppWinSwitchShowPreview
    if ((IsSet(FormatAppWinSwitchHotkeyText) && FormatAppWinSwitchHotkeyText is Func)) {
        ogcAppWinSwitchHotkeyBtn.Value := FormatAppWinSwitchHotkeyText(AppWinSwitchHotkey)
        ogcAppWinSwitchBackHotkeyBtn.Value := FormatAppWinSwitchHotkeyText(AppWinSwitchBackHotkey)
    }
    ogcAppWinSwitchHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchBackHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchShowPreview.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinimizeHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinRestoreHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinRestoreTrackManual.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinHopperHotkeyBtn.%"Enable" WinHopperEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinHopperBackHotkeyBtn.%"Enable" WinHopperEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinHopperShowPreview.%"Enable" WinHopperEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    ogcWinMinRestoreEnabled.Value := WinMinRestoreEnabled
    ogcWinMinRestoreTrackManual.Value := WinMinRestoreTrackManual
    if ((IsSet(FormatWinMinRestoreHotkeyText) && FormatWinMinRestoreHotkeyText is Func)) {
        ogcWinMinimizeHotkeyBtn.Value := FormatWinMinRestoreHotkeyText(WinMinimizeHotkey)
        ogcWinRestoreHotkeyBtn.Value := FormatWinMinRestoreHotkeyText(WinRestoreHotkey)
    }
    ogcWinMinimizeHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinRestoreHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinRestoreTrackManual.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    SyncMicControlsFromState()
    UpdateAllCardSummaries()
}

; ========================================================
; HÀM VÀ LABEL ĐIỀU HƯỚNG SIDEBAR (TÔ NỀN ACTIVE TAB)
; ========================================================
OnNav1:
OnNav1()
return
OnNav2:
OnNav2()
return
OnNav3:
OnNav3()
return
OnNav4:
OnNav4()
return
OnNav5:
OnNav5()
return

SwitchSettingsTab(tabNum, skipRedraw := false) {
    global currentSettingsTab, hoverSidebarTab, hSettingsGui, TabScrollHwnds, SidebarNavBitmaps, SidebarIconHwnds
    ClearSettingsTooltip()
    hoverSidebarTab := 0
    SetTimer(CheckSidebarHoverLeave,0)
    if (tabNum < 1 || tabNum > 5)
        tabNum := 1
    prevTab := currentSettingsTab
    currentSettingsTab := tabNum
    if (!hSettingsGui)
        return
    ;Gui, Settings:Default ; V1toV2: removed, but applied
    V1toV2_LineFill := true ; remove me after inspection

    Loop 5 {
        hPanel := TabScrollHwnds[A_Index]
        if (!hPanel)
            continue
        if (A_Index == tabNum) {
            SyncTabScrollPanelSize(A_Index)
            DllCall("SetWindowPos", "Ptr", hPanel, "Ptr", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0053) ; HWND_TOP|SWP_NOMOVE|SWP_NOSIZE|SWP_NOACTIVATE|SWP_SHOWWINDOW
            if (A_Index <= 4)
                UpdateTabScrollInfo(A_Index)
            DllCall("RedrawWindow", "Ptr", hPanel, "Ptr", 0, "Ptr", 0, "UInt", 0x0185)
        } else {
            DllCall("ShowWindow", "Ptr", hPanel, "Int", 0) ; SW_HIDE
        }
    }

    ; Khóa vẽ tạm thời vùng sidebar để gom toàn bộ thay đổi vào 1 lần repaint duy nhất, tránh chớp
    if (!skipRedraw)
        DllCall("SendMessage", "Ptr", hSettingsGui, "UInt", 0x000B, "Ptr", 0, "Ptr", 0) ; WM_SETREDRAW = FALSE

    Loop 5 {
        isActive := (A_Index == tabNum)
        if (!skipRedraw && A_Index != tabNum && A_Index != prevTab)
            continue
        if (isActive) {
            ogcNavBg%A_Index%.Opt("+BackgroundEAEAEA +cEAEAEA")
            ogcNavBg%A_Index%.Visible := true
            ogcNavInd%A_Index%.Visible := true
            Settings.SetFont("s9.5 Bold c005FB8", "Segoe UI")
        } else {
            ogcNavBg%A_Index%.Visible := false
            ogcNavInd%A_Index%.Visible := false
            Settings.SetFont("s9.5 Norm c444444", "Segoe UI")
        }
        ogcNavTxt%A_Index%.SetFont("s9.5 Norm c444444", "Segoe UI")
        if (SidebarIconHwnds.Has(A_Index) && SidebarNavBitmaps.Has(A_Index)) {
            hBmp := isActive ? SidebarNavBitmaps[A_Index].active : SidebarNavBitmaps[A_Index].inactive
            DllCall("SendMessage", "Ptr", SidebarIconHwnds[A_Index], "UInt", 0x0172, "Ptr", 0, "Ptr", hBmp)
        }
    }

    if (!skipRedraw) {
        DllCall("SendMessage", "Ptr", hSettingsGui, "UInt", 0x000B, "Ptr", 1, "Ptr", 0) ; WM_SETREDRAW = TRUE
        scale := A_ScreenDPI / 96.0
        rcSidebar := Buffer(16, 0) ; V1toV2: if 'rcSidebar' is a UTF-16 string, use 'VarSetStrCapacity(&rcSidebar, 16)' and replace all instances of 'rcSidebar.Ptr' with 'StrPtr(rcSidebar)'
        NumPut("Int", Round(215 * scale), rcSidebar, 8)
        NumPut("Int", Round(520 * scale), rcSidebar, 12)
        DllCall("RedrawWindow", "Ptr", hSettingsGui, "Ptr", rcSidebar.Ptr, "Ptr", 0, "UInt", 0x0185)
    }
}

; ========================================================
; THAO TÁC XEM/ẨN MÃ MỞ KHÓA (REVEAL / HIDE CODE)
; ========================================================
ToggleRevealCode:
ToggleRevealCode()
return

UpdateRevealButtonVisual(revealed) {
    global LockTabIcons, hBtnToggleReveal, SettingsTooltips
    if (!hBtnToggleReveal)
        return
    hIcon := revealed ? LockTabIcons["eye_hide"] : LockTabIcons["eye_show"]
    if (hIcon)
        DllCall("SendMessage", "Ptr", hBtnToggleReveal, "UInt", 0x00F7, "Ptr", 1, "Ptr", hIcon)
    SettingsTooltips[hBtnToggleReveal] := revealed ? L("Lock_RevealHideTip") : L("Lock_RevealShowTip") ;  V1toV2: Invalid Index errors?, try 'SettingsTooltips.Push(<val>)'
}

; ========================================================
; DIALOG ĐỔI MÃ MỞ KHÓA (POPUP CHUYÊN DỤNG XÁC THỰC 2 LẦN)
; ========================================================
OpenChangeCodeGui:
OpenChangeCodeGui()
return

SubmitChangeCode:
SubmitChangeCode()
return

CloseChangeCodeGui:
CloseChangeCodeGui()
return
ChangeCodeGuiClose:
ChangeCodeGuiEscape:
ChangeCodeGuiEscape()
return

; ========================================================
; MỞ TRUNG TÂM KHÓA TỪ SETTINGS
; ========================================================
ActionOpenLockCenter:
ActionOpenLockCenter()
return

ActionFocusLockFromSettings:
ActionFocusLockFromSettings()
return

OnToggleIdleCheck:
OnToggleIdleCheck()
return

OnTogglePreventSleep:
OnTogglePreventSleep()
return

OnChangePreventSleepTime:
OnChangePreventSleepTime()
return

UpdatePreventSleepControlsState() {
    global preventSleep, preventSleepUnlimited
    enUnlim := preventSleep ? 1 : 0
    enTime  := (preventSleep && !preventSleepUnlimited) ? 1 : 0
    ogcpreventSleepUnlimited.%"Enable" enUnlim%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcpreventSleepHours.%"Enable" enTime%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcUdSleepHrs.%"Enable" enTime%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcTxtSleepHrs.%"Enable" enTime%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcpreventSleepMinutes.%"Enable" enTime%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcUdSleepMins.%"Enable" enTime%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcTxtSleepMins.%"Enable" enTime%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
}

OnSelectUnlockModeCustom:
OnSelectUnlockModeCustom()
return

OnSelectUnlockModeWinOnly:
OnSelectUnlockModeWinOnly()
return

UpdateLockAuthControlsState(winOnly) {
    global isCodeRevealed, UNLOCK_KEYWORD
    winOnlyFlag := winOnly ? 1 : 0
    enableCustom := winOnlyFlag ? 0 : 1
    ogcUnlockModeCustom.Value := enableCustom
    ogcUnlockModeWinOnly.Value := winOnlyFlag
    if (winOnlyFlag && isCodeRevealed) {
        isCodeRevealed := 0
        ogcUnlockCodeDisplay.Opt("+Password")
        UpdateRevealButtonVisual(false)
        ogcUnlockCodeDisplay.Value := UNLOCK_KEYWORD
    }
    ogcLockKeyPromptLbl.%"Enable" enableCustom%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcUnlockCodeDisplay.%"Enable" enableCustom%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcBtnToggleReveal.%"Enable" enableCustom%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcBtnChangeCode.%"Enable" enableCustom%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcrequireCodeForTimerEdit.%"Enable" enableCustom%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
}

OnLangRadio:
OnLangRadio()
return

RefreshSettingsGui:
RefreshSettingsGui()
return

OnToggleGestureCheckbox:
OnToggleGestureCheckbox()
return

OpenAboutFromSettings:
OpenAboutFromSettings()
return

; ========================================================
; TỰ ĐỘNG LƯU CÀI ĐẶT (AUTO-SAVE MỖI KHI THAY ĐỔI)
; ========================================================
SaveSettings:
SaveSettings()
return
Save:
Save()
return

; ========================================================
; CÀI ĐẶT ALWAYS ON TOP
; ========================================================
OnToggleAOTEnabled:
OnToggleAOTEnabled()
return

OnToggleAOTBorder:
OnToggleAOTBorder()
return

OnUnpinAllAOT:
OnUnpinAllAOT()
return

OnChangeAOTHotkey:
OnChangeAOTHotkey()
return

SavePickedAOTHotkey(newHk) {
    global AOTHotkey
    AOTHotkey := newHk
    RegWrite(AOTHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTHotkey")
    ogcAOTHotkeyBtn.Value := FormatHotkeyText(AOTHotkey)
    UpdateShortcutsCardSummaries()
}

; ========================================================
; TẮT MÀN HÌNH NHANH (SCREEN OFF)
; ========================================================
OnToggleScreenOffEnabled:
OnToggleScreenOffEnabled()
return

; ========================================================
; CHẶN POPUP TỰ ĐỘNG (POPUP BLOCKER)
; ========================================================
OnTogglePopupBlockerEnabled:
OnTogglePopupBlockerEnabled()
return

OnOpenPopupBlockerMgr:
OnOpenPopupBlockerMgr()
return

OnQuickPickPopupTarget:
OnQuickPickPopupTarget()
return

OnChangePopupPickHotkey:
OnChangePopupPickHotkey()
return

SavePickedPopupPickHotkey(newHk) {
    global PopupPickHotkey
    PopupPickHotkey := newHk
    if ((IsSet(SavePopupBlockerSettings) && SavePopupBlockerSettings is Func))
        SavePopupBlockerSettings()
    if ((IsSet(ApplyPopupPickHotkey) && ApplyPopupPickHotkey is Func))
        ApplyPopupPickHotkey()
    ogcPopupPickHotkeyBtn.Value := FormatHotkeyText(PopupPickHotkey)
    if ((IsSet(RebuildTrayMenu) && RebuildTrayMenu is Func))
        RebuildTrayMenu()
    UpdateShortcutsCardSummaries()
}

SyncPopupBlockerSettingsUI() {
    global PopupBlockerEnabled, hSettingsGui
    if (hSettingsGui && WinExist("ahk_id " . hSettingsGui)) {
        ogcPopupBlockerEnabled.Value := (PopupBlockerEnabled ? 1 : 0)
        UpdateShortcutsCardSummaries()
    }
}

OnChangeScreenOffHotkey:
OnChangeScreenOffHotkey()
return

SavePickedScreenOffHotkey(newHk) {
    global ScreenOffHotkey
    ScreenOffHotkey := newHk
    if ((IsSet(SaveScreenOffSettings) && SaveScreenOffSettings is Func))
        SaveScreenOffSettings()
    ogcScreenOffHotkeyBtn.Value := FormatHotkeyText(ScreenOffHotkey)
    if ((IsSet(RebuildTrayMenu) && RebuildTrayMenu is Func))
        RebuildTrayMenu()
    UpdateShortcutsCardSummaries()
}

OnTestScreenOff:
OnTestScreenOff()
return

; ========================================================
; APP WINDOW SWITCHER (CHUYỂN CỬA SỔ CÙNG ỨNG DỤNG)
; ========================================================
OnToggleAppWinSwitchEnabled:
OnToggleAppWinSwitchEnabled()
return

OnToggleAppWinSwitchPreview:
OnToggleAppWinSwitchPreview()
return

OnChangeAppWinSwitchFwdHotkey:
OnChangeAppWinSwitchFwdHotkey()
return

SavePickedAppWinSwitchFwdHotkey(newHk) {
    global AppWinSwitchHotkey
    AppWinSwitchHotkey := newHk
    RegWrite(AppWinSwitchHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchHotkey")
    ogcAppWinSwitchHotkeyBtn.Value := FormatHotkeyText(AppWinSwitchHotkey)
    if ((IsSet(ApplyAppWindowSwitcherHotkeys) && ApplyAppWindowSwitcherHotkeys is Func))
        ApplyAppWindowSwitcherHotkeys()
    UpdateShortcutsCardSummaries()
}

OnChangeAppWinSwitchBackHotkey:
OnChangeAppWinSwitchBackHotkey()
return

SavePickedAppWinSwitchBackHotkey(newHk) {
    global AppWinSwitchBackHotkey
    AppWinSwitchBackHotkey := newHk
    RegWrite(AppWinSwitchBackHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchBackHotkey")
    ogcAppWinSwitchBackHotkeyBtn.Value := FormatHotkeyText(AppWinSwitchBackHotkey)
    if ((IsSet(ApplyAppWindowSwitcherHotkeys) && ApplyAppWindowSwitcherHotkeys is Func))
        ApplyAppWindowSwitcherHotkeys()
    UpdateShortcutsCardSummaries()
}

; ========================================================
; THU NHỎ & PHỤC HỒI CỬA SỔ (MINIMIZE & RESTORE)
; ========================================================
OnToggleWinMinRestoreEnabled:
OnToggleWinMinRestoreEnabled()
return

OnToggleWinMinRestoreTrackManual:
OnToggleWinMinRestoreTrackManual()
return

OnChangeWinMinimizeHotkey:
OnChangeWinMinimizeHotkey()
return

SavePickedWinMinimizeHotkey(newHk) {
    global WinMinimizeHotkey
    WinMinimizeHotkey := newHk
    if ((IsSet(SaveMinimizeRestoreSettings) && SaveMinimizeRestoreSettings is Func))
        SaveMinimizeRestoreSettings()
    ogcWinMinimizeHotkeyBtn.Value := FormatHotkeyText(WinMinimizeHotkey)
    if ((IsSet(ApplyMinimizeRestoreHotkeys) && ApplyMinimizeRestoreHotkeys is Func))
        ApplyMinimizeRestoreHotkeys()
    UpdateShortcutsCardSummaries()
}

OnChangeWinRestoreHotkey:
OnChangeWinRestoreHotkey()
return

SavePickedWinRestoreHotkey(newHk) {
    global WinRestoreHotkey
    WinRestoreHotkey := newHk
    if ((IsSet(SaveMinimizeRestoreSettings) && SaveMinimizeRestoreSettings is Func))
        SaveMinimizeRestoreSettings()
    ogcWinRestoreHotkeyBtn.Value := FormatHotkeyText(WinRestoreHotkey)
    if ((IsSet(ApplyMinimizeRestoreHotkeys) && ApplyMinimizeRestoreHotkeys is Func))
        ApplyMinimizeRestoreHotkeys()
    UpdateShortcutsCardSummaries()
}

OpenGitHubLink:
OpenGitHubLink()
return


SettingsGuiClose:
SettingsGuiClose()
return
SettingsGuiEscape:
SettingsGuiEscape()
return

; ========================================================
; DIALOG CẤU HÌNH NGOẠI LỆ (WHITELIST)
; ========================================================
OpenWhitelistGui:
OpenWhitelistGui()
return

ApplyWhitelist:
ApplyWhitelist()
return

CloseWhitelistGui:
CloseWhitelistGui()
return
WhitelistGuiClose:
WhitelistGuiEscape:
WhitelistGuiEscape()
return

; Giải phóng các GDI HBITMAP và HICON đã cache của giao diện Cài đặt khi thoát ứng dụng
CleanupSettingsIcons() {
    global SidebarNavBitmaps, LockTabIcons, GestureBadgeBitmaps, ChevronBitmaps, hAboutHeroBmp
    for idx, states in SidebarNavBitmaps {
        if (states.inactive)
            DllCall("DeleteObject", "Ptr", states.inactive)
        if (states.hover)
            DllCall("DeleteObject", "Ptr", states.hover)
        if (states.active)
            DllCall("DeleteObject", "Ptr", states.active)
    }
    SidebarNavBitmaps := map()

    if (IsObject(ChevronBitmaps)) {
        for _, hBmp in ChevronBitmaps {
            if (hBmp)
                DllCall("DeleteObject", "Ptr", hBmp)
        }
        ChevronBitmaps := map()
    }

    for dirKey, hBmp in GestureBadgeBitmaps {
        if (hBmp)
            DllCall("DeleteObject", "Ptr", hBmp)
    }
    GestureBadgeBitmaps := map()

    for iconKey, hIcon in LockTabIcons {
        if (hIcon)
            DllCall("DestroyIcon", "Ptr", hIcon)
    }
    LockTabIcons := map()

    if (hAboutHeroBmp) {
        DllCall("DeleteObject", "Ptr", hAboutHeroBmp)
        hAboutHeroBmp := 0
    }
}

; ========================================================
; RESIZE CỬA SỔ SETTINGS & VÙNG CUỘN DỌC TAB PHÍM TẮT
; ========================================================
SettingsGuiSize:
SettingsGuiSize()
return

HandleSettingsGuiResize(guiW, guiH) {
    global hSettingsGui, hSettingsSep, hShortcutsScroll, currentSettingsTab, TabScrollHwnds
    if (!hSettingsGui)
        return

    sepH := (guiH > 28) ? (guiH - 28) : 10
    if (hSettingsSep)
        GuiCtrlFromHwnd(hSettingsSep).Move(, , , sepH)

    if (currentSettingsTab >= 1 && currentSettingsTab <= 5 && TabScrollHwnds[currentSettingsTab]) {
        SyncTabScrollPanelSize(currentSettingsTab)
        if (currentSettingsTab <= 4)
            UpdateTabScrollInfo(currentSettingsTab)
    }
}

SyncTabScrollPanelSize(tabNum) {
    global hSettingsGui, TabScrollHwnds
    hPanel := TabScrollHwnds[tabNum]
    if (!hSettingsGui || !hPanel)
        return
    rc := Buffer(16, 0) ; V1toV2: if 'rc' is a UTF-16 string, use 'VarSetStrCapacity(&rc, 16)' and replace all instances of 'rc.Ptr' with 'StrPtr(rc)'
    DllCall("GetClientRect", "Ptr", hSettingsGui, "Ptr", rc.Ptr)
    clientW := NumGet(rc, 8, "Int")
    clientH := NumGet(rc, 12, "Int")
    scale := A_ScreenDPI / 96.0
    if (clientW <= 0 || clientH <= 0) {
        clientW := Round(780 * scale)
        clientH := Round(520 * scale)
    }
    leftPx := Round(216 * scale)
    panelW := (clientW > leftPx) ? (clientW - leftPx) : Round(564 * scale)
    panelH := (clientH > 0) ? clientH : Round(520 * scale)
    DllCall("SetWindowPos", "Ptr", hPanel, "Ptr", 0, "Int", leftPx, "Int", 0, "Int", panelW, "Int", panelH, "UInt", 0x0010) ; HWND_TOP|SWP_NOACTIVATE
}

; ========================================================
; TAB 5: THÔNG TIN && BẢN QUYỀN (CHILD GUI ĐỘC LẬP)
; ========================================================
BuildTab5Panel() {
    global hSettingsGui, hAboutHeroBmp, TabScrollHwnds

    Tab5Panel := Gui("-Caption +0x40000000 +0x04000000 +Parent" . hSettingsGui), hPanel := Tab5Panel.Hwnd
    Tab5Panel.BackColor := "f2f2f2"
    Tab5Panel.SetFont("s9.5 Norm c222222", "Segoe UI")

    ; Hero Card nền xanh nhạt (#EEF5FC) với viền nhẹ & thanh nhấn xanh
    Tab5Panel.Add("Progress", "x12 y14 w536 h116 BackgroundD0E3F7 cD0E3F7 -Theme Disabled", "100")
    Tab5Panel.Add("Progress", "x13 y15 w534 h114 BackgroundEEF5FC cEEF5FC -Theme Disabled", "100")
    Tab5Panel.Add("Progress", "x13 y15 w4 h114 Background0067C0 c0067C0 -Theme Disabled", "100")

    if (!hAboutHeroBmp)
        hAboutHeroBmp := CreateAboutHeroIconBitmap(56, 0xEEF5FC)
    if (hAboutHeroBmp)
        ogcPictureHBITMAPhAboutHeroBmp := Tab5Panel.Add("Picture", "x32 y43", "HBITMAP:*" . hAboutHeroBmp)
    else
        AddSettingsIcon(32, 43, 56, 56, "image\unnamed.ico", 1, "Tab5Panel")

    Tab5Panel.SetFont("s15 Bold c004499", "Segoe UI")
    Tab5Panel.Add("Text", "x102 y24 w285 +BackgroundTrans", "GestureMouse")
    Tab5Panel.SetFont("s9.5 Norm c2C3E50", "Segoe UI")
    Tab5Panel.Add("Text", "x102 y52 w288 h34 +BackgroundTrans", L("About_Headline"))
    Tab5Panel.SetFont("s8.5 Norm c5A6B7C", "Segoe UI")
    Tab5Panel.Add("Text", "x102 y93 w288 +BackgroundTrans", L("About_HeroMeta"))

    Tab5Panel.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcButtonChr0x2764LAbout_Donate := Tab5Panel.Add("Button", "x400 y55 w130 h32", Chr(0x2764) . " " . L("About_Donate"))

    ; Dải 3 nút hành động nhanh
    Tab5Panel.SetFont("s9 Norm c222222", "Segoe UI")
    ogcButtonLTray_CheckUpdate := Tab5Panel.Add("Button", "x12 y142 w172 h30", L("Tray_CheckUpdate"))
    ogcButtonGitHubReleases := Tab5Panel.Add("Button", "x194 y142 w172 h30", "GitHub Releases")
    ogcButtonGitHubReleases.OnEvent("Click", OpenGitHubLink.Bind("Normal"))
    ogcButtonLAbout_ContactBtn := Tab5Panel.Add("Button", "x376 y142 w172 h30", L("About_ContactBtn"))

    Tab5Panel.Add("Text", "x12 y184 w536 h1 0x10")

    ; Đoạn giới thiệu ngắn gọn (bôi đen copy được, không thanh cuộn)
    Tab5Panel.SetFont("s9.5 Norm c333333", "Segoe UI")
    ogcLAbout_ShortDeschAboutDetailEdit := Tab5Panel.Add("Edit", "x12 y196 w536 h44 ReadOnly -E0x200 -VScroll -Tabstop", L("About_ShortDesc")), hAboutDetailEdit := ogcLAbout_ShortDeschAboutDetailEdit.hwnd
    DllCall("SendMessage", "Ptr", hAboutDetailEdit, "UInt", 0x00D3, "Ptr", 1, "Ptr", 0)

    Tab5Panel.Add("Text", "x12 y248 w536 h1 0x10")

    ; Bảng thông tin 2 cột (Tác giả, Giấy phép, Email, Mã nguồn)
    Tab5Panel.SetFont("s9 Norm c666666", "Segoe UI")
    Tab5Panel.Add("Text", "x12 y264 w108", L("About_LblAuthor"))
    Tab5Panel.SetFont("s9.5 Bold c222222", "Segoe UI")
    ogcLAbout_ValAuthorhAboutAuthorEdit := Tab5Panel.Add("Edit", "x124 y263 w424 h20 ReadOnly -E0x200 -VScroll -Tabstop", L("About_ValAuthor")), hAboutAuthorEdit := ogcLAbout_ValAuthorhAboutAuthorEdit.hwnd
    DllCall("SendMessage", "Ptr", hAboutAuthorEdit, "UInt", 0x00D3, "Ptr", 1, "Ptr", 0)

    Tab5Panel.SetFont("s9 Norm c666666", "Segoe UI")
    Tab5Panel.Add("Text", "x12 y292 w108", L("About_LblLicense"))
    Tab5Panel.SetFont("s9.5 Norm c333333", "Segoe UI")
    Tab5Panel.Add("Text", "x124 y292 w424 h20", L("About_ValLicense"))

    Tab5Panel.SetFont("s9 Norm c666666", "Segoe UI")
    Tab5Panel.Add("Text", "x12 y320 w108", L("About_LblEmail"))
    Tab5Panel.SetFont("s9.5 Norm c333333", "Segoe UI")
    ogcLinkahrefmailtonguyentrian87gmailcomnguyentrian87gmailcoma := Tab5Panel.Add("Link", "x124 y320 w424 h20", "<a href=`"mailto:nguyentrian87@gmail.com`">nguyentrian87@gmail.com</a>")
    ogcLinkahrefmailtonguyentrian87gmailcomnguyentrian87gmailcoma.OnEvent("Click", OnAboutLinkClick)

    Tab5Panel.SetFont("s9 Norm c666666", "Segoe UI")
    Tab5Panel.Add("Text", "x12 y348 w108", L("About_LblRepo"))
    Tab5Panel.SetFont("s9.5 Norm c333333", "Segoe UI")
    ogcLinkahrefhttpsgithubcomngtrianGestureMousehttpsgithubcomngtrianGestureMousea := Tab5Panel.Add("Link", "x124 y348 w424 h20", "<a href=`"https://github.com/ngtrian/GestureMouse`">https://github.com/ngtrian/GestureMouse</a>")
    ogcLinkahrefhttpsgithubcomngtrianGestureMousehttpsgithubcomngtrianGestureMousea.OnEvent("Click", OnAboutLinkClick)

    TabScrollHwnds[5] := hPanel ;  V1toV2: Invalid Index errors?, try 'TabScrollHwnds.Push(<val>)'
    Tab5Panel.Show("Hide x216 y0 w564 h520")
    ;Gui, Settings:Default ; V1toV2: removed, but applied
    V1toV2_LineFill := true ; remove me after inspection
}

; ========================================================
; TAB 1: CÀI ĐẶT CHUNG && HỆ THỐNG (CARD CUỘN DỌC)
; ========================================================
BuildTab1ScrollPanel(initAutoStart, hasPriv) {
    global
    BeginCardTab(1, "Tab1Scroll", L("Set_HeaderGeneral"), L("Set_SubGeneral"))

    ; Card 1: Cài đặt chung (Khởi động + Ngôn ngữ)
    c1 := BeginCard(1, "Tab1Scroll", "t1_gen", L("Set_GroupGeneral"), 1, "OnToggleT1Gen")
    y := c1.curY
    Tab1Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxAutoStart := Tab1Scroll.Add("Checkbox", "x28 y" . y . " w490 vAutoStart Checked" . initAutoStart, L("Set_AutoStart")), hChkAuto := ogcCheckboxAutoStart.hwnd
    ogcCheckboxAutoStart.OnEvent("Click", SaveSettings.Bind("Normal"))
    CardAddItem(c1, hChkAuto, y)
    c1.curY += 30

    y := c1.curY
    ogcLSet_LanguagehLangLbl := Tab1Scroll.Add("Text", "x28 y" . y . " w142", L("Set_Language")), hLangLbl := ogcLSet_LanguagehLangLbl.hwnd
    CardAddItem(c1, hLangLbl, y)
    chkVI := (CurrentLang = "vi") ? 1 : 0
    chkEN := (CurrentLang = "en") ? 1 : 0
    hFlagVn := AddSettingsIcon(176, y + 1, 16, 16, "image\flag_vn.ico", 312, "Tab1Scroll")
    ogcRadioLangVI := Tab1Scroll.Add("Radio", "x198 y" . y . " w105 vLangVI Group Checked" . chkVI, "Tiếng Việt"), hRadVi := ogcRadioLangVI.hwnd
    ogcRadioLangVI.OnEvent("Click", OnLangRadio.Bind("Normal"))
    hFlagEn := AddSettingsIcon(316, y + 1, 16, 16, "image\flag_en.ico", 313, "Tab1Scroll")
    ogcRadioLangEN := Tab1Scroll.Add("Radio", "x338 y" . y . " w90 vLangEN Checked" . chkEN, "English"), hRadEn := ogcRadioLangEN.hwnd
    ogcRadioLangEN.OnEvent("Click", OnLangRadio.Bind("Normal"))
    CardAddItem(c1, hFlagVn, y + 1)
    CardAddItem(c1, hRadVi, y)
    CardAddItem(c1, hFlagEn, y + 1)
    CardAddItem(c1, hRadEn, y)
    c1.curY += 24
    EndCard(c1, 8)

    ; Card 2: Move & Resize Windows
    cMR := BeginCard(1, "Tab1Scroll", "t1_moveresize", L("Set_GroupMoveResize"), 1, "OnToggleT1MoveResize")
    y := cMR.curY
    Tab1Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxMoveResizeEnableChk := Tab1Scroll.Add("Checkbox", "x28 y" . (y + 2) . " w310 vMoveResizeEnableChk Checked" . MoveResizeEnabled, L("Set_EnableMoveResize")), hChkMR := ogcCheckboxMoveResizeEnableChk.hwnd
    ogcCheckboxMoveResizeEnableChk.OnEvent("Click", OnMoveResizeSettingsChanged.Bind("Normal"))
    Tab1Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcLSet_ExcludedAppsBtnhBtnMRExcl := Tab1Scroll.Add("Button", "x344 y" . y . " w174 h26", L("Set_ExcludedAppsBtn")), hBtnMRExcl := ogcLSet_ExcludedAppsBtnhBtnMRExcl.hwnd
    CardAddItem(cMR, hChkMR, y + 2)
    CardAddItem(cMR, hBtnMRExcl, y)
    cMR.curY += 32

    y := cMR.curY
    Tab1Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcLSet_MoveResizeModhMRModLbl := Tab1Scroll.Add("Text", "x28 y" . y . " w130", L("Set_MoveResizeMod")), hMRModLbl := ogcLSet_MoveResizeModhMRModLbl.hwnd
    chkMRAlt := (MoveResizeModifier != "Win") ? 1 : 0
    chkMRWin := (MoveResizeModifier = "Win") ? 1 : 0
    ogcRadioMoveResizeModAlt := Tab1Scroll.Add("Radio", "x164 y" . y . " w110 vMoveResizeModAlt Group Checked" . chkMRAlt, L("Set_MoveResizeAlt")), hRadMRAlt := ogcRadioMoveResizeModAlt.hwnd
    ogcRadioMoveResizeModAlt.OnEvent("Click", OnMoveResizeSettingsChanged.Bind("Normal"))
    ogcRadioMoveResizeModWin := Tab1Scroll.Add("Radio", "x284 y" . y . " w140 vMoveResizeModWin Checked" . chkMRWin, L("Set_MoveResizeWin")), hRadMRWin := ogcRadioMoveResizeModWin.hwnd
    ogcRadioMoveResizeModWin.OnEvent("Click", OnMoveResizeSettingsChanged.Bind("Normal"))
    CardAddItem(cMR, hMRModLbl, y)
    CardAddItem(cMR, hRadMRAlt, y)
    CardAddItem(cMR, hRadMRWin, y)
    cMR.curY += 26

    y := cMR.curY
    ogcCheckboxMoveResizeGameModeChk := Tab1Scroll.Add("Checkbox", "x28 y" . y . " w490 vMoveResizeGameModeChk Checked" . MoveResizeDisableGameMode, L("Set_MoveResizeGameMode")), hChkMRGame := ogcCheckboxMoveResizeGameModeChk.hwnd
    ogcCheckboxMoveResizeGameModeChk.OnEvent("Click", OnMoveResizeSettingsChanged.Bind("Normal"))
    CardAddItem(cMR, hChkMRGame, y)
    cMR.curY += 26

    y := cMR.curY
    ogcCheckboxMoveResizeOSDChk := Tab1Scroll.Add("Checkbox", "x28 y" . y . " w490 vMoveResizeOSDChk Checked" . MoveResizeShowOSD, L("Set_MoveResizeOSD")), hChkMROSD := ogcCheckboxMoveResizeOSDChk.hwnd
    ogcCheckboxMoveResizeOSDChk.OnEvent("Click", OnMoveResizeSettingsChanged.Bind("Normal"))
    CardAddItem(cMR, hChkMROSD, y)
    cMR.curY += 24
    EndCard(cMR, 8)

    ; Card 2: Đặc quyền hệ thống (UIPI & UIAccess)
    c2 := BeginCard(1, "Tab1Scroll", "t1_priv", L("Set_Privilege"), 1, "OnToggleT1Priv")
    y := c2.curY
    if (hasPriv = "Admin") {
        Tab1Scroll.SetFont("s9.5 Bold c007A00", "Segoe UI")
        ogcLSet_PrivAdminhPrivTitle := Tab1Scroll.Add("Text", "x28 y" . y . " w490", "✔ " . L("Set_PrivAdmin")), hPrivTitle := ogcLSet_PrivAdminhPrivTitle.hwnd
        Tab1Scroll.SetFont("s8.5 Norm c555555", "Segoe UI")
        ogcLSet_PrivSubAdminhPrivSub := Tab1Scroll.Add("Text", "x28 y" . (y + 21) . " w490", L("Set_PrivSubAdmin")), hPrivSub := ogcLSet_PrivSubAdminhPrivSub.hwnd
        CardAddItem(c2, hPrivTitle, y)
        CardAddItem(c2, hPrivSub, y + 21)
    } else if (hasPriv = "UIAccess") {
        Tab1Scroll.SetFont("s9.5 Bold c0078D7", "Segoe UI")
        ogcLSet_PrivUIAhPrivTitle := Tab1Scroll.Add("Text", "x28 y" . y . " w490", "✔ " . L("Set_PrivUIA")), hPrivTitle := ogcLSet_PrivUIAhPrivTitle.hwnd
        Tab1Scroll.SetFont("s8.5 Norm c555555", "Segoe UI")
        ogcLSet_PrivSubUIAhPrivSub := Tab1Scroll.Add("Text", "x28 y" . (y + 21) . " w490", L("Set_PrivSubUIA")), hPrivSub := ogcLSet_PrivSubUIAhPrivSub.hwnd
        CardAddItem(c2, hPrivTitle, y)
        CardAddItem(c2, hPrivSub, y + 21)
    } else {
        Tab1Scroll.SetFont("s9.5 Bold cC0392B", "Segoe UI")
        ogcLSet_PrivStandardhPrivTitle := Tab1Scroll.Add("Text", "x28 y" . y . " w328", "⚠ " . L("Set_PrivStandard")), hPrivTitle := ogcLSet_PrivStandardhPrivTitle.hwnd
        Tab1Scroll.SetFont("s8.5 Norm c555555", "Segoe UI")
        ogcLSet_PrivSubStandardhPrivSub := Tab1Scroll.Add("Text", "x28 y" . (y + 21) . " w328", L("Set_PrivSubStandard")), hPrivSub := ogcLSet_PrivSubStandardhPrivSub.hwnd
        Tab1Scroll.SetFont("s9 Norm c222222", "Segoe UI")
        ogcLSet_RunAdminBtnhPrivBtn := Tab1Scroll.Add("Button", "x364 y" . y . " w156 h30", L("Set_RunAdminBtn")), hPrivBtn := ogcLSet_RunAdminBtnhPrivBtn.hwnd
        CardAddItem(c2, hPrivTitle, y)
        CardAddItem(c2, hPrivSub, y + 21)
        CardAddItem(c2, hPrivBtn, y)
    }
    c2.curY += 44
    y := c2.curY
    Tab1Scroll.SetFont("s8.5 Norm c666666", "Segoe UI")
    ogcLSet_PrivHelphPrivHelp := Tab1Scroll.Add("Text", "x28 y" . y . " w490 h46", L("Set_PrivHelp")), hPrivHelp := ogcLSet_PrivHelphPrivHelp.hwnd
    CardAddItem(c2, hPrivHelp, y)
    c2.curY += 46
    EndCard(c2, 8)

    ; Card 3: Lưu ý nhanh
    c3 := BeginCard(1, "Tab1Scroll", "t1_tips", L("Set_GroupTips"), 1, "OnToggleT1Tips")
    y := c3.curY
    Tab1Scroll.SetFont("s8.5 Norm c444444", "Segoe UI")
    ogcLSet_QuickTipshTipsTxt := Tab1Scroll.Add("Text", "x28 y" . y . " w490 h72", L("Set_QuickTips")), hTipsTxt := ogcLSet_QuickTipshTipsTxt.hwnd
    CardAddItem(c3, hTipsTxt, y)
    c3.curY += 72
    EndCard(c3, 8)

    Tab1Scroll.Show("Hide x216 y0 w564 h520")
    LayoutCardTab(1, true)
}

; ========================================================
; TAB 2: CUỘN && CỬ CHỈ CHUỘT (CARD CUỘN DỌC)
; ========================================================
BuildTab2ScrollPanel(chkS1, chkS2) {
    global
    BeginCardTab(2, "Tab2Scroll", L("Set_HeaderScrollGesture"), L("Set_SubScrollGesture"))

    ; Card 1: Bật/tắt, Ứng dụng loại trừ & Phương pháp cuộn
    c1 := BeginCard(2, "Tab2Scroll", "t2_gesture", L("Set_GroupGesture"), 1, "OnToggleT2Gesture")
    y := c1.curY
    Tab2Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxGestureEnabled := Tab2Scroll.Add("Checkbox", "x28 y" . (y + 2) . " w294 vGestureEnabled Checked" . GestureScrollEnabled, L("Set_EnableGesture")), hChkGest := ogcCheckboxGestureEnabled.hwnd
    ogcCheckboxGestureEnabled.OnEvent("Click", OnToggleGestureCheckbox.Bind("Normal"))
    Tab2Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcLSet_ExcludedAppsBtnhBtnExcl := Tab2Scroll.Add("Button", "x330 y" . y . " w190 h26", L("Set_ExcludedAppsBtn")), hBtnExcl := ogcLSet_ExcludedAppsBtnhBtnExcl.hwnd
    CardAddItem(c1, hChkGest, y + 2)
    CardAddItem(c1, hBtnExcl, y)
    c1.curY += 34

    y := c1.curY
    Tab2Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcRadioScrollStyle1 := Tab2Scroll.Add("Radio", "x28 y" . y . " w492 vScrollStyle1 Group Checked" . chkS1, L("Set_ScrollStyle1")), hRadS1 := ogcRadioScrollStyle1.hwnd
    ogcRadioScrollStyle1.OnEvent("Click", SaveSettings.Bind("Normal"))
    CardAddItem(c1, hRadS1, y)
    c1.curY += 22
    y := c1.curY
    ogcRadioScrollStyle2 := Tab2Scroll.Add("Radio", "x28 y" . y . " w492 vScrollStyle2 Checked" . chkS2, L("Set_ScrollStyle2")), hRadS2 := ogcRadioScrollStyle2.hwnd
    ogcRadioScrollStyle2.OnEvent("Click", SaveSettings.Bind("Normal"))
    CardAddItem(c1, hRadS2, y)
    c1.curY += 24
    EndCard(c1, 8)

    ; Card 2: Thao tác chuột & Cử chỉ trình duyệt
    c2 := BeginCard(2, "Tab2Scroll", "t2_actions", L("Set_GroupMouseActions"), 1, "OnToggleT2Actions")
    AddMouseActionRow(c2, "image\scroll_manual.ico", 314, "Set_ManualScroll", "Set_ManualScrollBtn")
    AddMouseActionRow(c2, "image\scroll_auto.ico",   315, "Set_AutoScroll",   "Set_AutoScrollBtn")
    AddMouseActionRow(c2, "image\scroll_page.ico",   316, "Set_PgScroll",     "Set_PgScrollBtn")
    AddMouseActionRow(c2, "image\mouse_volume.ico",  317, "Set_MouseVolume",  "Set_MouseVolumeBtn")

    c2.curY += 4
    y := c2.curY
    Tab2Scroll.SetFont("s9 Bold c004499", "Segoe UI")
    ogcLSet_BrowserGesturesTitlehBrTitle := Tab2Scroll.Add("Text", "x28 y" . y . " w492", L("Set_BrowserGesturesTitle")), hBrTitle := ogcLSet_BrowserGesturesTitlehBrTitle.hwnd
    CardAddItem(c2, hBrTitle, y)
    c2.curY += 24

    AddBrowserGestureRow(c2, GestureBadgeBitmaps["L"],  "Set_Back",     "Set_TipGestureL",  GestureBadgeBitmaps["R"],  "Set_Forward", "Set_TipGestureR")
    AddBrowserGestureRow(c2, GestureBadgeBitmaps["LU"], "Set_PrevTab",  "Set_TipGestureLU", GestureBadgeBitmaps["LD"], "Set_NextTab", "Set_TipGestureLD")
    AddBrowserGestureRow(c2, GestureBadgeBitmaps["RU"], "Set_CloseTab", "Set_TipGestureRU", GestureBadgeBitmaps["RD"], "Set_Refresh", "Set_TipGestureRD")
    EndCard(c2, 8)

    Tab2Scroll.Show("Hide x216 y0 w564 h520")
    LayoutCardTab(2, true)
}

; ========================================================
; TAB 3: KHÓA BÀN PHÍM && CHUỘT (CARD CUỘN DỌC)
; ========================================================
BuildTab3ScrollPanel(idleMinutesList, selIdleIdx, initPreventScreenOff, initPreventSleep) {
    global

    BeginCardTab(3, "Tab3Scroll", L("Set_HeaderLock"), L("Set_SubLock"), 346)
    Tab3Scroll.SetFont("s8.5 Bold c004499", "Segoe UI")
    ogcLLock_CenterBtnTwoLinehBtnLockCenterHeader := Tab3Scroll.Add("Button", "x368 y6 w168 h34 +0x2000", L("Lock_CenterBtnTwoLine")), hBtnLockCenterHeader := ogcLLock_CenterBtnTwoLinehBtnLockCenterHeader.hwnd
    ogcLLock_CenterBtnTwoLinehBtnLockCenterHeader.OnEvent("Click", ActionOpenLockCenter.Bind("Normal"))
    SettingsTooltips[hBtnLockCenterHeader] := L("Lock_CenterBtnTip") ;  V1toV2: Invalid Index errors?, try 'SettingsTooltips.Push(<val>)'

    ; Card 1: Thiết lập khóa thiết bị
    c1 := BeginCard(3, "Tab3Scroll", "t3_target", L("Lock_Card1Title"), 1, "OnToggleT3Target")
    y := c1.curY
    Tab3Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcA_WinDirSystem32ddoresdllhPicKB := Tab3Scroll.Add("Picture", "x28 y" . y . " w22 h22 Icon28", A_WinDir . "\System32\ddores.dll"), hPicKB := ogcA_WinDirSystem32ddoresdllhPicKB.hwnd
    ogcCheckboxlockKeyboardEnabled := Tab3Scroll.Add("Checkbox", "x54 y" . (y + 1) . " w116 h22 vlockKeyboardEnabled Checked" . lockKeyboardEnabled, L("Lock_TargetKB")), hChkKB := ogcCheckboxlockKeyboardEnabled.hwnd
    ogcCheckboxlockKeyboardEnabled.OnEvent("Click", SaveSettings.Bind("Normal"))
    ogcA_WinDirSystem32ddoresdllhPicMs := Tab3Scroll.Add("Picture", "x176 y" . y . " w22 h22 Icon32", A_WinDir . "\System32\ddores.dll"), hPicMs := ogcA_WinDirSystem32ddoresdllhPicMs.hwnd
    ogcCheckboxmouseLockEnabled := Tab3Scroll.Add("Checkbox", "x202 y" . (y + 1) . " w96 h22 vmouseLockEnabled Checked" . mouseLockEnabled, L("Lock_TargetMouse")), hChkMs := ogcCheckboxmouseLockEnabled.hwnd
    ogcCheckboxmouseLockEnabled.OnEvent("Click", SaveSettings.Bind("Normal"))
    Tab3Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcLLock_WhitelistBtnhBtnWL := Tab3Scroll.Add("Button", "x304 y" . y . " w216 h26", L("Lock_WhitelistBtn")), hBtnWL := ogcLLock_WhitelistBtnhBtnWL.hwnd
    ogcLLock_WhitelistBtnhBtnWL.OnEvent("Click", OpenWhitelistGui.Bind("Normal"))
    CardAddItem(c1, hPicKB, y)
    CardAddItem(c1, hChkKB, y + 1)
    CardAddItem(c1, hPicMs, y)
    CardAddItem(c1, hChkMs, y + 1)
    CardAddItem(c1, hBtnWL, y)
    c1.curY += 32

    y := c1.curY
    Tab3Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    if (LockTabIcons["idle"]) {
        ogcHICONLockTabIconsidlehPicIdle := Tab3Scroll.Add("Picture", "x28 y" . (y + 2) . " w20 h20", "HICON:*" . LockTabIcons["idle"]), hPicIdle := ogcHICONLockTabIconsidlehPicIdle.hwnd
        CardAddItem(c1, hPicIdle, y + 2)
    }
    ogcCheckboxautoLockIdleEnabled := Tab3Scroll.Add("Checkbox", "x54 y" . (y + 3) . " w244 vautoLockIdleEnabled Checked" . autoLockIdleEnabled, L("Lock_AutoIdleCheck")), hChkIdle := ogcCheckboxautoLockIdleEnabled.hwnd
    ogcCheckboxautoLockIdleEnabled.OnEvent("Click", OnToggleIdleCheck.Bind("Normal"))
    Tab3Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcDropDownListautoLockIdleMinutesChoice := Tab3Scroll.Add("DropDownList", "x304 y" . y . " w216 vautoLockIdleMinutesChoice Choose" . selIdleIdx, StrSplit(idleMinutesList, "|")) ; V1toV2: Ensure DropDownList has correct choose value
    hDdlIdle := ogcDropDownListautoLockIdleMinutesChoice.hwnd
    ogcDropDownListautoLockIdleMinutesChoice.OnEvent("Change", SaveSettings.Bind("Normal"))
    CardAddItem(c1, hChkIdle, y + 3)
    CardAddItem(c1, hDdlIdle, y)
    c1.curY += 28
    EndCard(c1, 8)

    ; Card 2: Hành vi khi đang khóa
    c2 := BeginCard(3, "Tab3Scroll", "t3_behavior", L("Lock_Card2BehaviorTitle"), 1, "OnToggleT3Behavior")
    y := c2.curY
    Tab3Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxpreventScreenOff := Tab3Scroll.Add("Checkbox", "x28 y" . y . " w240 h22 vpreventScreenOff Checked" . initPreventScreenOff, L("Lock_PreventScreenOff")), hChkScrOff := ogcCheckboxpreventScreenOff.hwnd
    ogcCheckboxpreventScreenOff.OnEvent("Click", SaveSettings.Bind("Normal"))
    Tab3Scroll.SetFont("s8.5 Norm c666666", "Segoe UI")
    ogcLLock_PowerScopeHinthPwrHint := Tab3Scroll.Add("Text", "x276 y" . (y + 3) . " w244 h18 +Right", L("Lock_PowerScopeHint")), hPwrHint := ogcLLock_PowerScopeHinthPwrHint.hwnd
    CardAddItem(c2, hChkScrOff, y)
    CardAddItem(c2, hPwrHint,   y + 3)
    c2.curY += 28

    y := c2.curY
    Tab3Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxpreventSleep := Tab3Scroll.Add("Checkbox", "x28 y" . y . " w132 h22 vpreventSleep Checked" . initPreventSleep, L("Lock_PreventSleep")), hChkSleep := ogcCheckboxpreventSleep.hwnd
    ogcCheckboxpreventSleep.OnEvent("Click", OnTogglePreventSleep.Bind("Normal"))
    ogcCheckboxpreventSleepUnlimited := Tab3Scroll.Add("Checkbox", "x164 y" . y . " w120 h22 vpreventSleepUnlimited Checked" . preventSleepUnlimited, L("Lock_PreventSleepUnlimited")), hChkSleepUnlim := ogcCheckboxpreventSleepUnlimited.hwnd
    ogcCheckboxpreventSleepUnlimited.OnEvent("Click", OnTogglePreventSleep.Bind("Normal"))
    ogcEditpreventSleepHours := Tab3Scroll.Add("Edit", "x288 y" . y . " w44 h22 Number Right vpreventSleepHours"), hEdtSleepHrs := ogcEditpreventSleepHours.hwnd
    ogcEditpreventSleepHours.OnEvent("Change", OnChangePreventSleepTime.Bind("Normal"))
    ogcUpDownUdSleepHrs := Tab3Scroll.Add("UpDown", "Range0-24 vUdSleepHrs", preventSleepHours), hUdSleepHrs := ogcUpDownUdSleepHrs.hwnd
    ogcTextTxtSleepHrs := Tab3Scroll.Add("Text", "x336 y" . (y + 3) . " w34 h18 vTxtSleepHrs", L("Lock_HoursUnit")), hTxtSleepHrs := ogcTextTxtSleepHrs.hwnd
    ogcEditpreventSleepMinutes := Tab3Scroll.Add("Edit", "x374 y" . y . " w44 h22 Number Right vpreventSleepMinutes"), hEdtSleepMins := ogcEditpreventSleepMinutes.hwnd
    ogcEditpreventSleepMinutes.OnEvent("Change", OnChangePreventSleepTime.Bind("Normal"))
    ogcUpDownUdSleepMins := Tab3Scroll.Add("UpDown", "Range0-59 vUdSleepMins", preventSleepMinutes), hUdSleepMins := ogcUpDownUdSleepMins.hwnd
    ogcTextTxtSleepMins := Tab3Scroll.Add("Text", "x422 y" . (y + 3) . " w48 h18 vTxtSleepMins", L("Lock_MinutesUnit")), hTxtSleepMins := ogcTextTxtSleepMins.hwnd
    CardAddItem(c2, hChkSleep,      y)
    CardAddItem(c2, hChkSleepUnlim, y)
    CardAddItem(c2, hEdtSleepHrs,   y)
    CardAddItem(c2, hUdSleepHrs,    y)
    CardAddItem(c2, hTxtSleepHrs,   y + 3)
    CardAddItem(c2, hEdtSleepMins,  y)
    CardAddItem(c2, hUdSleepMins,   y)
    CardAddItem(c2, hTxtSleepMins,  y + 3)
    c2.curY += 28

    y := c2.curY
    Tab3Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    if (LockTabIcons["toast"]) {
        ogcHICONLockTabIconstoasthPicToast := Tab3Scroll.Add("Picture", "x28 y" . y . " w20 h20", "HICON:*" . LockTabIcons["toast"]), hPicToast := ogcHICONLockTabIconstoasthPicToast.hwnd
        CardAddItem(c2, hPicToast, y)
    }
    ogcCheckboxalwaysShowLockToast := Tab3Scroll.Add("Checkbox", "x54 y" . y . " w466 h22 valwaysShowLockToast Checked" . alwaysShowLockToast, L("Lock_AlwaysShowToast")), hChkToast := ogcCheckboxalwaysShowLockToast.hwnd
    ogcCheckboxalwaysShowLockToast.OnEvent("Click", SaveSettings.Bind("Normal"))
    CardAddItem(c2, hChkToast, y)
    c2.curY += 26
    EndCard(c2, 8)

    ; Card 3: Bảo mật & Mở khóa
    c3 := BeginCard(3, "Tab3Scroll", "t3_auth", L("Lock_Card2Title"), 1, "OnToggleT3Auth")
    chkCustomMode := windowsLogonOnly ? 0 : 1
    chkWinOnlyMode := windowsLogonOnly ? 1 : 0
    y := c3.curY
    Tab3Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    if (LockTabIcons["key"]) {
        ogcHICONLockTabIconskeyhPicKey := Tab3Scroll.Add("Picture", "x28 y" . y . " w20 h20", "HICON:*" . LockTabIcons["key"]), hPicKey := ogcHICONLockTabIconskeyhPicKey.hwnd
        CardAddItem(c3, hPicKey, y)
    }
    ogcRadioUnlockModeCustom := Tab3Scroll.Add("Radio", "x54 y" . y . " w466 h22 vUnlockModeCustom Checked" . chkCustomMode, L("Lock_ModeCustom")), hRadCustom := ogcRadioUnlockModeCustom.hwnd
    ogcRadioUnlockModeCustom.OnEvent("Click", OnSelectUnlockModeCustom.Bind("Normal"))
    CardAddItem(c3, hRadCustom, y)
    c3.curY += 29

    y := c3.curY
    ogcTextLockKeyPromptLbl := Tab3Scroll.Add("Text", "x44 y" . (y + 3) . " w92 vLockKeyPromptLbl", L("Lock_KeyPrompt")), hLblKeyPrm := ogcTextLockKeyPromptLbl.hwnd
    Tab3Scroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcEditUnlockCodeDisplay := Tab3Scroll.Add("Edit", "x140 y" . y . " w182 h24 vUnlockCodeDisplay ReadOnly Password", UNLOCK_KEYWORD), hEdtCode := ogcEditUnlockCodeDisplay.hwnd
    ogcButtonBtnToggleReveal := Tab3Scroll.Add("Button", "x328 y" . (y - 1) . " w34 h26 +0x0040 vBtnToggleReveal"), hBtnToggleReveal := ogcButtonBtnToggleReveal.hwnd
    ogcButtonBtnToggleReveal.OnEvent("Click", ToggleRevealCode.Bind("Normal"))
    if (LockTabIcons["eye_show"]) {
        DllCall("SendMessage", "Ptr", hBtnToggleReveal, "UInt", 0x00F7, "Ptr", 1, "Ptr", LockTabIcons["eye_show"])
        SettingsTooltips[hBtnToggleReveal] := L("Lock_RevealShowTip") ;  V1toV2: Invalid Index errors?, try 'SettingsTooltips.Push(<val>)'
    }
    ogcButtonBtnChangeCode := Tab3Scroll.Add("Button", "x368 y" . (y - 1) . " w152 h26 vBtnChangeCode", L("Lock_ChangeCodeBtn")), hBtnChgCode := ogcButtonBtnChangeCode.hwnd
    ogcButtonBtnChangeCode.OnEvent("Click", OpenChangeCodeGui.Bind("Normal"))
    CardAddItem(c3, hLblKeyPrm,       y + 3)
    CardAddItem(c3, hEdtCode,         y)
    CardAddItem(c3, hBtnToggleReveal, y - 1)
    CardAddItem(c3, hBtnChgCode,      y - 1)
    c3.curY += 32

    y := c3.curY
    Tab3Scroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxrequireCodeForTimerEdit := Tab3Scroll.Add("Checkbox", "x44 y" . y . " w476 h22 vrequireCodeForTimerEdit Checked" . requireCodeForTimerEdit, L("Lock_ReqTimerEditCode")), hChkReqCode := ogcCheckboxrequireCodeForTimerEdit.hwnd
    ogcCheckboxrequireCodeForTimerEdit.OnEvent("Click", SaveSettings.Bind("Normal"))
    CardAddItem(c3, hChkReqCode, y)
    c3.curY += 30

    y := c3.curY
    if (LockTabIcons["winlock"]) {
        ogcHICONLockTabIconswinlockhPicWin := Tab3Scroll.Add("Picture", "x28 y" . y . " w20 h20", "HICON:*" . LockTabIcons["winlock"]), hPicWin := ogcHICONLockTabIconswinlockhPicWin.hwnd
        CardAddItem(c3, hPicWin, y)
    }
    ogcRadioUnlockModeWinOnly := Tab3Scroll.Add("Radio", "x54 y" . y . " w466 h22 vUnlockModeWinOnly Checked" . chkWinOnlyMode, L("Lock_ModeWinOnly")), hRadWin := ogcRadioUnlockModeWinOnly.hwnd
    ogcRadioUnlockModeWinOnly.OnEvent("Click", OnSelectUnlockModeWinOnly.Bind("Normal"))
    CardAddItem(c3, hRadWin, y)
    c3.curY += 26
    EndCard(c3, 8)

    Tab3Scroll.Show("Hide x216 y0 w564 h520")
    LayoutCardTab(3, true)
}

; ========================================================
; TAB 4: PHÍM TẮT && TIỆN ÍCH (CARD CUỘN DỌC)
; ========================================================
BuildShortcutsScrollPanel(aboutIcon) {
    global
    hShortcutsScroll := BeginCardTab(4, "ShortcutsScroll", L("Set_HeaderShortcuts"), L("Set_SubShortcuts"))

    ; CARD 1: PHÍM TẮT HỆ THỐNG (MẶC ĐỊNH MỞ)
    sysCard := BeginCard(4, "ShortcutsScroll", "sys", L("Set_GroupSystemHotkeys"), 1, "OnToggleSysExpand")
    CardAddShortcutRow(sysCard, "Icon28",  A_WinDir . "\System32\ddores.dll",  "Set_LockCenter", "Ctrl + Alt + L",     "ActionOpenLockCenter")
    CardAddShortcutRow(sysCard, "Icon261", A_WinDir . "\System32\shell32.dll", "Set_PastePlain", "Ctrl + Shift + V",   "ActionPastePlain")
    CardAddDescText(sysCard, L("Set_PastePlainDesc"), 58, 18, 4)
    CardAddShortcutRow(sysCard, "Icon3",   A_WinDir . "\System32\SndVol.exe",  "Set_Mute",       "Ctrl + Shift + M",   "ActionMute")
    CardAddShortcutRow(sysCard, "Icon2",   A_WinDir . "\System32\SndVol.exe",  "Set_Volume",     L("Set_VolUpBtn"),    "ActionVolUp",     L("Set_VolDownBtn"), "ActionVolDown")
    CardAddShortcutRow(sysCard, "Icon26",  A_WinDir . "\System32\shell32.dll", "Set_Brightness", L("Set_BrightDownBtn"), "ActionBrightDown", L("Set_BrightUpBtn"), "ActionBrightUp")
    CardAddDescText(sysCard, L("Set_ShortcutsTip"), 28, 18, 2)
    EndCard(sysCard, 8)

    ; CARD 2: MICROPHONE (MẶC ĐỊNH THU GỌN, CHECKBOX TRÊN HEADER)
    micCard := BeginCard(4, "ShortcutsScroll", "mic", L("Set_GroupMic"), 0, "OnToggleMicExpand", "MicMuteEnabled", "OnToggleMicMuteEnabled", MicMuteEnabled)
    CardAddSubHeader(micCard, L("Mic_SecHotkeys"), 0)

    y := micCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcLMic_ToggleHkLblhMicToggleLbl := ShortcutsScroll.Add("Text", "x32 y" . y . " w210 h20 Hidden", L("Mic_ToggleHkLbl")), hMicToggleLbl := ogcLMic_ToggleHkLblhMicToggleLbl.hwnd
    micHkDisplay := (IsSet(FormatMicHotkeyText) && FormatMicHotkeyText is Func) ? FormatMicHotkeyText(MicMuteHotkey) : "Win + Alt + M"
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcButtonMicHotkeyBtn := ShortcutsScroll.Add("Button", "x248 y" . (y - 3) . " w272 h26 vMicHotkeyBtn Hidden", micHkDisplay), hMicToggleBtn := ogcButtonMicHotkeyBtn.hwnd
    ogcButtonMicHotkeyBtn.OnEvent("Click", OnChangeMicToggleHotkey.Bind("Normal"))
    CardAddItem(micCard, hMicToggleLbl, y)
    CardAddItem(micCard, hMicToggleBtn, y - 3)
    micCard.curY += 30

    y := micCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcLMic_PttHkLblhMicPttLbl := ShortcutsScroll.Add("Text", "x32 y" . y . " w210 h20 Hidden", L("Mic_PttHkLbl")), hMicPttLbl := ogcLMic_PttHkLblhMicPttLbl.hwnd
    pttHkDisplay := (IsSet(FormatMicHotkeyText) && FormatMicHotkeyText is Func) ? FormatMicHotkeyText(MicPttHotkey) : "Right Ctrl"
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcButtonMicPttHotkeyBtn := ShortcutsScroll.Add("Button", "x248 y" . (y - 3) . " w272 h26 vMicPttHotkeyBtn Hidden", pttHkDisplay), hMicPttBtn := ogcButtonMicPttHotkeyBtn.hwnd
    ogcButtonMicPttHotkeyBtn.OnEvent("Click", OnChangeMicPttHotkey.Bind("Normal"))
    CardAddItem(micCard, hMicPttLbl, y)
    CardAddItem(micCard, hMicPttBtn, y - 3)
    micCard.curY += 29

    y := micCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxMicPttInvert := ShortcutsScroll.Add("Checkbox", "x32 y" . y . " w496 h22 vMicPttInvert Checked" . MicPttInvert . " Hidden", L("Mic_PttInvertChk")), hMicPttInv := ogcCheckboxMicPttInvert.hwnd
    ogcCheckboxMicPttInvert.OnEvent("Click", OnSaveMicSettings.Bind("Normal"))
    CardAddItem(micCard, hMicPttInv, y)
    micCard.curY += 22
    CardAddDescText(micCard, L("Mic_PttInvertDesc"), 52, 18, 4)

    y := micCard.curY
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcLMic_DelayLblhMicDelayLbl := ShortcutsScroll.Add("Text", "x32 y" . (y + 3) . " w218 h18 Hidden", L("Mic_DelayLbl")), hMicDelayLbl := ogcLMic_DelayLblhMicDelayLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcEditMicReleaseDelayInput := ShortcutsScroll.Add("Edit", "x254 y" . y . " w72 h22 Number vMicReleaseDelayInput Hidden", MicMuteReleaseDelay), hMicDelayEdit := ogcEditMicReleaseDelayInput.hwnd
    ogcEditMicReleaseDelayInput.OnEvent("Change", OnChangeMicDelay.Bind("Normal"))
    ogcMicReleaseDelayUpDown := ShortcutsScroll.Add("UpDown", "Range0-2000 vMicReleaseDelayUpDown Hidden", MicMuteReleaseDelay), hMicDelayUD := ogcMicReleaseDelayUpDown.hwnd
    ShortcutsScroll.SetFont("s8.5 Norm c666666", "Segoe UI")
    ogc02000mshMicDelayUnit := ShortcutsScroll.Add("Text", "x334 y" . (y + 3) . " w120 h18 Hidden", "(0 - 2000 ms)"), hMicDelayUnit := ogc02000mshMicDelayUnit.hwnd
    CardAddItem(micCard, hMicDelayLbl,  y + 3)
    CardAddItem(micCard, hMicDelayEdit, y)
    CardAddItem(micCard, hMicDelayUD,   y)
    CardAddItem(micCard, hMicDelayUnit, y + 3)
    micCard.curY += 28

    CardAddSubHeader(micCard, L("Mic_SecDevice"), 6)

    y := micCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcDropDownListMicDeviceChoice := ShortcutsScroll.Add("DropDownList", "x32 y" . y . " w454 AltSubmit vMicDeviceChoice Hidden", [L("Mic_DevAll")]), hMicDevDDL := ogcDropDownListMicDeviceChoice.hwnd
    ogcDropDownListMicDeviceChoice.OnEvent("Change", OnSelectMicDevice.Bind("Normal"))
    ogcButtonMicRefreshDevBtn := ShortcutsScroll.Add("Button", "x492 y" . (y - 1) . " w28 h24 vMicRefreshDevBtn Hidden", "↻"), hMicDevRefresh := ogcButtonMicRefreshDevBtn.hwnd
    ogcButtonMicRefreshDevBtn.OnEvent("Click", OnRefreshMicDevices.Bind("Normal"))
    CardAddItem(micCard, hMicDevDDL,     y)
    CardAddItem(micCard, hMicDevRefresh, y - 1)
    micCard.curY += 26
    CardAddDescText(micCard, L("Mic_AllDevicesDesc"), 32, 18, 4)

    CardAddSubHeader(micCard, L("Mic_SecOsd"), 6)

    y := micCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxMicMuteBadgeEnabled := ShortcutsScroll.Add("Checkbox", "x32 y" . y . " w496 h22 vMicMuteBadgeEnabled Checked" . MicMuteBadgeEnabled . " Hidden", L("Mic_BadgeChk")), hMicBadgeChk := ogcCheckboxMicMuteBadgeEnabled.hwnd
    ogcCheckboxMicMuteBadgeEnabled.OnEvent("Click", OnToggleMicBadge.Bind("Normal"))
    CardAddItem(micCard, hMicBadgeChk, y)
    micCard.curY += 24

    y := micCard.curY
    ogcCheckboxMicOsdEnabled := ShortcutsScroll.Add("Checkbox", "x32 y" . y . " w496 h22 vMicOsdEnabled Checked" . MicMuteOsdEnabled . " Hidden", L("Mic_OsdChk")), hMicOsdChk := ogcCheckboxMicOsdEnabled.hwnd
    ogcCheckboxMicOsdEnabled.OnEvent("Click", OnToggleMicOsd.Bind("Normal"))
    CardAddItem(micCard, hMicOsdChk, y)
    micCard.curY += 26

    y := micCard.curY
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcLMic_OsdDurLblhMicOsdDurLbl := ShortcutsScroll.Add("Text", "x52 y" . (y + 3) . " w198 h18 Hidden", L("Mic_OsdDurLbl")), hMicOsdDurLbl := ogcLMic_OsdDurLblhMicOsdDurLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcEditMicOsdDurationInput := ShortcutsScroll.Add("Edit", "x254 y" . y . " w72 h22 Number vMicOsdDurationInput Hidden", MicMuteOsdDuration), hMicOsdEdit := ogcEditMicOsdDurationInput.hwnd
    ogcEditMicOsdDurationInput.OnEvent("Change", OnChangeMicOsdDuration.Bind("Normal"))
    ogcMicOsdDurationUpDown := ShortcutsScroll.Add("UpDown", "Range400-10000 vMicOsdDurationUpDown Hidden", MicMuteOsdDuration), hMicOsdUD := ogcMicOsdDurationUpDown.hwnd
    ogcButtonMicTestOsdBtn := ShortcutsScroll.Add("Button", "x336 y" . (y - 2) . " w116 h25 vMicTestOsdBtn Hidden", L("Mic_TestOsdBtn")), hMicTestBtn := ogcButtonMicTestOsdBtn.hwnd
    ogcButtonMicTestOsdBtn.OnEvent("Click", OnTestMicOsd.Bind("Normal"))
    CardAddItem(micCard, hMicOsdDurLbl, y + 3)
    CardAddItem(micCard, hMicOsdEdit,   y)
    CardAddItem(micCard, hMicOsdUD,     y)
    CardAddItem(micCard, hMicTestBtn,   y - 2)
    micCard.curY += 28

    y := micCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxMicBeepEnabled := ShortcutsScroll.Add("Checkbox", "x32 y" . y . " w496 h22 vMicBeepEnabled Checked" . MicMuteBeepEnabled . " Hidden", L("Mic_BeepChk")), hMicBeepChk := ogcCheckboxMicBeepEnabled.hwnd
    ogcCheckboxMicBeepEnabled.OnEvent("Click", OnSaveMicSettings.Bind("Normal"))
    CardAddItem(micCard, hMicBeepChk, y)
    micCard.curY += 24
    EndCard(micCard, 8)

    ; CARD 3: GHIM CỬA SỔ LUÔN NỔI (MẶC ĐỊNH MỞ, CHECKBOX TRÊN HEADER)
    aotCard := BeginCard(4, "ShortcutsScroll", "aot", L("Set_GroupAOT"), 1, "OnToggleAotExpand", "AOTEnabled", "OnToggleAOTEnabled", AOTEnabled)
    y := aotCard.curY
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcTextAOTHotkeyLbl := ShortcutsScroll.Add("Text", "x28 y" . (y + 4) . " w64 h18 vAOTHotkeyLbl", L("AOT_HotkeyLbl")), hAotHkLbl := ogcTextAOTHotkeyLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    aotHkDisplay := (IsSet(FormatAOTHotkeyText) && FormatAOTHotkeyText is Func) ? FormatAOTHotkeyText(AOTHotkey) : "Ctrl + Alt + T"
    ogcButtonAOTHotkeyBtn := ShortcutsScroll.Add("Button", "x96 y" . y . " w168 h25 vAOTHotkeyBtn", aotHkDisplay), hAotHkBtn := ogcButtonAOTHotkeyBtn.hwnd
    ogcButtonAOTHotkeyBtn.OnEvent("Click", OnChangeAOTHotkey.Bind("Normal"))
    ogcButtonAOTUnpinAllBtn := ShortcutsScroll.Add("Button", "x272 y" . y . " w128 h25 vAOTUnpinAllBtn", L("AOT_UnpinAllBtn")), hAotUnpinBtn := ogcButtonAOTUnpinAllBtn.hwnd
    ogcButtonAOTUnpinAllBtn.OnEvent("Click", OnUnpinAllAOT.Bind("Normal"))
    CardAddItem(aotCard, hAotHkLbl,    y + 4)
    CardAddItem(aotCard, hAotHkBtn,    y)
    CardAddItem(aotCard, hAotUnpinBtn, y)
    aotCard.curY += 30

    y := aotCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxAOTBorderEnabled := ShortcutsScroll.Add("Checkbox", "x28 y" . y . " w492 h22 vAOTBorderEnabled Checked" . AOTBorderEnabled, L("AOT_BorderChk")), hAotBorderChk := ogcCheckboxAOTBorderEnabled.hwnd
    ogcCheckboxAOTBorderEnabled.OnEvent("Click", OnToggleAOTBorder.Bind("Normal"))
    CardAddItem(aotCard, hAotBorderChk, y)
    aotCard.curY += 24
    EndCard(aotCard, 8)

    ; CARD: APP WINDOW SWITCHER (CHUYỂN CỬA SỔ CÙNG ỨNG DỤNG, CHECKBOX TRÊN HEADER)
    awsCard := BeginCard(4, "ShortcutsScroll", "appwinswitch", L("Set_GroupAppWinSwitch"), 1, "OnToggleAppWinSwitchExpand", "AppWinSwitchEnabled", "OnToggleAppWinSwitchEnabled", AppWinSwitchEnabled)
    y := awsCard.curY
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcTextAppWinSwitchFwdLbl := ShortcutsScroll.Add("Text", "x28 y" . (y + 4) . " w44 h18 vAppWinSwitchFwdLbl", L("AWS_FwdHotkeyLbl")), hAwsFwdLbl := ogcTextAppWinSwitchFwdLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    awsFwdDisplay := (IsSet(FormatAppWinSwitchHotkeyText) && FormatAppWinSwitchHotkeyText is Func) ? FormatAppWinSwitchHotkeyText(AppWinSwitchHotkey) : "Alt + ``"
    ogcButtonAppWinSwitchHotkeyBtn := ShortcutsScroll.Add("Button", "x74 y" . y . " w160 h25 vAppWinSwitchHotkeyBtn", awsFwdDisplay), hAwsFwdBtn := ogcButtonAppWinSwitchHotkeyBtn.hwnd
    ogcButtonAppWinSwitchHotkeyBtn.OnEvent("Click", OnChangeAppWinSwitchFwdHotkey.Bind("Normal"))
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcTextAppWinSwitchBackLbl := ShortcutsScroll.Add("Text", "x248 y" . (y + 4) . " w44 h18 vAppWinSwitchBackLbl", L("AWS_BackHotkeyLbl")), hAwsBackLbl := ogcTextAppWinSwitchBackLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    awsBackDisplay := (IsSet(FormatAppWinSwitchHotkeyText) && FormatAppWinSwitchHotkeyText is Func) ? FormatAppWinSwitchHotkeyText(AppWinSwitchBackHotkey) : "Alt + Shift + ``"
    ogcButtonAppWinSwitchBackHotkeyBtn := ShortcutsScroll.Add("Button", "x294 y" . y . " w168 h25 vAppWinSwitchBackHotkeyBtn", awsBackDisplay), hAwsBackBtn := ogcButtonAppWinSwitchBackHotkeyBtn.hwnd
    ogcButtonAppWinSwitchBackHotkeyBtn.OnEvent("Click", OnChangeAppWinSwitchBackHotkey.Bind("Normal"))
    CardAddItem(awsCard, hAwsFwdLbl,  y + 4)
    CardAddItem(awsCard, hAwsFwdBtn,  y)
    CardAddItem(awsCard, hAwsBackLbl, y + 4)
    CardAddItem(awsCard, hAwsBackBtn, y)
    awsCard.curY += 30

    y := awsCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxAppWinSwitchShowPreview := ShortcutsScroll.Add("Checkbox", "x28 y" . y . " w492 h22 vAppWinSwitchShowPreview Checked" . AppWinSwitchShowPreview, L("AWS_PreviewChk")), hAwsPreviewChk := ogcCheckboxAppWinSwitchShowPreview.hwnd
    ogcCheckboxAppWinSwitchShowPreview.OnEvent("Click", OnToggleAppWinSwitchPreview.Bind("Normal"))
    CardAddItem(awsCard, hAwsPreviewChk, y)
    awsCard.curY += 26
    CardAddDescText(awsCard, L("AWS_Desc"), 28, 18, 2)
    EndCard(awsCard, 8)

    ; CARD: THU NHỎ & PHỤC HỒI CỬA SỔ (CHECKBOX TRÊN HEADER)
    wmrCard := BeginCard(4, "ShortcutsScroll", "winminrestore", L("Set_GroupWinMinRestore"), 1, "OnToggleWinMinRestoreExpand", "WinMinRestoreEnabled", "OnToggleWinMinRestoreEnabled", WinMinRestoreEnabled)
    y := wmrCard.curY
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcTextWinMinHotkeyLbl := ShortcutsScroll.Add("Text", "x28 y" . (y + 4) . " w58 h18 vWinMinHotkeyLbl", L("WMR_MinHotkeyLbl")), hWmrMinLbl := ogcTextWinMinHotkeyLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    wmrMinDisplay := (IsSet(FormatWinMinRestoreHotkeyText) && FormatWinMinRestoreHotkeyText is Func) ? FormatWinMinRestoreHotkeyText(WinMinimizeHotkey) : "Win + Alt + ↓"
    ogcButtonWinMinimizeHotkeyBtn := ShortcutsScroll.Add("Button", "x88 y" . y . " w154 h25 vWinMinimizeHotkeyBtn", wmrMinDisplay), hWmrMinBtn := ogcButtonWinMinimizeHotkeyBtn.hwnd
    ogcButtonWinMinimizeHotkeyBtn.OnEvent("Click", OnChangeWinMinimizeHotkey.Bind("Normal"))
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcTextWinRestoreHotkeyLbl := ShortcutsScroll.Add("Text", "x254 y" . (y + 4) . " w62 h18 vWinRestoreHotkeyLbl", L("WMR_RestoreHotkeyLbl")), hWmrRestLbl := ogcTextWinRestoreHotkeyLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    wmrRestDisplay := (IsSet(FormatWinMinRestoreHotkeyText) && FormatWinMinRestoreHotkeyText is Func) ? FormatWinMinRestoreHotkeyText(WinRestoreHotkey) : "Win + Alt + ↑"
    ogcButtonWinRestoreHotkeyBtn := ShortcutsScroll.Add("Button", "x318 y" . y . " w154 h25 vWinRestoreHotkeyBtn", wmrRestDisplay), hWmrRestBtn := ogcButtonWinRestoreHotkeyBtn.hwnd
    ogcButtonWinRestoreHotkeyBtn.OnEvent("Click", OnChangeWinRestoreHotkey.Bind("Normal"))
    CardAddItem(wmrCard, hWmrMinLbl,  y + 4)
    CardAddItem(wmrCard, hWmrMinBtn,  y)
    CardAddItem(wmrCard, hWmrRestLbl, y + 4)
    CardAddItem(wmrCard, hWmrRestBtn, y)
    wmrCard.curY += 30

    y := wmrCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcCheckboxWinMinRestoreTrackManual := ShortcutsScroll.Add("Checkbox", "x28 y" . y . " w492 h22 vWinMinRestoreTrackManual Checked" . WinMinRestoreTrackManual, L("WMR_TrackManualChk")), hWmrTrackChk := ogcCheckboxWinMinRestoreTrackManual.hwnd
    ogcCheckboxWinMinRestoreTrackManual.OnEvent("Click", OnToggleWinMinRestoreTrackManual.Bind("Normal"))
    CardAddItem(wmrCard, hWmrTrackChk, y)
    wmrCard.curY += 26
    CardAddDescText(wmrCard, L("WMR_Desc"), 28, 18, 2)
    EndCard(wmrCard, 8)

    ; CARD 4: TẮT MÀN HÌNH NHANH (MẶC ĐỊNH MỞ, CHECKBOX TRÊN HEADER)
    screenCard := BeginCard(4, "ShortcutsScroll", "screenoff", L("Set_GroupScreenOff"), 1, "OnToggleScreenOffExpand", "ScreenOffEnabled", "OnToggleScreenOffEnabled", ScreenOffEnabled)
    y := screenCard.curY
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcTextScreenOffHotkeyLbl := ShortcutsScroll.Add("Text", "x28 y" . (y + 4) . " w64 h18 vScreenOffHotkeyLbl", L("ScreenOff_HotkeyLbl")), hScrHkLbl := ogcTextScreenOffHotkeyLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    scrHkDisplay := (IsSet(FormatScreenOffHotkeyText) && FormatScreenOffHotkeyText is Func) ? FormatScreenOffHotkeyText(ScreenOffHotkey) : "Win + Alt + S"
    ogcButtonScreenOffHotkeyBtn := ShortcutsScroll.Add("Button", "x96 y" . y . " w168 h25 vScreenOffHotkeyBtn", scrHkDisplay), hScrHkBtn := ogcButtonScreenOffHotkeyBtn.hwnd
    ogcButtonScreenOffHotkeyBtn.OnEvent("Click", OnChangeScreenOffHotkey.Bind("Normal"))
    ogcButtonScreenOffTestBtn := ShortcutsScroll.Add("Button", "x272 y" . y . " w148 h25 vScreenOffTestBtn", L("ScreenOff_TestBtn")), hScrTestBtn := ogcButtonScreenOffTestBtn.hwnd
    ogcButtonScreenOffTestBtn.OnEvent("Click", OnTestScreenOff.Bind("Normal"))
    CardAddItem(screenCard, hScrHkLbl,   y + 4)
    CardAddItem(screenCard, hScrHkBtn,   y)
    CardAddItem(screenCard, hScrTestBtn, y)
    screenCard.curY += 30
    CardAddDescText(screenCard, L("ScreenOff_Desc"), 28, 18, 2)
    EndCard(screenCard, 8)

    ; CARD 5: THAO TÁC NHANH TRÊN KHAY HỆ THỐNG (MẶC ĐỊNH MỞ)
    trayCard := BeginCard(4, "ShortcutsScroll", "tray", L("Set_GroupTrayActions"), 1, "OnToggleTrayExpand")
    y := trayCard.curY
    if (aboutIcon != "" && FileExist(aboutIcon)) {
        ogcPictureTrayToggleIco := ShortcutsScroll.Add("Picture", "x28 y" . (y + 3) . " w20 h20 Icon1 vTrayToggleIco", aboutIcon), hTrayIco := ogcPictureTrayToggleIco.hwnd
        CardAddItem(trayCard, hTrayIco, y + 3)
    }
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcTextTrayToggleLbl := ShortcutsScroll.Add("Text", "x56 y" . (y + 4) . " w252 vTrayToggleLbl", L("Set_TrayToggleLabel")), hTrayLbl := ogcTextTrayToggleLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcButtonTrayToggleBtn := ShortcutsScroll.Add("Button", "x314 y" . y . " w206 h26 Center vTrayToggleBtn", L("Set_TrayToggleBtn")), hTrayBtn := ogcButtonTrayToggleBtn.hwnd
    CardAddItem(trayCard, hTrayLbl, y + 4)
    CardAddItem(trayCard, hTrayBtn, y)
    trayCard.curY += 30
    CardAddDescText(trayCard, "• " . L("Set_TrayDblClickTip"), 28, 18, 2)
    EndCard(trayCard, 8)

    ; CARD 6: CHẶN POPUP (CHECKBOX TRÊN HEADER)
    popupCard := BeginCard(4, "ShortcutsScroll", "popup", L("Set_GroupPopupBlocker"), 1, "OnTogglePopupBlockerExpand", "PopupBlockerEnabled", "OnTogglePopupBlockerEnabled", PopupBlockerEnabled)
    y := popupCard.curY
    ShortcutsScroll.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcTextPopupManageLbl := ShortcutsScroll.Add("Text", "x28 y" . (y + 4) . " w280 h20 +0x200 vPopupManageLbl", L("Popup_CardLabel")), hPopupLbl := ogcTextPopupManageLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    ogcButtonPopupManageBtn := ShortcutsScroll.Add("Button", "x314 y" . y . " w206 h26 Center vPopupManageBtn", L("Popup_ManageBtn")), hPopupBtn := ogcButtonPopupManageBtn.hwnd
    ogcButtonPopupManageBtn.OnEvent("Click", OnOpenPopupBlockerMgr.Bind("Normal"))
    CardAddItem(popupCard, hPopupLbl, y + 4)
    CardAddItem(popupCard, hPopupBtn, y)
    popupCard.curY += 34

    y := popupCard.curY
    ShortcutsScroll.SetFont("s9 Norm c555555", "Segoe UI")
    ogcTextPopupPickHotkeyLbl := ShortcutsScroll.Add("Text", "x28 y" . (y + 4) . " w106 h18 vPopupPickHotkeyLbl", L("Popup_HotkeyLbl")), hPopupHkLbl := ogcTextPopupPickHotkeyLbl.hwnd
    ShortcutsScroll.SetFont("s9 Norm c222222", "Segoe UI")
    pickHkDisplay := (IsSet(FormatPopupPickHotkeyText) && FormatPopupPickHotkeyText is Func) ? FormatPopupPickHotkeyText(PopupPickHotkey) : "Ctrl + Alt + P"
    ogcButtonPopupPickHotkeyBtn := ShortcutsScroll.Add("Button", "x138 y" . y . " w170 h25 vPopupPickHotkeyBtn", pickHkDisplay), hPopupHkBtn := ogcButtonPopupPickHotkeyBtn.hwnd
    ogcButtonPopupPickHotkeyBtn.OnEvent("Click", OnChangePopupPickHotkey.Bind("Normal"))
    ogcButtonPopupQuickPickBtn := ShortcutsScroll.Add("Button", "x314 y" . y . " w206 h25 Center vPopupQuickPickBtn", L("Popup_QuickPickShortBtn")), hPopupPickBtn := ogcButtonPopupQuickPickBtn.hwnd
    ogcButtonPopupQuickPickBtn.OnEvent("Click", OnQuickPickPopupTarget.Bind("Normal"))
    SettingsTooltips[hPopupPickBtn] := L("Popup_QuickPickTip") ;  V1toV2: Invalid Index errors?, try 'SettingsTooltips.Push(<val>)'
    CardAddItem(popupCard, hPopupHkLbl, y + 4)
    CardAddItem(popupCard, hPopupHkBtn, y)
    CardAddItem(popupCard, hPopupPickBtn, y)
    popupCard.curY += 34

    CardAddDescText(popupCard, L("Popup_Desc"), 28, 18, 2)
    EndCard(popupCard, 8)

    ShortcutsScroll.Show("Hide x216 y0 w564 h520")
    RefreshMicDeviceDropdown()
    UpdateAllCardSummaries()
    LayoutCardTab(4, true)
}

; ========================================================
; UNIFIED CARD BUILDER & SCROLL ENGINE (TAB 1 - 4)
; ========================================================
BeginCardTab(tabNum, guiName, headerTitle, headerSub := "", headerTitleW := 524) {
    global hSettingsGui, TabScrollHwnds, TabScrollHwndToNum, TabCards, TabScrollPos, TabContentH, TabStaticColors
    global Tab1Scroll, Tab2Scroll, Tab3Scroll, ShortcutsScroll
    TabCards[tabNum] := []
    TabScrollPos[tabNum] := 0
    TabContentH[tabNum] := 520
    TabStaticColors[tabNum] := Map()

    guiObj := Gui("-Caption +0x40000000 +0x04000000 +0x200000 +Parent" . hSettingsGui), hPanel := guiObj.Hwnd
    switch String(guiName) {
        case "Tab1Scroll": Tab1Scroll := guiObj
        case "Tab2Scroll": Tab2Scroll := guiObj
        case "Tab3Scroll": Tab3Scroll := guiObj
        case "ShortcutsScroll": ShortcutsScroll := guiObj
    }
    guiObj.BackColor := "f2f2f2"
    guiObj.SetFont("s9.5 Norm c222222", "Segoe UI")

    guiObj.SetFont("s13 Bold c004499", "Segoe UI")
    ogcheaderTitlehTabTitle := guiObj.Add("Text", "x12 y12 w" . headerTitleW . " +BackgroundTrans", headerTitle), hTabTitle := ogcheaderTitlehTabTitle.hwnd

    TabScrollHwnds[tabNum] := hPanel
    TabScrollHwndToNum[hPanel] := tabNum
    TabStaticColors[tabNum][hTabTitle] := "body"
    return hPanel
}

BeginCard(tabNum, guiName, id, titleText, expanded, toggleGLabel, toggleVar := "", toggleChkGLabel := "", toggleChecked := 0) {
    global TabCards, TabStaticColors, ShortcutsOnLabelMap, ChevronBitmaps
    guiName := GetSettingsGuiObj(guiName)
    if (!IsObject(ShortcutsOnLabelMap))
        ShortcutsOnLabelMap := Map()
    headerH := 48
    collapsedH := 56

    ; Khung nền Card dùng Static + WM_CTLCOLORSTATIC: 4 dải viền 1px #E5E5E5 tách biệt không chồng lên nền #FBFBFB
    Text2 := guiName.Add("Text", "x12 y0 w524 h1 Disabled +0x04000000"), hBdrTop := Text2.hwnd
    Text3 := guiName.Add("Text", "x12 y55 w524 h1 Disabled +0x04000000"), hBdrBot := Text3.hwnd
    Text4 := guiName.Add("Text", "x12 y1 w1 h54 Disabled +0x04000000"), hBdrLeft := Text4.hwnd
    Text5 := guiName.Add("Text", "x535 y1 w1 h54 Disabled +0x04000000"), hBdrRight := Text5.hwnd
    Text6 := guiName.Add("Text", "x13 y1 w522 h54 Disabled +0x04000000"), hBody := Text6.hwnd
    DllCall("SetWindowPos", "Ptr", hBody, "Ptr", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13) ; HWND_TOP (vẽ trước, nằm dưới các control)
    Text7 := guiName.Add("Text", "x22 y48 w504 h1 Disabled +0x04000000"), hHeaderDiv := Text7.hwnd
    TabStaticColors[tabNum][hBdrTop]    := "border" ;  V1toV2: Invalid Index errors?, try 'TabStaticColors[tabNum].Push(<val>)'
    TabStaticColors[tabNum][hBdrBot]    := "border" ;  V1toV2: Invalid Index errors?, try 'TabStaticColors[tabNum].Push(<val>)'
    TabStaticColors[tabNum][hBdrLeft]   := "border" ;  V1toV2: Invalid Index errors?, try 'TabStaticColors[tabNum].Push(<val>)'
    TabStaticColors[tabNum][hBdrRight]  := "border" ;  V1toV2: Invalid Index errors?, try 'TabStaticColors[tabNum].Push(<val>)'
    TabStaticColors[tabNum][hBody]      := "card" ;  V1toV2: Invalid Index errors?, try 'TabStaticColors[tabNum].Push(<val>)'
    TabStaticColors[tabNum][hHeaderDiv] := "border" ;  V1toV2: Invalid Index errors?, try 'TabStaticColors[tabNum].Push(<val>)'

    hToggleChk := 0
    hOnLbl := 0

    guiName.SetFont("s9.5 Bold c222222", "Segoe UI")
    ogchTitle := guiName.Add("Text", "x22 y7 w415 h18 +0x200", titleText), hTitle := ogchTitle.hwnd

    guiName.SetFont("s8.5 Norm c666666", "Segoe UI")
    Text9 := guiName.Add("Text", "x22 y26 w415 h16 +0x200"), hSummary := Text9.hwnd

    if (toggleVar != "") {
        guiName.SetFont("s9 Norm c444444", "Segoe UI")
        ogchOnLbl := guiName.Add("Text", "x448 y15 w28 h18 +Right +0x200", "On"), hOnLbl := ogchOnLbl.hwnd
        ogchOnLbl.OnEvent("Click", OnClickCardOnLabel.Bind("Normal"))
        Checkbox1 := guiName.Add("Checkbox", "x480 y16 w16 h16 v" . toggleVar . " Checked" . toggleChecked), hToggleChk := Checkbox1.hwnd
        ShortcutsOnLabelMap[hOnLbl] := {gui: guiName, chk: Checkbox1, gLabel: toggleChkGLabel}
    }

    hArrowBmp := IsObject(ChevronBitmaps) ? ChevronBitmaps[expanded ? "up" : "down"] : 0
    if (hArrowBmp) {
        ogcHBITMAPhArrowBmphArrow := guiName.Add("Picture", "x508 y16 +0x100", "HBITMAP:*" . hArrowBmp), hArrow := ogcHBITMAPhArrowBmphArrow.hwnd
        ogcHBITMAPhArrowBmphArrow.OnEvent("Click", %toggleGLabel%)
    } else {
        guiName.SetFont("s9.5 Bold c555555", "Segoe UI")
        ogcArrowTxt := guiName.Add("Text", "x504 y14 w24 h20 +Center +0x200", expanded ? "⌃" : "⌄"), hArrow := ogcArrowTxt.hwnd
        ogcArrowTxt.OnEvent("Click", %toggleGLabel%)
    }

    ; Chỉ dấu ở giữa cạnh dưới cho card đang thu gọn (nhận biết có thể nhấn để mở rộng)
    hCueBmp := (IsObject(ChevronBitmaps) && ChevronBitmaps.Has("cue")) ? ChevronBitmaps["cue"] : 0
    if (hCueBmp) {
        ogcHBITMAPhCueBmphExpandCue := guiName.Add("Picture", "x266 y42 +0x100", "HBITMAP:*" . hCueBmp), hExpandCue := ogcHBITMAPhCueBmphExpandCue.hwnd
    } else {
        guiName.SetFont("s8 Norm c7A7A7A", "Segoe UI")
        Text11 := guiName.Add("Text", "x266 y42 w16 h12 +Center +0x200", "︾"), hExpandCue := Text11.hwnd
    }
    if (expanded)
        DllCall("ShowWindow", "Ptr", hExpandCue, "Int", 0)

    card := {id: id
        , tabNum: tabNum
        , guiName: guiName
        , expanded: expanded ? 1 : 0
        , headerH: headerH
        , collapsedH: collapsedH
        , expandedH: collapsedH
        , curY: headerH + 10
        , hBdrTop: hBdrTop
        , hBdrBot: hBdrBot
        , hBdrLeft: hBdrLeft
        , hBdrRight: hBdrRight
        , hBody: hBody
        , hHeaderDiv: hHeaderDiv
        , hOnLbl: hOnLbl
        , hToggleChk: hToggleChk
        , hTitle: hTitle
        , hSummary: hSummary
        , hArrow: hArrow
        , hExpandCue: hExpandCue
        , items: []}
    TabCards[tabNum].Push(card)
    return card
}

WM_CTLCOLORSTATIC_SETTINGS(wParam, lParam, msg, hwnd) {
    global TabScrollHwndToNum, TabStaticColors
    static hBrBorder := 0, hBrCard := 0, hBrBody := 0
    if (!IsObject(TabScrollHwndToNum) || !TabScrollHwndToNum.Has(hwnd))
        return ""
    tabNum := TabScrollHwndToNum[hwnd]
    if (!hBrBorder) {
        hBrBorder := DllCall("CreateSolidBrush", "UInt", 0xE5E5E5, "Ptr")
        hBrCard   := DllCall("CreateSolidBrush", "UInt", 0xFBFBFB, "Ptr")
        hBrBody   := DllCall("CreateSolidBrush", "UInt", 0xf2f2f2, "Ptr")
    }
    role := IsObject(TabStaticColors[tabNum]) ? TabStaticColors[tabNum][lParam] : ""
    if (role = "border")
        return hBrBorder
    if (role = "trans") {
        DllCall("SetBkMode", "Ptr", wParam, "Int", 1) ; TRANSPARENT
        return DllCall("GetStockObject", "Int", 5, "Ptr") ; NULL_BRUSH
    }
    if (role = "body") {
        DllCall("SetBkMode", "Ptr", wParam, "Int", 1) ; TRANSPARENT
        return hBrBody
    }
    DllCall("SetBkColor", "Ptr", wParam, "UInt", 0xFBFBFB)
    return hBrCard
}

CardAddItem(card, hwnd, relY) {
    if (hwnd)
        card.items.Push({hwnd: hwnd, relY: relY})
}

CardAddSubHeader(card, titleText, topGap := 2) {
    guiName := card.guiName
    card.curY += topGap
    y := card.curY
    guiName.SetFont("s9 Bold c005FB8", "Segoe UI")
    ogctitleTexthSub := guiName.Add("Text", "x28 y" . y . " w492 h18 Hidden", titleText), hSub := ogctitleTexthSub.hwnd
    DllCall("ShowWindow", "Ptr", hSub, "Int", card.expanded ? 5 : 0)
    CardAddItem(card, hSub, y)
    card.curY += 22
}

CardAddDescText(card, textStr, indentX := 28, height := 18, bottomGap := 4) {
    guiName := card.guiName
    y := card.curY
    w := 520 - indentX
    guiName.SetFont("s8.5 Norm c666666", "Segoe UI")
    ogctextStrhDesc := guiName.Add("Text", "x" . indentX . " y" . y . " w" . w . " h" . height, textStr), hDesc := ogctextStrhDesc.hwnd
    CardAddItem(card, hDesc, y)
    card.curY += height + bottomGap
}

CardAddShortcutRow(card, iconOpt, iconFile, labelKey, btn1Text, gLabel1, btn2Text := "", gLabel2 := "") {
    guiName := card.guiName
    y := card.curY
    icoY := y + 3
    lblY := y + 4
    if (iconFile != "" && FileExist(iconFile)) {
        ogciconFilehPic := guiName.Add("Picture", "x28 y" . icoY . " w20 h20 " . iconOpt, iconFile), hPic := ogciconFilehPic.hwnd
        CardAddItem(card, hPic, icoY)
    }
    guiName.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcLlabelKeyhLbl := guiName.Add("Text", "x56 y" . lblY . " w252", L(labelKey)), hLbl := ogcLlabelKeyhLbl.hwnd
    CardAddItem(card, hLbl, lblY)

    guiName.SetFont("s9 Norm c222222", "Segoe UI")
    if (btn2Text = "") {
        ogchBtn1 := guiName.Add("Button", "x314 y" . y . " w206 h26 Center", btn1Text), hBtn1 := ogchBtn1.hwnd
        CardAddItem(card, hBtn1, y)
    } else {
        ogchBtn1 := guiName.Add("Button", "x314 y" . y . " w100 h26 Center", btn1Text), hBtn1 := ogchBtn1.hwnd
        ogchBtn2 := guiName.Add("Button", "x420 y" . y . " w100 h26 Center", btn2Text), hBtn2 := ogchBtn2.hwnd
        CardAddItem(card, hBtn1, y)
        CardAddItem(card, hBtn2, y)
    }
    card.curY += 29
}

EndCard(card, bottomPad := 8) {
    card.expandedH := card.curY + bottomPad
}

OnClickCardOnLabel:
OnClickCardOnLabel()
return

UpdateAllCardSummaries() {
    global TabCards, TabScrollNames, CurrentLang, MicMuteHotkey, AOTHotkey
    global AutoStart, GestureScrollEnabled, ScrollStyle
    global lockKeyboardEnabled, mouseLockEnabled, autoLockIdleEnabled, autoLockIdleMinutes, windowsLogonOnly

    if (!IsObject(TabCards))
        return

    isEn := (CurrentLang = "en")
    hkPrefix := isEn ? "Hotkey: " : "Phím tắt: "
    noHkTxt  := isEn ? "No hotkey assigned" : "Chưa gán phím tắt"

    Loop 4 {
        tNum := A_Index
        guiName := TabScrollNames[tNum]
        cards := TabCards[tNum]
        if (!IsObject(cards))
            continue

        for _, card in cards {
            summary := ""
            if (card.id = "t1_gen") {
                langTxt := isEn ? "English" : "Tiếng Việt"
                bootTxt := AutoStart ? (isEn ? "Auto-start: On" : "Khởi động cùng Windows: Bật") : (isEn ? "Auto-start: Off" : "Khởi động cùng Windows: Tắt")
                summary := bootTxt . " • " . langTxt
            } else if (card.id = "t1_priv") {
                hasPriv := A_IsAdmin ? "Admin" : ((IsSet(HasUIAccessOrAdmin) && HasUIAccessOrAdmin is Func) && HasUIAccessOrAdmin() ? "UIAccess" : "Standard")
                summary := isEn ? ("Privilege: " . hasPriv) : ("Quyền hiện tại: " . hasPriv)
            } else if (card.id = "t1_tips") {
                summary := isEn ? "Quick tips for gestures && lock" : "Mẹo dùng cử chỉ && khóa nhanh"
            } else if (card.id = "t2_gesture") {
                if (GestureScrollEnabled) {
                    stTxt := (ScrollStyle = 1) ? (isEn ? "Drag content" : "Kéo nội dung") : (isEn ? "Drag scrollbar" : "Kéo thanh cuộn")
                    summary := (isEn ? "Enabled • " : "Đang bật • ") . stTxt
                } else {
                    summary := isEn ? "Disabled" : "Đang tắt"
                }
            } else if (card.id = "t2_actions") {
                summary := isEn ? "4 mouse actions • 6 browser gestures" : "4 thao tác chuột • 6 cử chỉ trình duyệt"
            } else if (card.id = "t3_target") {
                tParts := ""
                if (lockKeyboardEnabled && mouseLockEnabled)
                    tParts := isEn ? "Keyboard && Mouse" : "Bàn phím && Chuột"
                else if (lockKeyboardEnabled)
                    tParts := isEn ? "Keyboard only" : "Chỉ bàn phím"
                else if (mouseLockEnabled)
                    tParts := isEn ? "Mouse only" : "Chỉ chuột"
                else
                    tParts := isEn ? "No device selected" : "Chưa chọn thiết bị"
                idleTxt := autoLockIdleEnabled ? (isEn ? (" • Idle: " . autoLockIdleMinutes . "m") : (" • Tự khóa: " . autoLockIdleMinutes . " phút")) : ""
                summary := tParts . idleTxt
            } else if (card.id = "t3_behavior") {
                summary := isEn ? "Power policy && lock notifications" : "Nguồn điện && Thông báo khi khóa"
            } else if (card.id = "t3_auth") {
                summary := windowsLogonOnly ? (isEn ? "Windows Logon only" : "Chỉ mở khóa Windows") : (isEn ? "Custom unlock code" : "Mã mở khóa tùy chỉnh")
            } else if (card.id = "sys") {
                summary := isEn ? "5 system shortcuts" : "5 phím tắt hệ thống"
            } else if (card.id = "mic") {
                hk := (IsSet(FormatMicHotkeyText) && FormatMicHotkeyText is Func) ? FormatMicHotkeyText(MicMuteHotkey) : "Win + Alt + M"
                summary := (hk != "") ? (hkPrefix . hk) : noHkTxt
            } else if (card.id = "aot") {
                hk := (IsSet(FormatAOTHotkeyText) && FormatAOTHotkeyText is Func) ? FormatAOTHotkeyText(AOTHotkey) : "Ctrl + Alt + T"
                summary := (hk != "") ? (hkPrefix . hk) : noHkTxt
            } else if (card.id = "appwinswitch") {
                hk := (IsSet(FormatAppWinSwitchHotkeyText) && FormatAppWinSwitchHotkeyText is Func) ? FormatAppWinSwitchHotkeyText(AppWinSwitchHotkey) : "Alt + ``"
                summary := (hk != "") ? (hkPrefix . hk) : noHkTxt
            } else if (card.id = "winminrestore") {
                hk1 := (IsSet(FormatWinMinRestoreHotkeyText) && FormatWinMinRestoreHotkeyText is Func) ? FormatWinMinRestoreHotkeyText(WinMinimizeHotkey) : "Win + Alt + ↓"
                hk2 := (IsSet(FormatWinMinRestoreHotkeyText) && FormatWinMinRestoreHotkeyText is Func) ? FormatWinMinRestoreHotkeyText(WinRestoreHotkey) : "Win + Alt + ↑"
                summary := hk1 . " / " . hk2
            } else if (card.id = "screenoff") {
                hk := (IsSet(FormatScreenOffHotkeyText) && FormatScreenOffHotkeyText is Func) ? FormatScreenOffHotkeyText(ScreenOffHotkey) : "Win + Alt + S"
                summary := (hk != "") ? (hkPrefix . hk) : noHkTxt
            } else if (card.id = "tray") {
                summary := isEn ? "Double-click tray icon to toggle" : "Click đúp biểu tượng khay để bật/tắt"
            }
            GuiCtrlFromHwnd(card.hSummary).Value := summary
        }
    }
}

UpdateShortcutsCardSummaries() {
    UpdateAllCardSummaries()
}

ToggleCard(tabNum, cardId) {
    global TabCards
    cards := TabCards[tabNum]
    if (!IsObject(cards))
        return
    for _, card in cards {
        if (card.id = cardId) {
            card.expanded := !card.expanded
            break
        }
    }
    LayoutCardTab(tabNum, false)
}

LayoutCardTab(tabNum, resetScroll := false) {
    global TabScrollHwnds, TabScrollNames, TabCards, TabScrollPos, TabContentH, ChevronBitmaps
    hPanel := TabScrollHwnds[tabNum]
    guiName := TabScrollNames[tabNum]
    cards := TabCards[tabNum]
    if (!hPanel || !IsObject(cards))
        return

    if (resetScroll && TabScrollPos[tabNum] != 0)
        ScrollTabTo(tabNum, 0)

    DllCall("SendMessage", "Ptr", hPanel, "UInt", 0x000B, "Ptr", 0, "Ptr", 0) ; WM_SETREDRAW = FALSE

    off := TabScrollPos[tabNum]
    curY := 44

    for _, card in cards {
        cardH := card.expanded ? card.expandedH : card.collapsedH
        yVis := curY - off

        GuiCtrlFromHwnd(card.hBdrTop).Move(, yVis)
        GuiCtrlFromHwnd(card.hBdrBot).Move(, (yVis + cardH - 1))
        GuiCtrlFromHwnd(card.hBdrLeft).Move(, (yVis + 1), , (cardH - 2))
        GuiCtrlFromHwnd(card.hBdrRight).Move(, (yVis + 1), , (cardH - 2))
        GuiCtrlFromHwnd(card.hBody).Move(, (yVis + 1), , (cardH - 2))
        DllCall("SetWindowPos", "Ptr", card.hBody, "Ptr", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13) ; HWND_TOP (vẽ trước, nằm dưới các control)

        DllCall("ShowWindow", "Ptr", card.hHeaderDiv, "Int", card.expanded ? 5 : 0)
        if (card.expanded)
            GuiCtrlFromHwnd(card.hHeaderDiv).Move(, (yVis + card.headerH))

        if (card.hOnLbl)
            GuiCtrlFromHwnd(card.hOnLbl).Move(, (yVis + 15))
        if (card.hToggleChk)
            GuiCtrlFromHwnd(card.hToggleChk).Move(, (yVis + 16))
        GuiCtrlFromHwnd(card.hTitle).Move(, (yVis + 7))
        GuiCtrlFromHwnd(card.hSummary).Move(, (yVis + 26))
        if (IsObject(ChevronBitmaps) && ChevronBitmaps.Has("down")) {
            GuiCtrlFromHwnd(card.hArrow).Move(, (yVis + 16))
            DllCall("SendMessage", "Ptr", card.hArrow, "UInt", 0x0172, "Ptr", 0, "Ptr", ChevronBitmaps[card.expanded ? "up" : "down"])
        } else {
            GuiCtrlFromHwnd(card.hArrow).Move(, (yVis + 14))
            GuiCtrlFromHwnd(card.hArrow).Value := card.expanded ? "⌃" : "⌄"
        }

        if (card.hExpandCue) {
            DllCall("ShowWindow", "Ptr", card.hExpandCue, "Int", card.expanded ? 0 : 5)
            if (!card.expanded)
                GuiCtrlFromHwnd(card.hExpandCue).Move(, (yVis + 42))
        }

        ApplyAccordionGroupLayout(guiName, card.items, curY, off, card.expanded)
        curY += cardH + 10
    }

    TabContentH[tabNum] := curY + 4 ;  V1toV2: Invalid Index errors?, try 'TabContentH.Push(<val>)'

    DllCall("SendMessage", "Ptr", hPanel, "UInt", 0x000B, "Ptr", 1, "Ptr", 0) ; WM_SETREDRAW = TRUE
    DllCall("RedrawWindow", "Ptr", hPanel, "Ptr", 0, "Ptr", 0, "UInt", 0x0185) ; RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|RDW_UPDATENOW

    UpdateTabScrollInfo(tabNum)
}

ApplyAccordionGroupLayout(guiName, itemsArr, groupY, scrollOff, isExpanded) {
    showFlag := isExpanded ? 5 : 0 ; SW_SHOW : SW_HIDE
    for _, item in itemsArr {
        DllCall("ShowWindow", "Ptr", item.hwnd, "Int", showFlag)
        if (isExpanded)
            GuiCtrlFromHwnd(item.hwnd).Move(, (groupY + item.relY - scrollOff))
    }
}

OnToggleT1Gen:
OnToggleT1Gen()
return
OnToggleT1MoveResize:
OnToggleT1MoveResize()
return
OnToggleT1Priv:
OnToggleT1Priv()
return

OnMoveResizeSettingsChanged:
OnMoveResizeSettingsChanged()
return
OnToggleT1Tips:
OnToggleT1Tips()
return

OnToggleT2Gesture:
OnToggleT2Gesture()
return
OnToggleT2Actions:
OnToggleT2Actions()
return

OnToggleT3Target:
OnToggleT3Target()
return
OnToggleT3Behavior:
OnToggleT3Behavior()
return
OnToggleT3Auth:
OnToggleT3Auth()
return

OnToggleSysExpand:
OnToggleSysExpand()
return
OnToggleMicExpand:
OnToggleMicExpand()
return
OnToggleAotExpand:
OnToggleAotExpand()
return
OnToggleScreenOffExpand:
OnToggleScreenOffExpand()
return
OnToggleAppWinSwitchExpand:
OnToggleAppWinSwitchExpand()
return
OnToggleWinMinRestoreExpand:
OnToggleWinMinRestoreExpand()
return
OnToggleTrayExpand:
OnToggleTrayExpand()
return
OnTogglePopupBlockerExpand:
OnTogglePopupBlockerExpand()
return

UpdateTabScrollInfo(tabNum) {
    global TabScrollHwnds, TabContentH, TabScrollPos
    hPanel := TabScrollHwnds[tabNum]
    if (!hPanel)
        return

    rc := Buffer(16, 0) ; V1toV2: if 'rc' is a UTF-16 string, use 'VarSetStrCapacity(&rc, 16)' and replace all instances of 'rc.Ptr' with 'StrPtr(rc)'
    DllCall("GetClientRect", "Ptr", hPanel, "Ptr", rc.Ptr)
    viewH := NumGet(rc, 12, "Int")
    if (viewH <= 0)
        return

    scale := A_ScreenDPI / 96.0
    totalPx := Round(TabContentH[tabNum] * scale)
    maxScrollPx := (totalPx > viewH) ? (totalPx - viewH) : 0
    maxScrollLogical := Round(maxScrollPx / scale)

    if (TabScrollPos[tabNum] > maxScrollLogical)
        ScrollTabTo(tabNum, maxScrollLogical)

    posPx := Round(TabScrollPos[tabNum] * scale)
    si := Buffer(28, 0) ; V1toV2: if 'si' is a UTF-16 string, use 'VarSetStrCapacity(&si, 28)' and replace all instances of 'si.Ptr' with 'StrPtr(si)'
    NumPut("UInt", 28, si, 0)
    NumPut("UInt", 0x17, si, 4) ; SIF_ALL
    NumPut("Int", 0, si, 8)
    NumPut("Int", totalPx > 0 ? totalPx - 1 : 0, si, 12)
    NumPut("UInt", viewH, si, 16)
    NumPut("Int", posPx, si, 20)
    DllCall("SetScrollInfo", "Ptr", hPanel, "Int", 1, "Ptr", si.Ptr, "Int", 1) ; SB_VERT = 1
}

ScrollTabTo(tabNum, newLogicalPos) {
    global TabScrollHwnds, TabContentH, TabScrollPos
    hPanel := TabScrollHwnds[tabNum]
    if (!hPanel)
        return

    rc := Buffer(16, 0) ; V1toV2: if 'rc' is a UTF-16 string, use 'VarSetStrCapacity(&rc, 16)' and replace all instances of 'rc.Ptr' with 'StrPtr(rc)'
    DllCall("GetClientRect", "Ptr", hPanel, "Ptr", rc.Ptr)
    viewH := NumGet(rc, 12, "Int")
    scale := A_ScreenDPI / 96.0
    totalPx := Round(TabContentH[tabNum] * scale)
    maxLogical := (totalPx > viewH) ? Round((totalPx - viewH) / scale) : 0

    if (newLogicalPos < 0)
        newLogicalPos := 0
    if (newLogicalPos > maxLogical)
        newLogicalPos := maxLogical

    if (newLogicalPos = TabScrollPos[tabNum])
        return

    oldPx := Round(TabScrollPos[tabNum] * scale)
    newPx := Round(newLogicalPos * scale)
    deltaPx := oldPx - newPx
    TabScrollPos[tabNum] := newLogicalPos ;  V1toV2: Invalid Index errors?, try 'TabScrollPos.Push(<val>)'

    DllCall("ScrollWindowEx", "Ptr", hPanel, "Int", 0, "Int", deltaPx, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0x0007) ; SW_SCROLLCHILDREN|SW_INVALIDATE|SW_ERASE
    DllCall("RedrawWindow", "Ptr", hPanel, "Ptr", 0, "Ptr", 0, "UInt", 0x0185) ; RDW_INVALIDATE|RDW_ERASE|RDW_ALLCHILDREN|RDW_UPDATENOW

    si := Buffer(28, 0) ; V1toV2: if 'si' is a UTF-16 string, use 'VarSetStrCapacity(&si, 28)' and replace all instances of 'si.Ptr' with 'StrPtr(si)'
    NumPut("UInt", 28, si, 0)
    NumPut("UInt", 0x04, si, 4) ; SIF_POS
    NumPut("Int", newPx, si, 20)
    DllCall("SetScrollInfo", "Ptr", hPanel, "Int", 1, "Ptr", si.Ptr, "Int", 1)
}

OnShortcutsVScroll(wParam, lParam, msg, hwnd) {
    global TabScrollHwndToNum, TabScrollPos
    if (!IsObject(TabScrollHwndToNum) || !TabScrollHwndToNum.Has(hwnd))
        return
    tabNum := TabScrollHwndToNum[hwnd]

    sbCode := wParam & 0xFFFF
    scale := A_ScreenDPI / 96.0
    rc := Buffer(16, 0) ; V1toV2: if 'rc' is a UTF-16 string, use 'VarSetStrCapacity(&rc, 16)' and replace all instances of 'rc.Ptr' with 'StrPtr(rc)'
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rc.Ptr)
    pageLogical := Round(NumGet(rc, 12, "Int") / scale)

    newPos := TabScrollPos[tabNum]
    if (sbCode = 0)        ; SB_LINEUP
        newPos -= 24
    else if (sbCode = 1)   ; SB_LINEDOWN
        newPos += 24
    else if (sbCode = 2)   ; SB_PAGEUP
        newPos -= pageLogical
    else if (sbCode = 3)   ; SB_PAGEDOWN
        newPos += pageLogical
    else if (sbCode = 4 || sbCode = 5) { ; SB_THUMBPOSITION / SB_THUMBTRACK
        si := Buffer(28, 0) ; V1toV2: if 'si' is a UTF-16 string, use 'VarSetStrCapacity(&si, 28)' and replace all instances of 'si.Ptr' with 'StrPtr(si)'
        NumPut("UInt", 28, si, 0)
        NumPut("UInt", 0x10, si, 4) ; SIF_TRACKPOS
        DllCall("GetScrollInfo", "Ptr", hwnd, "Int", 1, "Ptr", si.Ptr)
        trackPx := NumGet(si, 24, "Int")
        newPos := Round(trackPx / scale)
    } else {
        return
    }
    ScrollTabTo(tabNum, newPos)
    return 0
}

OnShortcutsMouseWheel(wParam, lParam, msg, hwnd) {
    global TabScrollHwnds, TabScrollPos, currentSettingsTab
    if (currentSettingsTab < 1 || currentSettingsTab > 4)
        return
    hPanel := TabScrollHwnds[currentSettingsTab]
    if (!hPanel)
        return
    if (hwnd != hPanel && !DllCall("IsChild", "Ptr", hPanel, "Ptr", hwnd))
        return

    delta := (wParam >> 16) & 0xFFFF
    if (delta > 0x7FFF)
        delta -= 0x10000
    step := (delta > 0) ? -45 : 45
    ScrollTabTo(currentSettingsTab, TabScrollPos[currentSettingsTab] + step)
    return 0
}

; ========================================================
; CÀI ĐẶT MICROPHONE (BẮT PHÍM TẮT & ĐỒNG BỘ TRẠNG THÁI)
; ========================================================
OnToggleMicMuteEnabled:
OnToggleMicMuteEnabled()
return

OnChangeMicDelay:
OnChangeMicDelay()
return

OnToggleMicBadge:
OnToggleMicBadge()
return

OnToggleMicOsd:
OnToggleMicOsd()
return

OnChangeMicOsdDuration:
OnChangeMicOsdDuration()
return

OnTestMicOsd:
OnTestMicOsd()
return

OnSaveMicSettings:
OnSaveMicSettings()
return

OnSelectMicDevice:
OnSelectMicDevice()
return

OnRefreshMicDevices:
OnRefreshMicDevices()
return

RefreshMicDeviceDropdown() {
    global MicDeviceIdList, MicMuteAllDevices, MicTargetDeviceId, CurrentLang
    MicDeviceIdList := ["__ALL__", "__DEFAULT__"]
    listStr := L("Mic_DevAll") . "|" . L("Mic_DevDefault")
    selIdx := MicMuteAllDevices ? 1 : 2

    if ((IsSet(GetCaptureDevices) && GetCaptureDevices is Func)) {
        devs := GetCaptureDevices()
        defTag := (CurrentLang = "en") ? " (Default)" : " (Mặc định)"
        for _, d in devs {
            cleanName := StrReplace(d.name, "|", "-")
            dispName := d.isDefault ? (cleanName . defTag) : cleanName
            listStr .= "|" . dispName
            MicDeviceIdList.Push(d.id)
            if (!MicMuteAllDevices && MicTargetDeviceId != "" && d.id = MicTargetDeviceId)
                selIdx := MicDeviceIdList.Length
        }
    }

    ogcDropDownListMicDeviceChoice.Delete() ; V1toV2: Clean the list
    ogcDropDownListMicDeviceChoice.Add([listStr])
    ogcDropDownListMicDeviceChoice.Choose(selIdx)
}

UpdateMicControlsState() {
    global MicMuteEnabled, MicMuteOsdEnabled
    en := MicMuteEnabled ? 1 : 0
    osdEn := (en && MicMuteOsdEnabled) ? 1 : 0

    ogcButtonMicHotkeyBtn.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonMicPttHotkeyBtn.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcCheckboxMicPttInvert.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcEditMicReleaseDelayInput.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcMicReleaseDelayUpDown.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcDropDownListMicDeviceChoice.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonMicRefreshDevBtn.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcCheckboxMicMuteBadgeEnabled.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcCheckboxMicOsdEnabled.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcCheckboxMicBeepEnabled.%"Enable" en%() ; V1toV2: SubCommand passed as variable, check variable contents and docs

    ogcEditMicOsdDurationInput.%"Enable" osdEn%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcMicOsdDurationUpDown.%"Enable" osdEn%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcButtonMicTestOsdBtn.%"Enable" osdEn%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
}

SyncMicControlsFromState() {
    global MicMuteEnabled, MicMuteHotkey, MicPttHotkey, MicPttInvert
    global MicMuteReleaseDelay, MicMuteBadgeEnabled, MicMuteOsdEnabled, MicMuteOsdDuration, MicMuteBeepEnabled

    ogcMicMuteEnabled.Value := MicMuteEnabled
    if ((IsSet(FormatMicHotkeyText) && FormatMicHotkeyText is Func)) {
        ogcButtonMicHotkeyBtn.Text := FormatMicHotkeyText(MicMuteHotkey)
        ogcButtonMicPttHotkeyBtn.Text := FormatMicHotkeyText(MicPttHotkey)
    }
    ogcCheckboxMicPttInvert.Value := MicPttInvert
    ogcEditMicReleaseDelayInput.Value := MicMuteReleaseDelay
    RefreshMicDeviceDropdown()
    ogcCheckboxMicMuteBadgeEnabled.Value := MicMuteBadgeEnabled
    ogcCheckboxMicOsdEnabled.Value := MicMuteOsdEnabled
    ogcEditMicOsdDurationInput.Value := MicMuteOsdDuration
    ogcCheckboxMicBeepEnabled.Value := MicMuteBeepEnabled
    UpdateMicControlsState()
    UpdateShortcutsCardSummaries()
}

OnChangeMicToggleHotkey:
OnChangeMicToggleHotkey()
return

OnChangeMicPttHotkey:
OnChangeMicPttHotkey()
return

SavePickedMicToggleHotkey(newHk) {
    global MicMuteHotkey
    MicMuteHotkey := newHk
    ogcButtonMicHotkeyBtn.Text := FormatHotkeyText(MicMuteHotkey)
    if ((IsSet(RebuildTrayMenu) && RebuildTrayMenu is Func))
        RebuildTrayMenu()
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
    UpdateShortcutsCardSummaries()
}

SavePickedMicPttHotkey(newHk) {
    global MicPttHotkey
    MicPttHotkey := newHk
    ogcButtonMicPttHotkeyBtn.Text := FormatHotkeyText(MicPttHotkey)
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
    UpdateShortcutsCardSummaries()
}

;###############  V1toV2 FUNCS  ###############
PreloadSettingsGui() { ; V1toV2: Lbl->Func
    global
    if (hSettingsGui) {
        DetectHiddenWindows(true)
        guiExists := WinExist("ahk_id " . hSettingsGui)
        DetectHiddenWindows(false)
        if (guiExists)
            return
    }
    SettingsPreloadOnly := true
    ShowSettingsGui()
return
}
;##############################################
ShowSettingsGui(*) {
    SettingsGuiMain()
}

SettingsGuiMain() {
    global
    isPreload := SettingsPreloadOnly
    SettingsPreloadOnly := false

    if (hSettingsGui) {
        DetectHiddenWindows(true)
        guiExists := WinExist("ahk_id " . hSettingsGui)
        DetectHiddenWindows(false)
        if (guiExists) {
            if (isPreload)
                return
            isVisible := DllCall("IsWindowVisible", "Ptr", hSettingsGui)
            UpdateSettingsGuiControls()
            targetTab := currentSettingsTab ? currentSettingsTab : 1
            SwitchSettingsTab(targetTab, !isVisible)
            if (!isVisible) {
                Loop 4 {
                    if (TabScrollHwnds[A_Index] && TabScrollPos[A_Index] != 0)
                        ScrollTabTo(A_Index, 0)
                }
            }
            if (Settings)
                Settings.Show("w780 h520 Center")
            if (currentSettingsTab >= 1 && currentSettingsTab <= 5 && TabScrollHwnds[currentSettingsTab]) {
                SyncTabScrollPanelSize(currentSettingsTab)
                if (currentSettingsTab <= 4)
                    UpdateTabScrollInfo(currentSettingsTab)
                DllCall("RedrawWindow", "Ptr", TabScrollHwnds[currentSettingsTab], "Ptr", 0, "Ptr", 0, "UInt", 0x0185)
            }
            WinActivate("ahk_id " hSettingsGui)
            return
        }
    }

    prevBatchLines := -1
; V1toV2: Removed     SetBatchLines, -1

    if ((IsSet(LoadLockSettings) && LoadLockSettings is Func))
        LoadLockSettings()

    isCodeRevealed := 0
    SettingsTooltips := Map()
    LastSettingsTipHwnd := 0
    SidebarIconHwnds := Map()
    SidebarCtrlToIdx := Map()
    hoverSidebarTab := 0
    EnsureSettingsVectorIcons()

    Settings := Gui("-MaximizeBox -MinimizeBox", "GestureMouse - " . L("Set_Title")), hSettingsGui := Settings.Hwnd
    Settings.OnEvent("Close", SettingsGuiClose)
    Settings.OnEvent("Escape", SettingsGuiEscape)
    Settings.OnEvent("Size", SettingsGuiSize)
    Settings.BackColor := "f2f2f2"
    DllCall("SendMessage", "Ptr", hSettingsGui, "UInt", 0x000B, "Ptr", 0, "Ptr", 0) ; WM_SETREDRAW = FALSE
    SetGuiYellowIcon(hSettingsGui)
    Settings.SetFont("s9.5 Norm c222222", "Segoe UI")

    aboutIcon := A_IsCompiled ? A_ScriptFullPath : (FileExist(A_ScriptDir "\image\unnamed.ico") ? (A_ScriptDir "\image\unnamed.ico") : (A_ScriptDir "\..\image\unnamed.ico"))

    ; Đọc trạng thái khởi động cùng Windows
    AutoStart := ""
    try AutoStart := RegRead("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    AutoStart := (AutoStart != "") ? 1 : 0

    ; Đọc phương pháp cuộn chuột
    ScrollStyle := ""
    try ScrollStyle := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "ScrollStyle")
    if (ScrollStyle = "" || ScrollStyle < 1 || ScrollStyle > 2) {
        ScrollStyle := 1
        RegWrite(ScrollStyle, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "ScrollStyle")
    }
    chkS1 := (ScrollStyle = 1) ? 1 : 0
    chkS2 := (ScrollStyle = 2) ? 1 : 0

    ; Đọc trạng thái ngăn tắt màn hình & ngăn Sleep khi khóa (chỉ dùng cho Khóa phím/chuột & Focus Lock)
    valLegacyDisableSleep := ""
    try valLegacyDisableSleep := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "DisableAutoLockScreen")
    valScreenOff := ""
    try valScreenOff := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventScreenOff")
    preventScreenOff := (valScreenOff != "") ? (valScreenOff ? 1 : 0) : 0
    valSleep := ""
    try valSleep := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleep")
    if (valSleep != "")
        preventSleep := valSleep ? 1 : 0
    else
        preventSleep := (valLegacyDisableSleep != "") ? (valLegacyDisableSleep ? 1 : 0) : 1
    valSleepUnlim := ""
    try valSleepUnlim := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleepUnlimited")
    preventSleepUnlimited := (valSleepUnlim != "") ? (valSleepUnlim ? 1 : 0) : 1
    valSleepHrs := ""
    try valSleepHrs := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleepHours")
    preventSleepHours := (valSleepHrs != "" && valSleepHrs >= 0 && valSleepHrs <= 24) ? (Number(valSleepHrs)) : 0
    valSleepMins := ""
    try valSleepMins := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleepMinutes")
    preventSleepMinutes := (valSleepMins != "" && valSleepMins >= 0 && valSleepMins <= 59) ? (Number(valSleepMins)) : 30

    ; Danh sách phút tự động khóa khi rảnh rỗi (Idle)
    if (CurrentLang = "en") {
        idleMinutesList := "1 min|3 mins|5 mins|10 mins|15 mins|30 mins|60 mins"
    } else {
        idleMinutesList := "1 phút|3 phút|5 phút|10 phút|15 phút|30 phút|60 phút"
    }
    selIdleIdx := GetIdleMinuteIndex(autoLockIdleMinutes)

    ; Xác định đặc quyền hệ thống (Admin / UIAccess / Standard)
    hasPriv := A_IsAdmin ? "Admin" : ((IsSet(HasUIAccessOrAdmin) && HasUIAccessOrAdmin is Func) && HasUIAccessOrAdmin() ? "UIAccess" : "Standard")

    ; ========================================================
    ; SIDEBAR ĐIỀU HƯỚNG BÊN TRÁI (GỌN SẠCH, KHÔNG LOGO/VERSION)
    ; ========================================================
    AddSidebarNav(1, 16,  "⚙️", L("Nav_General"))
    AddSidebarNav(2, 56,  "🖱️", L("Nav_ScrollAndGesture"))
    AddSidebarNav(3, 96,  "🔒", L("Nav_Lock"))
    AddSidebarNav(4, 136, "⌨️", L("Nav_Shortcuts"))
    AddSidebarNav(5, 176, "ℹ️", L("Nav_About"))

    ; Đăng ký tô màu Card trước khi dựng các tab (MaxThreads=10 tránh rớt thông điệp khi cuộn nhanh)
    OnMessage(0x138, WM_CTLCOLORSTATIC_SETTINGS, 10)

    ; Dựng các Tab 1-4 theo kiến trúc Card cuộn dọc thống nhất, Tab 5 dùng Child GUI tĩnh
    TabScrollNames := ["Tab1Scroll", "Tab2Scroll", "Tab3Scroll", "ShortcutsScroll", "Tab5Panel"]
    TabScrollHwnds := [0, 0, 0, 0, 0]
    TabScrollHwndToNum := Map()
    TabCards := [[], [], [], []]
    TabScrollPos := [0, 0, 0, 0, 0]
    TabContentH := [0, 0, 0, 0, 0]
    TabStaticColors := [{}, {}, {}, {}]

    isSettingsBuilding := 1
    BuildTab1ScrollPanel(AutoStart, hasPriv)
    BuildTab2ScrollPanel(chkS1, chkS2)
    BuildTab3ScrollPanel(idleMinutesList, selIdleIdx, preventScreenOff, preventSleep)
    BuildShortcutsScrollPanel(aboutIcon)
    BuildTab5Panel()
    isSettingsBuilding := 0

    ; Khởi tạo trạng thái Enable/Disable của control
    ogcautoLockIdleMinutesChoice.%"Enable" autoLockIdleEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    UpdatePreventSleepControlsState()
    UpdateLockAuthControlsState(windowsLogonOnly)
    ogcAOTHotkeyBtn.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAOTBorderEnabled.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAOTUnpinAllBtn.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcScreenOffHotkeyBtn.%"Enable" ScreenOffEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchBackHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchShowPreview.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinimizeHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinRestoreHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinRestoreTrackManual.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    UpdateMicControlsState()

    ; Khởi tạo hiển thị tab hiện tại với background sidebar được tô màu
    SwitchSettingsTab(currentSettingsTab ? currentSettingsTab : 1, true)

    ; Đăng ký theo dõi hover, cuộn dọc & lăn chuột cho vùng nội dung
    OnMessage(0x200, WM_MOUSEMOVE_SETTINGS)
    OnMessage(0x115, OnShortcutsVScroll)
    OnMessage(0x20A, OnShortcutsMouseWheel)

    DllCall("SendMessage", "Ptr", hSettingsGui, "UInt", 0x000B, "Ptr", 1, "Ptr", 0) ; WM_SETREDRAW = TRUE
; V1toV2: Removed     SetBatchLines, %prevBatchLines%

    ; Khi preload nền: Show với Hide để AHK tính sẵn kích thước w780 h520 & vị trí Center
    ; Khi mở trực tiếp: hiển thị ngay lập tức
    if (isPreload)
    {
        Settings.Title := "GestureMouse - " . L("Set_Title")
        Settings.Show("Hide w780 h520 Center")
    }
    else
    {
        Settings.Title := "GestureMouse - " . L("Set_Title")
        Settings.Show("w780 h520 Center")
    }
    if (currentSettingsTab >= 1 && currentSettingsTab <= 5 && TabScrollHwnds[currentSettingsTab]) {
        SyncTabScrollPanelSize(currentSettingsTab)
        if (currentSettingsTab <= 4)
            UpdateTabScrollInfo(currentSettingsTab)
        if (!isPreload) {
            DllCall("RedrawWindow", "Ptr", hSettingsGui, "Ptr", 0, "Ptr", 0, "UInt", 0x0185)
            DllCall("RedrawWindow", "Ptr", TabScrollHwnds[currentSettingsTab], "Ptr", 0, "Ptr", 0, "UInt", 0x0185)
        }
    }
return
}
;##############################################
CheckSidebarHoverLeave() { ; V1toV2: Lbl->Func
    global
    if (!hoverSidebarTab) {
        SetTimer(CheckSidebarHoverLeave,0)
        return
    }
    MouseGetPos(, , &idUnderMouse)
    if (!hSettingsGui || idUnderMouse != hSettingsGui || GetSidebarTabAtCursor() != hoverSidebarTab) {
        SetSidebarHover(0)
    }
return
}
;##############################################
CheckSettingsTooltipLeave() { ; V1toV2: Lbl->Func
    global
    MouseGetPos(, , &idUnderMouse, &ctrlUnderMouse, 2)
    if (!hSettingsGui || idUnderMouse != hSettingsGui || !SettingsTooltips.Has(ctrlUnderMouse)) {
        ClearSettingsTooltip()
    }
return
}
;##############################################
OnNav1() { ; V1toV2: Lbl->Func
    global
    SwitchSettingsTab(1)
return
}
;##############################################
OnNav2() { ; V1toV2: Lbl->Func
    global
    SwitchSettingsTab(2)
return
}
;##############################################
OnNav3() { ; V1toV2: Lbl->Func
    global
    SwitchSettingsTab(3)
return
}
;##############################################
OnNav4() { ; V1toV2: Lbl->Func
    global
    SwitchSettingsTab(4)
return
}
;##############################################
OnNav5() { ; V1toV2: Lbl->Func
    global
    SwitchSettingsTab(5)
return
}
;##############################################
ToggleRevealCode(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    isCodeRevealed := !isCodeRevealed
    if (isCodeRevealed) {
        ogcUnlockCodeDisplay.Opt("-Password")
    } else {
        ogcUnlockCodeDisplay.Opt("+Password")
    }
    UpdateRevealButtonVisual(isCodeRevealed)
    ogcUnlockCodeDisplay.Value := UNLOCK_KEYWORD
return
}
;##############################################
OpenChangeCodeGui(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if (hChangeCodeGui && WinExist("ahk_id " . hChangeCodeGui)) {
        WinActivate("ahk_id " hChangeCodeGui)
        return
    }

    Settings.Opt("-Disabled")
    ChangeCodeGui := Gui("+Owner" . hSettingsGui . " +AlwaysOnTop -MaximizeBox -MinimizeBox", L("Lock_ChangeCodeTitle")), hChangeCodeGui := ChangeCodeGui.Hwnd
    SetGuiYellowIcon(hChangeCodeGui)
    ChangeCodeGui.SetFont("s9.5 Norm c222222", "Segoe UI")

    ChangeCodeGui.Add("GroupBox", "x15 y12 w350 h125", L("Lock_ChangeCodeTitle"))
    ChangeCodeGui.Add("Text", "x30 y42 w130", L("Lock_NewCode"))
    ogcEditNewUnlockCodeInput := ChangeCodeGui.Add("Edit", "x165 y39 w180 h24 Password vNewUnlockCodeInput")
    ChangeCodeGui.Add("Text", "x30 y80 w130", L("Lock_ConfirmCode"))
    ogcEditConfirmUnlockCodeInput := ChangeCodeGui.Add("Edit", "x165 y77 w180 h24 Password vConfirmUnlockCodeInput")

    ChangeCodeGui.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcButtonLSet_Apply := ChangeCodeGui.Add("Button", "x145 y150 w105 h30 Default", L("Set_Apply"))
    ogcButtonLSet_Apply.OnEvent("Click", SubmitChangeCode.Bind("Normal"))
    ogcButtonLLock_PassCancel := ChangeCodeGui.Add("Button", "x260 y150 w105 h30", L("Lock_PassCancel"))
    ogcButtonLLock_PassCancel.OnEvent("Click", CloseChangeCodeGui.Bind("Normal"))

    ChangeCodeGui.Title := L("Lock_ChangeCodeTitle")
    ChangeCodeGui.Show("w380 h192 Center")
return
}
;##############################################
SubmitChangeCode(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ChangeCodeGui.Submit(0)
    Try ConfirmUnlockCodeInput := oSaved.ConfirmUnlockCodeInput
    Try NewUnlockCodeInput := oSaved.NewUnlockCodeInput
    if (NewUnlockCodeInput = "") {
        MsgBox(L("Lock_CodeEmpty"), "GestureMouse", 48)
        ogcEditNewUnlockCodeInput.Focus()
        return
    }
    if !(NewUnlockCodeInput == ConfirmUnlockCodeInput) {
        MsgBox(L("Lock_CodeMismatch"), "GestureMouse", 48)
        ogcEditConfirmUnlockCodeInput.Value := ""
        ogcEditConfirmUnlockCodeInput.Focus()
        return
    }

    ; Cập nhật mã mở khóa thành công
    UNLOCK_KEYWORD := NewUnlockCodeInput
    KEYWORD_LENGTH := StrLen(UNLOCK_KEYWORD)
    RegWrite(UNLOCK_KEYWORD, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "UnlockKeyword")

    ; Cập nhật hiển thị trên GUI Settings
    ogcUnlockCodeDisplay.Value := UNLOCK_KEYWORD

    MsgBox(L("Lock_CodeSuccess"), "GestureMouse", "64 T1.2")
    CloseChangeCodeGui() ; V1toV2: Gosub
return
}
;##############################################
CloseChangeCodeGui(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
ChangeCodeGuiEscape()
}
;##############################################
ChangeCodeGuiEscape() { ; V1toV2: Lbl->Func
    global
    if (hSettingsGui && WinExist("ahk_id " . hSettingsGui))
        Settings.Opt("-Disabled")
    if (hChangeCodeGui && WinExist("ahk_id " . hChangeCodeGui)) {
        Try ChangeCodeGui.Destroy()
        hChangeCodeGui := 0
    }
    if (hSettingsGui && WinExist("ahk_id " . hSettingsGui))
        WinActivate("ahk_id " hSettingsGui)
return
}
;##############################################
ActionOpenLockCenter(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if ((IsSet(OpenLockCenterFromUI) && OpenLockCenterFromUI is Func))
        OpenLockCenterFromUI()
return
}
;##############################################
ActionFocusLockFromSettings(*) {
    global Settings
    if (Settings)
        Settings.Hide()
    Sleep(150)
    if (IsSet(TriggerFocusLockDirect) && TriggerFocusLockDirect is Func)
        TriggerFocusLockDirect(WinExist("A"))
}
;##############################################
OnToggleIdleCheck(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := Tab3Scroll.Submit(0)
    ogcautoLockIdleMinutesChoice.%"Enable" autoLockIdleEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    SaveShowSettingsGui()
return
}
;##############################################
OnTogglePreventSleep(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := Tab3Scroll.Submit(0)
    UpdatePreventSleepControlsState()
    SaveShowSettingsGui()
return
}
;##############################################
OnChangePreventSleepTime(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if (isSettingsBuilding)
        return
    oSaved := Tab3Scroll.Submit(0)
    if (preventSleepHours = "" || preventSleepMinutes = "")
        return
    SaveShowSettingsGui()
return
}
;##############################################
OnSelectUnlockModeCustom(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    windowsLogonOnly := 0
    UpdateLockAuthControlsState(0)
    SaveShowSettingsGui()
return
}
;##############################################
OnSelectUnlockModeWinOnly(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    windowsLogonOnly := 1
    UpdateLockAuthControlsState(1)
    SaveShowSettingsGui()
return
}
;##############################################
OnLangRadio(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := Tab1Scroll.Submit(0)
    if (LangVI && CurrentLang != "vi") {
        SetLanguage("vi")
    } else if (LangEN && CurrentLang != "en") {
        SetLanguage("en")
    }
return
}
;##############################################
RefreshSettingsGui() { ; V1toV2: Lbl->Func
    global
    if (hSettingsGui) {
        DetectHiddenWindows(true)
        isVis := WinExist("ahk_id " . hSettingsGui) && DllCall("IsWindowVisible", "Ptr", hSettingsGui)
        Try Settings.Destroy()
        hSettingsGui := 0
        DetectHiddenWindows(false)
        if (isVis)
            ShowSettingsGui()
    }
return
}
;##############################################
OnToggleGestureCheckbox(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := Tab2Scroll.Submit(0)
    if (GestureEnabled != GestureScrollEnabled) {
        ToggleGestureScroll()
    }
    UpdateAllCardSummaries()
return
}
;##############################################
OpenAboutFromSettings(*) {
    ShowAbout()
}
;##############################################
SaveSettings(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
Save()
}
;##############################################
Save() { ; V1toV2: Lbl->Func
    global
    ; Lấy giá trị hiện tại từ GUI mà không đóng GUI
    oSaved := Tab1Scroll.Submit(0)
    oSaved := Tab2Scroll.Submit(0)
    oSaved := Tab3Scroll.Submit(0)

    ; Lưu cài đặt khởi động cùng Windows
    if (AutoStart) {
        RegWrite(A_ScriptFullPath, "REG_SZ", "HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    } else {
        RegDelete("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run", "GestureMouse")
    }

    ; Xác định và lưu ScrollStyle
    ScrollStyle := ScrollStyle1 ? 1 : 2
    RegWrite(ScrollStyle, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "ScrollStyle")

    ; Lưu trạng thái thiết bị khóa
    lockKeyboardEnabled := lockKeyboardEnabled ? 1 : 0
    mouseLockEnabled    := mouseLockEnabled ? 1 : 0
    lockMouseClick      := mouseLockEnabled

    RegWrite(lockKeyboardEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "LockKeyboard")
    RegWrite(mouseLockEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "mouseLockEnabled")
    RegWrite(lockMouseClick, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "LockMouseClick")

    if ((IsSet(RefreshLockCenterDeviceIcons) && RefreshLockCenterDeviceIcons is Func))
        RefreshLockCenterDeviceIcons()

    ; Lưu Tự động khóa khi không dùng máy (Idle)
    autoLockIdleEnabled := autoLockIdleEnabled ? 1 : 0
    RegWrite(autoLockIdleEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AutoLockIdleEnabled")
    if (RegExMatch(autoLockIdleMinutesChoice, "(\d+)", &mIdle))
        autoLockIdleMinutes := mIdle[1]
    else
        autoLockIdleMinutes := 5
    RegWrite(autoLockIdleMinutes, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AutoLockIdleMinutes")

    if ((IsSet(InitAutoLockTimer) && InitAutoLockTimer is Func))
        InitAutoLockTimer()

    ; Lưu tùy chọn chỉ dùng Windows Logon & yêu cầu mã khi chỉnh sửa hẹn giờ
    windowsLogonOnly := UnlockModeWinOnly ? 1 : 0
    RegWrite(windowsLogonOnly, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "WindowsLogonOnly")

    requireCodeForTimerEdit := requireCodeForTimerEdit ? 1 : 0
    RegWrite(requireCodeForTimerEdit, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "RequireCodeForTimerEdit")

    ; Lưu trạng thái ngăn tắt màn hình, ngăn Sleep & thông báo khi khóa
    preventScreenOff := preventScreenOff ? 1 : 0
    preventSleep := preventSleep ? 1 : 0
    preventSleepUnlimited := preventSleepUnlimited ? 1 : 0
    preventSleepHours := (preventSleepHours != "" && preventSleepHours >= 0) ? Floor(preventSleepHours) : 0
    if (preventSleepHours > 24)
        preventSleepHours := 24
    preventSleepMinutes := (preventSleepMinutes != "" && preventSleepMinutes >= 0) ? Floor(preventSleepMinutes) : 0
    if (preventSleepMinutes > 59)
        preventSleepMinutes := 59
    alwaysShowLockToast := alwaysShowLockToast ? 1 : 0
    RegWrite(preventScreenOff, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventScreenOff")
    RegWrite(preventSleep, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleep")
    RegWrite(preventSleepUnlimited, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleepUnlimited")
    RegWrite(preventSleepHours, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleepHours")
    RegWrite(preventSleepMinutes, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PreventSleepMinutes")
    RegWrite(alwaysShowLockToast, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AlwaysShowLockToast")
    if ((IsSet(ApplyLockPowerPolicy) && ApplyLockPowerPolicy is Func))
        ApplyLockPowerPolicy()

    ; Cập nhật tray tip
    fnTip := "UpdateTrayTip"
    if (IsFunc(fnTip))
        %fnTip%()
    UpdateAllCardSummaries()
return
}
;##############################################
OnToggleAOTEnabled() { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    AOTEnabled := AOTEnabled ? 1 : 0
    RegWrite(AOTEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTEnabled")
    ogcAOTHotkeyBtn.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAOTBorderEnabled.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAOTUnpinAllBtn.%"Enable" AOTEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    if ((IsSet(ApplyAOTHotkey) && ApplyAOTHotkey is Func))
        ApplyAOTHotkey()
    if (!AOTEnabled && (IsSet(UnpinAllAlwaysOnTop) && UnpinAllAlwaysOnTop is Func))
        UnpinAllAlwaysOnTop()
    UpdateShortcutsCardSummaries()
return
}
;##############################################
OnToggleAOTBorder(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    AOTBorderEnabled := AOTBorderEnabled ? 1 : 0
    RegWrite(AOTBorderEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AOTBorderEnabled")
    if ((IsSet(RefreshAllAOTBorders) && RefreshAllAOTBorders is Func))
        RefreshAllAOTBorders()
return
}
;##############################################
OnUnpinAllAOT(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if ((IsSet(UnpinAllAlwaysOnTop) && UnpinAllAlwaysOnTop is Func))
        UnpinAllAlwaysOnTop()
return
}
;##############################################
OnChangeAOTHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global AOTHotkey
    ShowHotkeyPickerDialog({id: "aot"
        , title: L("AOT_ChangeHotkeyBtn")
        , prompt: L("AOT_HotkeyPrompt")
        , current: AOTHotkey
        , default: "^!t"
        , allowSingleModifier: false
        , allowMouse: true
        , allowClear: true
        , onSave: SavePickedAOTHotkey})
return
}
;##############################################
OnToggleScreenOffEnabled() { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    ScreenOffEnabled := ScreenOffEnabled ? 1 : 0
    ogcScreenOffHotkeyBtn.%"Enable" ScreenOffEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchBackHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchShowPreview.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinimizeHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinRestoreHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinRestoreTrackManual.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    if ((IsSet(SaveScreenOffSettings) && SaveScreenOffSettings is Func))
        SaveScreenOffSettings()
    if ((IsSet(ApplyScreenOffHotkey) && ApplyScreenOffHotkey is Func))
        ApplyScreenOffHotkey()
    if ((IsSet(RebuildTrayMenu) && RebuildTrayMenu is Func))
        RebuildTrayMenu()
    UpdateShortcutsCardSummaries()
return
}
;##############################################
OnTogglePopupBlockerEnabled() { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    PopupBlockerEnabled := PopupBlockerEnabled ? 1 : 0
    if ((IsSet(SavePopupBlockerSettings) && SavePopupBlockerSettings is Func))
        SavePopupBlockerSettings()
    if ((IsSet(ApplyPopupBlockerState) && ApplyPopupBlockerState is Func))
        ApplyPopupBlockerState()
    if ((IsSet(RebuildTrayMenu) && RebuildTrayMenu is Func))
        RebuildTrayMenu()
    if ((IsSet(UpdateTrayTip) && UpdateTrayTip is Func))
        UpdateTrayTip()
    UpdateShortcutsCardSummaries()
return
}
;##############################################
OnOpenPopupBlockerMgr(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if ((IsSet(OpenPopupBlockerGui) && OpenPopupBlockerGui is Func))
        OpenPopupBlockerGui()
return
}
;##############################################
OnQuickPickPopupTarget(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if ((IsSet(StartPopupWindowPicker) && StartPopupWindowPicker is Func))
        StartPopupWindowPicker("quick")
return
}
;##############################################
OnChangePopupPickHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global PopupPickHotkey
    ShowHotkeyPickerDialog({id: "popuppick"
        , title: L("Popup_ChangeHotkeyBtn")
        , prompt: L("Popup_HotkeyPrompt")
        , current: PopupPickHotkey
        , default: "^!p"
        , allowSingleModifier: false
        , allowMouse: true
        , allowClear: true
        , onSave: SavePickedPopupPickHotkey})
return
}
;##############################################
OnChangeScreenOffHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global ScreenOffHotkey
    ShowHotkeyPickerDialog({id: "screenoff"
        , title: L("ScreenOff_ChangeHotkeyBtn")
        , prompt: L("ScreenOff_HotkeyPrompt")
        , current: ScreenOffHotkey
        , default: "#!s"
        , allowSingleModifier: false
        , allowMouse: true
        , allowClear: true
        , onSave: SavePickedScreenOffHotkey})
return
}
;##############################################
OnTestScreenOff(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if ((IsSet(TurnOffMonitor) && TurnOffMonitor is Func))
        TurnOffMonitor(false)
return
}
;##############################################
OnToggleAppWinSwitchEnabled() { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    AppWinSwitchEnabled := AppWinSwitchEnabled ? 1 : 0
    RegWrite(AppWinSwitchEnabled, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchEnabled")
    ogcAppWinSwitchHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchBackHotkeyBtn.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcAppWinSwitchShowPreview.%"Enable" AppWinSwitchEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinimizeHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinRestoreHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinRestoreTrackManual.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    if ((IsSet(ApplyAppWindowSwitcherHotkeys) && ApplyAppWindowSwitcherHotkeys is Func))
        ApplyAppWindowSwitcherHotkeys()
    UpdateShortcutsCardSummaries()
return
}
;##############################################
OnToggleAppWinSwitchPreview(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    AppWinSwitchShowPreview := AppWinSwitchShowPreview ? 1 : 0
    RegWrite(AppWinSwitchShowPreview, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AppWinSwitchShowPreview")
return
}
;##############################################
OnChangeAppWinSwitchFwdHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global AppWinSwitchHotkey
    ShowHotkeyPickerDialog({id: "appwinswitch_fwd"
        , title: L("AWS_ChangeFwdBtn")
        , prompt: L("AWS_HotkeyPrompt")
        , current: AppWinSwitchHotkey
        , default: "!vkC0"
        , allowSingleModifier: false
        , allowMouse: false
        , allowClear: true
        , onSave: SavePickedAppWinSwitchFwdHotkey})
return
}
;##############################################
OnChangeAppWinSwitchBackHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global AppWinSwitchBackHotkey
    ShowHotkeyPickerDialog({id: "appwinswitch_back"
        , title: L("AWS_ChangeBackBtn")
        , prompt: L("AWS_HotkeyPrompt")
        , current: AppWinSwitchBackHotkey
        , default: "!+vkC0"
        , allowSingleModifier: false
        , allowMouse: false
        , allowClear: true
        , onSave: SavePickedAppWinSwitchBackHotkey})
return
}
;##############################################
OnToggleWinMinRestoreEnabled() { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    WinMinRestoreEnabled := WinMinRestoreEnabled ? 1 : 0
    ogcWinMinimizeHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinRestoreHotkeyBtn.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    ogcWinMinRestoreTrackManual.%"Enable" WinMinRestoreEnabled%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    if ((IsSet(SaveMinimizeRestoreSettings) && SaveMinimizeRestoreSettings is Func))
        SaveMinimizeRestoreSettings()
    if ((IsSet(ApplyMinimizeRestoreHotkeys) && ApplyMinimizeRestoreHotkeys is Func))
        ApplyMinimizeRestoreHotkeys()
    if ((IsSet(UpdateMinimizeRestoreHook) && UpdateMinimizeRestoreHook is Func))
        UpdateMinimizeRestoreHook()
    UpdateShortcutsCardSummaries()
return
}
;##############################################
OnToggleWinMinRestoreTrackManual(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    WinMinRestoreTrackManual := WinMinRestoreTrackManual ? 1 : 0
    if ((IsSet(SaveMinimizeRestoreSettings) && SaveMinimizeRestoreSettings is Func))
        SaveMinimizeRestoreSettings()
    if ((IsSet(UpdateMinimizeRestoreHook) && UpdateMinimizeRestoreHook is Func))
        UpdateMinimizeRestoreHook()
return
}
;##############################################
OnChangeWinMinimizeHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global WinMinimizeHotkey
    ShowHotkeyPickerDialog({id: "winmin"
        , title: L("WMR_ChangeMinBtn")
        , prompt: L("WMR_HotkeyPrompt")
        , current: WinMinimizeHotkey
        , default: "#!Down"
        , allowSingleModifier: false
        , allowMouse: true
        , allowClear: true
        , onSave: SavePickedWinMinimizeHotkey})
return
}
;##############################################
OnChangeWinRestoreHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global WinRestoreHotkey
    ShowHotkeyPickerDialog({id: "winrestore"
        , title: L("WMR_ChangeRestoreBtn")
        , prompt: L("WMR_HotkeyPrompt")
        , current: WinRestoreHotkey
        , default: "#!Up"
        , allowSingleModifier: false
        , allowMouse: true
        , allowClear: true
        , onSave: SavePickedWinRestoreHotkey})
return
}
;##############################################
OpenGitHubLink(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    Run("https://github.com/ngtrian/GestureMouse/releases")
return
}
;##############################################
OnAboutLinkClick(ctrl, id, href, *) {
    if (href != "")
        try Run(href)
}
;##############################################
SettingsGuiClose(*) { ; V1toV2: Lbl->Func
global
SettingsGuiEscape()
}
;##############################################
SettingsGuiEscape(*) { ; V1toV2: Lbl->Func
    global
    ClearSettingsTooltip()
    SetSidebarHover(0)
    ; Tự động lưu tất cả thiết lập trước khi đóng
    SaveShowSettingsGui()

    if (hChangeCodeGui && WinExist("ahk_id " . hChangeCodeGui)) {
        Try ChangeCodeGui.Destroy()
        hChangeCodeGui := 0
    }
    if (hExcludedGui && WinExist("ahk_id " . hExcludedGui) && (IsSet(CloseExcludedGui) && CloseExcludedGui is Func)) {
        fnCloseEx := "CloseExcludedGui"
        %fnCloseEx%()
    }
    if (hWhitelistGui && WinExist("ahk_id " . hWhitelistGui)) {
        Try WhitelistGui.Destroy()
        hWhitelistGui := 0
    }
    if (hLockOpt && WinExist("ahk_id " . hLockOpt)) {
        Try LockOptions.Destroy()
        hLockOpt := 0
    }
    ; Ẩn giao diện Settings thay vì Destroy để lần sau mở tức thì (Singleton GUI)
    Settings.Hide()
return
}
;##############################################
OpenWhitelistGui(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if (hWhitelistGui && WinExist("ahk_id " . hWhitelistGui)) {
        WinActivate("ahk_id " hWhitelistGui)
        return
    }

    Settings.Opt("-Disabled")
    WhitelistGui := Gui("+Owner" . hSettingsGui . " +AlwaysOnTop -MaximizeBox -MinimizeBox", L("Lock_WhitelistTitle")), hWhitelistGui := WhitelistGui.Hwnd
    SetGuiYellowIcon(hWhitelistGui)
    WhitelistGui.SetFont("s9.5 Norm c222222", "Segoe UI")

    WhitelistGui.Add("GroupBox", "x15 y12 w430 h215", L("Lock_AllowGroup"))
    ogcCheckboxwl_allowMouseMove := WhitelistGui.Add("Checkbox", "x30 y38 w400 vwl_allowMouseMove Checked" . allowMouseMove, L("Lock_AllowMouseMove"))
    ogcCheckboxwl_allowMouseWheel := WhitelistGui.Add("Checkbox", "x30 y70 w400 vwl_allowMouseWheel Checked" . allowMouseWheel, L("Lock_AllowMouseWheel"))
    ogcCheckboxwl_allowSpace := WhitelistGui.Add("Checkbox", "x30 y102 w400 vwl_allowSpace Checked" . allowSpace, L("Lock_AllowSpace"))
    ogcCheckboxwl_allowMedia := WhitelistGui.Add("Checkbox", "x30 y134 w400 vwl_allowMedia Checked" . allowMedia, L("Lock_AllowMedia"))
    ogcCheckboxwl_allowNav := WhitelistGui.Add("Checkbox", "x30 y166 w400 vwl_allowNav Checked" . allowNav, L("Lock_AllowNav"))

    WhitelistGui.SetFont("s8.5 Norm c777777", "Segoe UI")
    WhitelistGui.Add("Text", "x15 y235 w430", L("Lock_WhitelistTip"))

    WhitelistGui.SetFont("s9.5 Norm c222222", "Segoe UI")
    ogcButtonLSet_Apply := WhitelistGui.Add("Button", "x225 y265 w110 h30 Default", L("Set_Apply"))
    ogcButtonLSet_Apply.OnEvent("Click", ApplyWhitelist.Bind("Normal"))
    ogcButtonLSet_Close := WhitelistGui.Add("Button", "x345 y265 w100 h30", L("Set_Close"))
    ogcButtonLSet_Close.OnEvent("Click", CloseWhitelistGui.Bind("Normal"))

    WhitelistGui.Title := L("Lock_WhitelistTitle")
    WhitelistGui.Show("w460 h308 Center")
return
}
;##############################################
ApplyWhitelist(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := WhitelistGui.Submit(0)
    Try wl_allowMedia := oSaved.wl_allowMedia
    Try wl_allowMouseMove := oSaved.wl_allowMouseMove
    Try wl_allowMouseWheel := oSaved.wl_allowMouseWheel
    Try wl_allowNav := oSaved.wl_allowNav
    Try wl_allowSpace := oSaved.wl_allowSpace
    allowMouseMove  := wl_allowMouseMove ? 1 : 0
    allowMouseWheel := wl_allowMouseWheel ? 1 : 0
    allowSpace      := wl_allowSpace ? 1 : 0
    allowMedia      := wl_allowMedia ? 1 : 0
    allowNav        := wl_allowNav ? 1 : 0

    RegWrite(allowMouseMove, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AllowMouseMove")
    RegWrite(allowMouseWheel, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AllowMouseWheel")
    RegWrite(allowSpace, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AllowSpace")
    RegWrite(allowMedia, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AllowMedia")
    RegWrite(allowNav, "REG_DWORD", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AllowNav")

    CloseWhitelistGui() ; V1toV2: Gosub
return
}
;##############################################
CloseWhitelistGui(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
WhitelistGuiEscape()
}
;##############################################
WhitelistGuiEscape() { ; V1toV2: Lbl->Func
    global
    if (hSettingsGui && WinExist("ahk_id " . hSettingsGui))
        Settings.Opt("-Disabled")
    if (hWhitelistGui && WinExist("ahk_id " . hWhitelistGui)) {
        Try WhitelistGui.Destroy()
        hWhitelistGui := 0
    }
    if (hSettingsGui && WinExist("ahk_id " . hSettingsGui))
        WinActivate("ahk_id " hSettingsGui)
return
}
;##############################################
SettingsGuiSize(thisGui:="", MinMax:="", A_GuiWidth:="", A_GuiHeight:="") { ; V1toV2: Lbl->Func
    global
    if (A_EventInfo = 1) ; Đang thu nhỏ (Minimize)
        return
    HandleSettingsGuiResize(A_GuiWidth, A_GuiHeight)
return
}
;##############################################
OnClickCardOnLabel(*) {
    global ShortcutsOnLabelMap
    MouseGetPos(, , , &hClickedOnLbl, 2)
    if (IsObject(ShortcutsOnLabelMap) && ShortcutsOnLabelMap.Has(hClickedOnLbl)) {
        info := ShortcutsOnLabelMap[hClickedOnLbl]
        info.chk.Value := info.chk.Value ? 0 : 1
        fn := info.gLabel
        %fn%()
    }
}
;##############################################
OnToggleT1Gen() { ; V1toV2: Lbl->Func
    global
    ToggleCard(1, "t1_gen")
return
}
;##############################################
OnToggleT1MoveResize() { ; V1toV2: Lbl->Func
    global
    ToggleCard(1, "t1_moveresize")
return
}
;##############################################
OnToggleT1Priv() { ; V1toV2: Lbl->Func
    global
    ToggleCard(1, "t1_priv")
return
}
;##############################################
OnMoveResizeSettingsChanged(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := Tab1Scroll.Submit(0)
    Try AutoStart := oSaved.AutoStart
    Try MoveResizeEnableChk := oSaved.MoveResizeEnableChk
    Try MoveResizeGameModeChk := oSaved.MoveResizeGameModeChk
    Try MoveResizeOSDChk := oSaved.MoveResizeOSDChk
    Try LangEN := oSaved.LangEN
    Try LangVI := oSaved.LangVI
    Try MoveResizeModAlt := oSaved.MoveResizeModAlt
    Try MoveResizeModWin := oSaved.MoveResizeModWin
    MoveResizeEnabled := MoveResizeEnableChk ? 1 : 0
    MoveResizeModifier := MoveResizeModWin ? "Win" : "Alt"
    MoveResizeDisableGameMode := MoveResizeGameModeChk ? 1 : 0
    MoveResizeShowOSD := MoveResizeOSDChk ? 1 : 0
    SaveMoveResizeSettings()
return
}
;##############################################
OnToggleT1Tips() { ; V1toV2: Lbl->Func
    global
    ToggleCard(1, "t1_tips")
return
}
;##############################################
OnToggleT2Gesture() { ; V1toV2: Lbl->Func
    global
    ToggleCard(2, "t2_gesture")
return
}
;##############################################
OnToggleT2Actions() { ; V1toV2: Lbl->Func
    global
    ToggleCard(2, "t2_actions")
return
}
;##############################################
OnToggleT3Target() { ; V1toV2: Lbl->Func
    global
    ToggleCard(3, "t3_target")
return
}
;##############################################
OnToggleT3Behavior() { ; V1toV2: Lbl->Func
    global
    ToggleCard(3, "t3_behavior")
return
}
;##############################################
OnToggleT3Auth() { ; V1toV2: Lbl->Func
    global
    ToggleCard(3, "t3_auth")
return
}
;##############################################
OnToggleSysExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "sys")
return
}
;##############################################
OnToggleMicExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "mic")
return
}
;##############################################
OnToggleAotExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "aot")
return
}
;##############################################
OnToggleScreenOffExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "screenoff")
return
}
;##############################################
OnToggleAppWinSwitchExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "appwinswitch")
return
}
;##############################################
OnToggleWinMinRestoreExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "winminrestore")
return
}
;##############################################
OnToggleTrayExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "tray")
return
}
;##############################################
OnTogglePopupBlockerExpand() { ; V1toV2: Lbl->Func
    global
    ToggleCard(4, "popup")
return
}
;##############################################
OnToggleMicMuteEnabled() { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    Try AOTBorderEnabled := oSaved.AOTBorderEnabled
    Try AppWinSwitchShowPreview := oSaved.AppWinSwitchShowPreview
    Try MicBeepEnabled := oSaved.MicBeepEnabled
    Try MicMuteBadgeEnabled := oSaved.MicMuteBadgeEnabled
    Try MicOsdEnabled := oSaved.MicOsdEnabled
    Try MicPttInvert := oSaved.MicPttInvert
    Try WinMinRestoreTrackManual := oSaved.WinMinRestoreTrackManual
    Try MicDeviceChoice := oSaved.MicDeviceChoice
    Try MicOsdDurationInput := oSaved.MicOsdDurationInput
    Try MicReleaseDelayInput := oSaved.MicReleaseDelayInput
    Try MicOsdDurationUpDown := oSaved.MicOsdDurationUpDown
    Try MicReleaseDelayUpDown := oSaved.MicReleaseDelayUpDown
    MicMuteEnabled := MicMuteEnabled ? 1 : 0
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
    if ((IsSet(ApplyMicMuteHotkey) && ApplyMicMuteHotkey is Func))
        ApplyMicMuteHotkey()
    if ((IsSet(UpdateMicBadge) && UpdateMicBadge is Func))
        UpdateMicBadge()
    if ((IsSet(SyncMicBadgeTimer) && SyncMicBadgeTimer is Func))
        SyncMicBadgeTimer()
    UpdateMicControlsState()
    UpdateShortcutsCardSummaries()
return
}
;##############################################
OnChangeMicDelay(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    Try AOTBorderEnabled := oSaved.AOTBorderEnabled
    Try AppWinSwitchShowPreview := oSaved.AppWinSwitchShowPreview
    Try MicBeepEnabled := oSaved.MicBeepEnabled
    Try MicMuteBadgeEnabled := oSaved.MicMuteBadgeEnabled
    Try MicOsdEnabled := oSaved.MicOsdEnabled
    Try MicPttInvert := oSaved.MicPttInvert
    Try WinMinRestoreTrackManual := oSaved.WinMinRestoreTrackManual
    Try MicDeviceChoice := oSaved.MicDeviceChoice
    Try MicOsdDurationInput := oSaved.MicOsdDurationInput
    Try MicReleaseDelayInput := oSaved.MicReleaseDelayInput
    Try MicOsdDurationUpDown := oSaved.MicOsdDurationUpDown
    Try MicReleaseDelayUpDown := oSaved.MicReleaseDelayUpDown
    val := MicReleaseDelayInput + 0
    if (val < 0)
        val := 0
    else if (val > 2000)
        val := 2000
    MicMuteReleaseDelay := val
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
return
}
;##############################################
OnToggleMicBadge(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    Try AOTBorderEnabled := oSaved.AOTBorderEnabled
    Try AppWinSwitchShowPreview := oSaved.AppWinSwitchShowPreview
    Try MicBeepEnabled := oSaved.MicBeepEnabled
    Try MicMuteBadgeEnabled := oSaved.MicMuteBadgeEnabled
    Try MicOsdEnabled := oSaved.MicOsdEnabled
    Try MicPttInvert := oSaved.MicPttInvert
    Try WinMinRestoreTrackManual := oSaved.WinMinRestoreTrackManual
    Try MicDeviceChoice := oSaved.MicDeviceChoice
    Try MicOsdDurationInput := oSaved.MicOsdDurationInput
    Try MicReleaseDelayInput := oSaved.MicReleaseDelayInput
    Try MicOsdDurationUpDown := oSaved.MicOsdDurationUpDown
    Try MicReleaseDelayUpDown := oSaved.MicReleaseDelayUpDown
    MicMuteBadgeEnabled := MicMuteBadgeEnabled ? 1 : 0
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
    if ((IsSet(UpdateMicBadge) && UpdateMicBadge is Func))
        UpdateMicBadge()
    if ((IsSet(SyncMicBadgeTimer) && SyncMicBadgeTimer is Func))
        SyncMicBadgeTimer()
return
}
;##############################################
OnToggleMicOsd(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    Try AOTBorderEnabled := oSaved.AOTBorderEnabled
    Try AppWinSwitchShowPreview := oSaved.AppWinSwitchShowPreview
    Try MicBeepEnabled := oSaved.MicBeepEnabled
    Try MicMuteBadgeEnabled := oSaved.MicMuteBadgeEnabled
    Try MicOsdEnabled := oSaved.MicOsdEnabled
    Try MicPttInvert := oSaved.MicPttInvert
    Try WinMinRestoreTrackManual := oSaved.WinMinRestoreTrackManual
    Try MicDeviceChoice := oSaved.MicDeviceChoice
    Try MicOsdDurationInput := oSaved.MicOsdDurationInput
    Try MicReleaseDelayInput := oSaved.MicReleaseDelayInput
    Try MicOsdDurationUpDown := oSaved.MicOsdDurationUpDown
    Try MicReleaseDelayUpDown := oSaved.MicReleaseDelayUpDown
    MicMuteOsdEnabled := MicMuteOsdEnabled ? 1 : 0
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
    UpdateMicControlsState()
return
}
;##############################################
OnChangeMicOsdDuration(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    Try AOTBorderEnabled := oSaved.AOTBorderEnabled
    Try AppWinSwitchShowPreview := oSaved.AppWinSwitchShowPreview
    Try MicBeepEnabled := oSaved.MicBeepEnabled
    Try MicMuteBadgeEnabled := oSaved.MicMuteBadgeEnabled
    Try MicOsdEnabled := oSaved.MicOsdEnabled
    Try MicPttInvert := oSaved.MicPttInvert
    Try WinMinRestoreTrackManual := oSaved.WinMinRestoreTrackManual
    Try MicDeviceChoice := oSaved.MicDeviceChoice
    Try MicOsdDurationInput := oSaved.MicOsdDurationInput
    Try MicReleaseDelayInput := oSaved.MicReleaseDelayInput
    Try MicOsdDurationUpDown := oSaved.MicOsdDurationUpDown
    Try MicReleaseDelayUpDown := oSaved.MicReleaseDelayUpDown
    val := MicOsdDurationInput + 0
    if (val < 400)
        val := 400
    else if (val > 10000)
        val := 10000
    MicMuteOsdDuration := val
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
return
}
;##############################################
OnTestMicOsd(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    if ((IsSet(ShowMicMuteOsd) && ShowMicMuteOsd is Func)) {
        curMuted := (IsSet(GetMicMuteState) && GetMicMuteState is Func) ? GetMicMuteState() : 1
        ShowMicMuteOsd(curMuted = 0 ? false : true)
    }
return
}
;##############################################
OnSaveMicSettings(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    Try AOTBorderEnabled := oSaved.AOTBorderEnabled
    Try AppWinSwitchShowPreview := oSaved.AppWinSwitchShowPreview
    Try MicBeepEnabled := oSaved.MicBeepEnabled
    Try MicMuteBadgeEnabled := oSaved.MicMuteBadgeEnabled
    Try MicOsdEnabled := oSaved.MicOsdEnabled
    Try MicPttInvert := oSaved.MicPttInvert
    Try WinMinRestoreTrackManual := oSaved.WinMinRestoreTrackManual
    Try MicDeviceChoice := oSaved.MicDeviceChoice
    Try MicOsdDurationInput := oSaved.MicOsdDurationInput
    Try MicReleaseDelayInput := oSaved.MicReleaseDelayInput
    Try MicOsdDurationUpDown := oSaved.MicOsdDurationUpDown
    Try MicReleaseDelayUpDown := oSaved.MicReleaseDelayUpDown
    MicPttInvert := MicPttInvert ? 1 : 0
    MicMuteBeepEnabled := MicMuteBeepEnabled ? 1 : 0
    if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
        SaveMicMuteSettings()
return
}
;##############################################
OnSelectMicDevice(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := ShortcutsScroll.Submit(0)
    Try AOTBorderEnabled := oSaved.AOTBorderEnabled
    Try AppWinSwitchShowPreview := oSaved.AppWinSwitchShowPreview
    Try MicBeepEnabled := oSaved.MicBeepEnabled
    Try MicMuteBadgeEnabled := oSaved.MicMuteBadgeEnabled
    Try MicOsdEnabled := oSaved.MicOsdEnabled
    Try MicPttInvert := oSaved.MicPttInvert
    Try WinMinRestoreTrackManual := oSaved.WinMinRestoreTrackManual
    Try MicDeviceChoice := oSaved.MicDeviceChoice
    Try MicOsdDurationInput := oSaved.MicOsdDurationInput
    Try MicReleaseDelayInput := oSaved.MicReleaseDelayInput
    Try MicOsdDurationUpDown := oSaved.MicOsdDurationUpDown
    Try MicReleaseDelayUpDown := oSaved.MicReleaseDelayUpDown
    if (IsObject(MicDeviceIdList) && MicDeviceChoice >= 1 && MicDeviceChoice <= MicDeviceIdList.Length) {
        selId := MicDeviceIdList[MicDeviceChoice]
        if (selId = "__ALL__") {
            MicMuteAllDevices := 1
            MicTargetDeviceId := ""
        } else if (selId = "__DEFAULT__") {
            MicMuteAllDevices := 0
            MicTargetDeviceId := ""
        } else {
            MicMuteAllDevices := 0
            MicTargetDeviceId := selId
        }
        if ((IsSet(SaveMicMuteSettings) && SaveMicMuteSettings is Func))
            SaveMicMuteSettings()
        if ((IsSet(UpdateMicBadge) && UpdateMicBadge is Func))
            UpdateMicBadge()
    }
return
}
;##############################################
OnRefreshMicDevices(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    RefreshMicDeviceDropdown()
return
}
;##############################################
OnChangeMicToggleHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global MicMuteHotkey
    ShowHotkeyPickerDialog({id: "mic_toggle"
        , title: L("Mic_HotkeyDlgTitle")
        , prompt: L("Mic_HotkeyPrompt")
        , current: MicMuteHotkey
        , default: "#!m"
        , allowSingleModifier: false
        , allowMouse: true
        , allowClear: true
        , onSave: SavePickedMicToggleHotkey})
return
}
;##############################################
OnChangeMicPttHotkey(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    global MicPttHotkey
    ShowHotkeyPickerDialog({id: "mic_ptt"
        , title: L("Mic_HotkeyDlgTitle")
        , prompt: L("Mic_PttPrompt")
        , current: MicPttHotkey
        , default: "RCtrl"
        , allowSingleModifier: true
        , allowMouse: true
        , allowClear: true
        , onSave: SavePickedMicPttHotkey})
return
}
