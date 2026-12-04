; PopupBlocker.ahk - Tự động phát hiện và chặn/đóng popup của phần mềm desktop (AutoHotkey v2)
#Requires AutoHotkey v2.0

global PopupBlockerEnabled := 0
global PopupPickHotkey := "^!p"
global PopupPickRegHk := ""
global PopupBlockerBlockedCount := 0
global PopupRules := []
global PopupRulesByProc := Map()
global PopupActiveRuleCount := 0
global PopupPendingHwnds := Map()
global PopupHandledCache := Map()
global PopupPidCache := Map()
global PopupBlockerLogs := []
global PopupWinEventHooks := []
global PopupWinEventCallback := 0
global PopupRulesFilePath := ""

; GUI objects & controls
global PopupMgrGuiObj := ""
global hPopupGui := 0
global PopupEnableChkCtrl := ""
global PopupStatsLblCtrl := ""
global PopupLVCtrl := ""

global PopupRuleGuiObj := ""
global hPopupRuleGui := 0
global PopupEditIndex := 0
global PopupRuleEnabledChkCtrl := ""
global PopupRuleNameEditCtrl := ""
global PopupRuleProcEditCtrl := ""
global PopupRuleClassEditCtrl := ""
global PopupRuleTitleEditCtrl := ""
global PopupRuleTextEditCtrl := ""
global PopupRuleActionDDLCtrl := ""
global PopupRuleButtonEditCtrl := ""

global PopupLogGuiObj := ""
global hPopupLogGui := 0
global PopupLogLVCtrl := ""

global PopupPickFrameGuiObj := ""
global hPopupPickFrame := 0
global PopupLastHoverHwnd := 0
global PopupLastFrameW := 0
global PopupLastFrameH := 0
global PopupCachedHoverTip := ""
global PopupPickerMode := "editor"
global PopupIsPicking := 0

InitPopupBlocker() {
    global PopupBlockerEnabled, PopupPickHotkey, PopupPickRegHk, PopupRulesFilePath
    global PopupBlockerLogs, PopupPendingHwnds, PopupHandledCache, PopupPidCache, PopupWinEventHooks, PopupBlockerBlockedCount

    PopupBlockerLogs := []
    PopupPendingHwnds := Map()
    PopupHandledCache := Map()
    PopupPidCache := Map()
    PopupWinEventHooks := []
    PopupBlockerBlockedCount := 0
    PopupPickHotkey := "^!p"
    PopupPickRegHk := ""

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try {
        savedEnabled := RegRead(regKey, "PopupBlockerEnabled")
        PopupBlockerEnabled := (String(savedEnabled) = "1") ? 1 : 0
    }
    try {
        savedPickHk := RegRead(regKey, "PopupPickHotkey")
        PopupPickHotkey := savedPickHk
    }

    PopupRulesFilePath := GetPopupRulesFilePath()
    LoadPopupRules()
    OnExit(CleanupPopupBlocker)
    ApplyPopupBlockerState()
    ApplyPopupPickHotkey()
}

GetPopupRulesFilePath() {
    portablePath := A_ScriptDir . "\PopupRules.ini"
    if (FileExist(portablePath))
        return portablePath

    appDir := A_AppData . "\GestureMouse"
    if (!DirExist(appDir))
        DirCreate(appDir)
    return appDir . "\PopupRules.ini"
}

SavePopupBlockerSettings() {
    global PopupBlockerEnabled, PopupPickHotkey
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(PopupBlockerEnabled ? "1" : "0", "REG_SZ", regKey, "PopupBlockerEnabled")
    try RegWrite(PopupPickHotkey, "REG_SZ", regKey, "PopupPickHotkey")
}

ApplyPopupPickHotkey() {
    global AllHotkeysEnabled, PopupPickHotkey, PopupPickRegHk
    if (PopupPickRegHk != "") {
        try Hotkey(PopupPickRegHk, PopupPickHotkeyHandler, "Off")
        PopupPickRegHk := ""
    }
    if (AllHotkeysEnabled && PopupPickHotkey != "") {
        try {
            Hotkey(PopupPickHotkey, PopupPickHotkeyHandler, "On")
            PopupPickRegHk := PopupPickHotkey
        }
    }
}

PopupPickHotkeyHandler(*) {
    global PopupIsPicking
    if (PopupIsPicking)
        FinishPopupWindowPicker(false)
    else
        StartPopupWindowPicker("quick")
}

FormatPopupPickHotkeyText(hk) {
    if (IsSet(FormatHotkeyText))
        return FormatHotkeyText(hk)
    return hk
}

TogglePopupBlocker(*) {
    global PopupBlockerEnabled
    PopupBlockerEnabled := !PopupBlockerEnabled
    SavePopupBlockerSettings()
    ApplyPopupBlockerState()
    if (IsSet(RebuildTrayMenu))
        RebuildTrayMenu()
    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
}

ApplyPopupBlockerState() {
    global PopupBlockerEnabled, PopupActiveRuleCount
    if (PopupBlockerEnabled && PopupActiveRuleCount > 0) {
        StartPopupWinEventHooks()
        SetTimer(ScanVisiblePopupWindows, -100)
    } else {
        StopPopupWinEventHooks()
        SetTimer(ScanVisiblePopupWindows, 0)
        SetTimer(ProcessPopupPendingQueue, 0)
    }
}

StartPopupWinEventHooks() {
    global PopupWinEventHooks, PopupWinEventCallback
    if (PopupWinEventHooks.Length > 0)
        return

    if (!PopupWinEventCallback)
        PopupWinEventCallback := CallbackCreate(PopupBlocker_WinEventProc, "Fast", 7)

    h1 := DllCall("SetWinEventHook", "UInt", 0x0003, "UInt", 0x0003, "Ptr", 0, "Ptr", PopupWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
    h2 := DllCall("SetWinEventHook", "UInt", 0x8002, "UInt", 0x8002, "Ptr", 0, "Ptr", PopupWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
    if (h1)
        PopupWinEventHooks.Push(h1)
    if (h2)
        PopupWinEventHooks.Push(h2)
}

StopPopupWinEventHooks() {
    global PopupWinEventHooks
    for hHook in PopupWinEventHooks {
        if (hHook)
            DllCall("UnhookWinEvent", "Ptr", hHook)
    }
    PopupWinEventHooks := []
}

CleanupPopupBlocker(*) {
    global PopupWinEventCallback
    StopPopupWinEventHooks()
    if (PopupWinEventCallback) {
        CallbackFree(PopupWinEventCallback)
        PopupWinEventCallback := 0
    }
}

PopupBlocker_WinEventProc(hWinEventHook, event, hwnd, idObject, idChild, dwEventThread, dwmsEventTime) {
    global PopupBlockerEnabled, PopupPendingHwnds
    if (!PopupBlockerEnabled || !hwnd || idObject != 0 || idChild != 0)
        return
    PopupPendingHwnds[Integer(hwnd)] := 1
    SetTimer(ProcessPopupPendingQueue, -25)
}

ProcessPopupPendingQueue() {
    global PopupBlockerEnabled, PopupPendingHwnds, GestureActive, AutoScrollActive
    if (!PopupBlockerEnabled) {
        PopupPendingHwnds := Map()
        return
    }
    if ((IsSet(GestureActive) && GestureActive) || (IsSet(AutoScrollActive) && AutoScrollActive)) {
        SetTimer(ProcessPopupPendingQueue, -60)
        return
    }
    batch := PopupPendingHwnds
    PopupPendingHwnds := Map()
    for hwnd, _ in batch
        PopupBlocker_EvaluateWindow(hwnd)
}

ScanVisiblePopupWindows() {
    global PopupBlockerEnabled, PopupActiveRuleCount
    if (!PopupBlockerEnabled || PopupActiveRuleCount <= 0)
        return

    for hwnd in WinGetList() {
        if (hwnd)
            PopupBlocker_EvaluateWindow(Integer(hwnd))
    }
}

PopupBlocker_GetWindowStyle(hwnd) {
    return DllCall(A_PtrSize = 8 ? "GetWindowLongPtrW" : "GetWindowLongW", "Ptr", hwnd, "Int", -16, "Ptr")
}

PopupBlocker_GetWindowClass(hwnd) {
    buf := Buffer(512, 0)
    DllCall("GetClassNameW", "Ptr", hwnd, "Ptr", buf.Ptr, "Int", 256)
    return StrGet(buf.Ptr, "UTF-16")
}

PopupBlocker_GetWindowTitle(hwnd) {
    len := DllCall("GetWindowTextLengthW", "Ptr", hwnd)
    if (len <= 0)
        return ""
    buf := Buffer((len + 1) * 2, 0)
    DllCall("GetWindowTextW", "Ptr", hwnd, "Ptr", buf.Ptr, "Int", len + 1)
    return StrGet(buf.Ptr, "UTF-16")
}

PopupBlocker_GetProcessInfo(hwnd, &procName, &procLower) {
    global PopupPidCache
    pid := 0
    DllCall("GetWindowThreadProcessId", "Ptr", hwnd, "UInt*", &pid)
    if (!pid)
        return false

    now := A_TickCount
    if (PopupPidCache.Has(pid)) {
        entry := PopupPidCache[pid]
        if (now - entry.ts < 60000) {
            procName := entry.name
            procLower := entry.lower
            return (procLower != "")
        }
    }

    procName := ""
    hProc := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", pid, "Ptr")
    if (hProc) {
        size := 520
        fullPathBuf := Buffer(size * 2, 0)
        ok := DllCall("Kernel32\QueryFullProcessImageNameW", "Ptr", hProc, "UInt", 0, "Ptr", fullPathBuf.Ptr, "UInt*", &size)
        DllCall("CloseHandle", "Ptr", hProc)
        if (ok) {
            fullPath := StrGet(fullPathBuf.Ptr, "UTF-16")
            if (fullPath != "")
                SplitPath(fullPath, &procName)
        }
    }
    if (procName = "")
        try procName := WinGetProcessName("ahk_id " . hwnd)
    if (procName = "")
        return false

    procLower := StrLower(procName)
    if (PopupPidCache.Count > 250)
        PopupPidCache := Map()
    PopupPidCache[pid] := { name: procName, lower: procLower, ts: now }
    return true
}

PopupBlocker_EvaluateWindow(hwnd) {
    global PopupBlockerEnabled, PopupActiveRuleCount, PopupRulesByProc, PopupHandledCache
    if (!PopupBlockerEnabled || PopupActiveRuleCount <= 0 || !hwnd || !DllCall("IsWindowVisible", "Ptr", hwnd))
        return false

    if (PopupBlocker_GetWindowStyle(hwnd) & 0x40000000)
        return false

    now := A_TickCount
    if (PopupHandledCache.Has(hwnd) && (now - PopupHandledCache[hwnd] < 1500))
        return false

    procName := "", procLower := ""
    if (!PopupBlocker_GetProcessInfo(hwnd, &procName, &procLower))
        return false
    if (!PopupRulesByProc.Has(procLower))
        return false

    winClass := PopupBlocker_GetWindowClass(hwnd)
    if (PopupBlocker_IsSafeToSkip(hwnd, procLower, winClass))
        return false

    winTitle := PopupBlocker_GetWindowTitle(hwnd)
    winText := ""
    hasLoadedText := false

    for rule in PopupRulesByProc[procLower] {
        if (IsObject(rule._cClass) && !PopupBlocker_MatchCompiled(winClass, rule._cClass))
            continue
        if (IsObject(rule._cTitle) && !PopupBlocker_MatchCompiled(winTitle, rule._cTitle))
            continue
        if (IsObject(rule._cText)) {
            if (!hasLoadedText) {
                try winText := WinGetText("ahk_id " . hwnd)
                hasLoadedText := true
            }
            if (!PopupBlocker_MatchCompiled(winText, rule._cText))
                continue
        }

        PopupHandledCache[hwnd] := now
        CleanupPopupHandledCache(now)
        PopupBlocker_ExecuteAction(hwnd, procName, winTitle, rule)
        return true
    }
    return false
}

CleanupPopupHandledCache(now) {
    global PopupHandledCache
    if (PopupHandledCache.Count < 120)
        return
    toRemove := []
    for k, ts in PopupHandledCache {
        if (now - ts > 5000)
            toRemove.Push(k)
    }
    for k in toRemove
        PopupHandledCache.Delete(k)
}

PopupBlocker_IsSafeToSkip(hwnd, procLower, winClass) {
    if (procLower = "explorer.exe") {
        if (winClass = "Shell_TrayWnd" || winClass = "Shell_SecondaryTrayWnd" || winClass = "Progman" || winClass = "WorkerW" || winClass = "NotifyIconOverflowWindow")
            return true
    }
    if (procLower = "shellexperiencehost.exe" || procLower = "searchhost.exe" || winClass = "startmenuexperiencehost.exe")
        return true

    if (winClass = "#32770") {
        hCombo := 0, hEdit := 0
        try hCombo := ControlGetHwnd("ComboBoxEx321", "ahk_id " . hwnd)
        try hEdit := ControlGetHwnd("Edit1", "ahk_id " . hwnd)
        if (hCombo && hEdit)
            return true
    }
    return false
}

PopupBlocker_CompilePattern(pattern) {
    if (pattern = "")
        return ""
    if (SubStr(pattern, 1, 6) = "regex:")
        return { isRegex: true, raw: SubStr(pattern, 7) }
    parts := []
    Loop Parse, pattern, "|" {
        part := Trim(A_LoopField)
        if (part != "")
            parts.Push(part)
    }
    return parts.Length ? { isRegex: false, parts: parts } : ""
}

PopupBlocker_MatchCompiled(haystack, compiled) {
    if (!IsObject(compiled))
        return true
    if (compiled.isRegex) {
        try return (RegExMatch(haystack, compiled.raw) > 0)
        catch
            return false
    }
    for part in compiled.parts {
        if (InStr(haystack, part))
            return true
    }
    return false
}

PopupBlocker_ExecuteAction(hwnd, procName, winTitle, rule) {
    global PopupBlockerBlockedCount, PopupBlockerLogs, hPopupGui, PopupStatsLblCtrl, hPopupLogGui
    action := rule.action
    if (action = "Hide") {
        try WinHide("ahk_id " . hwnd)
    } else if (action = "Minimize") {
        try WinMinimize("ahk_id " . hwnd)
    } else if (action = "Click" && rule.button != "") {
        try ControlClick(rule.button, "ahk_id " . hwnd,,,, "NA")
    } else {
        try PostMessage(0x0010, 0, 0, hwnd)
    }

    PopupBlockerBlockedCount++
    timeStr := FormatTime(, "HH:mm:ss")
    PopupBlockerLogs.InsertAt(1, { time: timeStr, proc: procName, title: (winTitle != "" ? winTitle : rule.name), action: action, ruleName: rule.name })
    if (PopupBlockerLogs.Length > 100)
        PopupBlockerLogs.Pop()

    if (hPopupGui && WinExist("ahk_id " . hPopupGui) && IsObject(PopupStatsLblCtrl))
        PopupStatsLblCtrl.Value := Format(L("Popup_StatsFormat"), PopupBlockerBlockedCount)
    if (hPopupLogGui && WinExist("ahk_id " . hPopupLogGui))
        RefreshPopupLogListView()
}

; ========================================================
; ĐỌC / GHI RULE & PRESET MẶC ĐỊNH
; ========================================================
LoadPopupRules() {
    global PopupRules, PopupRulesFilePath
    PopupRules := []

    if (!FileExist(PopupRulesFilePath)) {
        CreateDefaultPopupRules()
        SavePopupRules()
        RebuildPopupRulesIndex()
        return
    }

    count := Integer(IniRead(PopupRulesFilePath, "Meta", "Count", "0"))
    Loop count {
        sec := "Rule_" . A_Index
        rEnabled := IniRead(PopupRulesFilePath, sec, "Enabled", "1")
        rName    := IniRead(PopupRulesFilePath, sec, "Name", "")
        rProc    := IniRead(PopupRulesFilePath, sec, "Process", "")
        rClass   := IniRead(PopupRulesFilePath, sec, "Class", "")
        rTitle   := IniRead(PopupRulesFilePath, sec, "Title", "")
        rText    := IniRead(PopupRulesFilePath, sec, "Text", "")
        rAction  := IniRead(PopupRulesFilePath, sec, "Action", "Close")
        rButton  := IniRead(PopupRulesFilePath, sec, "Button", "")

        if (rProc != "") {
            PopupRules.Push({
                enabled: (rEnabled = "1" ? 1 : 0),
                name: rName, process: rProc, class: rClass, title: rTitle, text: rText,
                action: (rAction != "" ? rAction : "Close"), button: rButton,
                _cClass: "", _cTitle: "", _cText: ""
            })
        }
    }
    RebuildPopupRulesIndex()
}

SavePopupRules() {
    global PopupRules, PopupRulesFilePath
    if (FileExist(PopupRulesFilePath))
        try FileDelete(PopupRulesFilePath)

    IniWrite(PopupRules.Length, PopupRulesFilePath, "Meta", "Count")
    for idx, rule in PopupRules {
        sec := "Rule_" . idx
        IniWrite(rule.enabled ? 1 : 0, PopupRulesFilePath, sec, "Enabled")
        IniWrite(rule.name,    PopupRulesFilePath, sec, "Name")
        IniWrite(rule.process, PopupRulesFilePath, sec, "Process")
        IniWrite(rule.class,   PopupRulesFilePath, sec, "Class")
        IniWrite(rule.title,   PopupRulesFilePath, sec, "Title")
        IniWrite(rule.text,    PopupRulesFilePath, sec, "Text")
        IniWrite(rule.action,  PopupRulesFilePath, sec, "Action")
        IniWrite(rule.button,  PopupRulesFilePath, sec, "Button")
    }
}

RebuildPopupRulesIndex() {
    global PopupRules, PopupRulesByProc, PopupActiveRuleCount
    PopupRulesByProc := Map()
    PopupActiveRuleCount := 0
    for rule in PopupRules {
        if (!rule.enabled || rule.process = "")
            continue
        if (rule.class = "" && rule.title = "" && rule.text = "")
            continue

        rule._cClass := PopupBlocker_CompilePattern(rule.class)
        rule._cTitle := PopupBlocker_CompilePattern(rule.title)
        rule._cText  := PopupBlocker_CompilePattern(rule.text)

        procLower := StrLower(rule.process)
        if (!PopupRulesByProc.Has(procLower))
            PopupRulesByProc[procLower] := []
        PopupRulesByProc[procLower].Push(rule)
        PopupActiveRuleCount++
    }
    ApplyPopupBlockerState()
}

CreateDefaultPopupRules() {
    global PopupRules
    PopupRules := []
    PopupRules.Push({ enabled: 1, name: "WinRAR - License Reminder", process: "WinRAR.exe", class: "#32770", title: "Please purchase WinRAR|WinRAR Evaluation", text: "", action: "Close", button: "", _cClass: "", _cTitle: "", _cText: "" })
    PopupRules.Push({ enabled: 1, name: "IDM - Update Available", process: "IDMan.exe", class: "#32770", title: "Internet Download Manager Update|New version of IDM", text: "", action: "Close", button: "", _cClass: "", _cTitle: "", _cText: "" })
    PopupRules.Push({ enabled: 1, name: "IDM - Registration Prompt", process: "IDMan.exe", class: "#32770", title: "Internet Download Manager Registration", text: "", action: "Close", button: "", _cClass: "", _cTitle: "", _cText: "" })
    PopupRules.Push({ enabled: 1, name: "Adobe Reader - Updater", process: "AdobeARM.exe", class: "", title: "Adobe Reader|Update", text: "", action: "Close", button: "", _cClass: "", _cTitle: "", _cText: "" })
    PopupRules.Push({ enabled: 0, name: "Driver Booster - Promo / Pro", process: "DriverBooster.exe", class: "", title: "Special Offer|Upgrade|PRO|Update", text: "", action: "Close", button: "", _cClass: "", _cTitle: "", _cText: "" })
    PopupRules.Push({ enabled: 0, name: "Zalo - Update / Promo Popup", process: "Zalo.exe", class: "Qt5QWindowPopupDropShadowSaveBits", title: "Cập nhật|Update|Quảng cáo", text: "", action: "Close", button: "", _cClass: "", _cTitle: "", _cText: "" })
    PopupRules.Push({ enabled: 0, name: "Teams - Update Notification", process: "ms-teams.exe", class: "", title: "Update|Cập nhật", text: "", action: "Close", button: "", _cClass: "", _cTitle: "", _cText: "" })
}

; ========================================================
; GIAO DIỆN QUẢN LÝ CHẶN POPUP
; ========================================================
OpenPopupBlockerGui(*) {
    global PopupMgrGuiObj, hPopupGui, PopupEnableChkCtrl, PopupStatsLblCtrl, PopupLVCtrl
    global PopupBlockerEnabled, PopupBlockerBlockedCount, hSettingsGui

    if (IsObject(PopupMgrGuiObj) && hPopupGui && WinExist("ahk_id " . hPopupGui)) {
        RefreshPopupRulesListView()
        PopupMgrGuiObj.Show()
        WinActivate("ahk_id " . hPopupGui)
        return
    }

    ownerOpt := (hSettingsGui && WinExist("ahk_id " . hSettingsGui)) ? ("+Owner" . hSettingsGui . " ") : ""
    PopupMgrGuiObj := Gui(ownerOpt . "+AlwaysOnTop -MaximizeBox -MinimizeBox", L("Popup_MgrTitle"))
    hPopupGui := PopupMgrGuiObj.Hwnd
    SetGuiYellowIcon(hPopupGui)
    PopupMgrGuiObj.BackColor := "F8F9FA"

    PopupMgrGuiObj.SetFont("s9.5 Bold c1E293B", "Segoe UI")
    PopupEnableChkCtrl := PopupMgrGuiObj.AddCheckbox("x16 y12 w360 h22 Checked" . (PopupBlockerEnabled ? 1 : 0), L("Popup_EnableLabel"))
    PopupEnableChkCtrl.OnEvent("Click", OnPopupMgrToggleEnable)

    PopupMgrGuiObj.SetFont("s9 Norm c475569", "Segoe UI")
    PopupStatsLblCtrl := PopupMgrGuiObj.AddText("x386 y14 w240 h20 Right", Format(L("Popup_StatsFormat"), PopupBlockerBlockedCount))

    PopupMgrGuiObj.SetFont("s9 Norm c1E293B", "Segoe UI")
    PopupLVCtrl := PopupMgrGuiObj.AddListView("x16 y42 w610 h270 Checked Grid -Multi NoSortHdr", [L("Popup_ColName"), L("Popup_ColProc"), L("Popup_ColMatch"), L("Popup_ColAction")])
    PopupLVCtrl.OnEvent("ItemCheck", OnPopupLVItemCheck)
    PopupLVCtrl.OnEvent("DoubleClick", OnPopupLVDoubleClick)

    PopupMgrGuiObj.AddButton("x16 y322 w138 h28", L("Popup_QuickPickBtn")).OnEvent("Click", (*) => StartPopupWindowPicker("quick"))
    PopupMgrGuiObj.AddButton("x160 y322 w100 h28", L("Popup_BtnAdd")).OnEvent("Click", (*) => OpenPopupRuleEditor(0))
    PopupMgrGuiObj.AddButton("x266 y322 w76 h28", L("Popup_BtnEdit")).OnEvent("Click", OnPopupEditBtn)
    PopupMgrGuiObj.AddButton("x348 y322 w76 h28", L("Popup_BtnDelete")).OnEvent("Click", OnPopupDeleteBtn)
    PopupMgrGuiObj.AddButton("x430 y322 w94 h28", L("Popup_BtnLog")).OnEvent("Click", (*) => OpenPopupBlockerLogGui())
    PopupMgrGuiObj.AddButton("x530 y322 w96 h28", L("Set_Close")).OnEvent("Click", ClosePopupMgrGui)

    PopupMgrGuiObj.SetFont("s8.5 Norm c64748B", "Segoe UI")
    PopupMgrGuiObj.AddText("x16 y358 w610 h20", L("Popup_HintSafety"))

    PopupMgrGuiObj.OnEvent("Close", ClosePopupMgrGui)
    PopupMgrGuiObj.OnEvent("Escape", ClosePopupMgrGui)

    RefreshPopupRulesListView()
    PopupMgrGuiObj.Show("w642 h386 Center")
}

RefreshPopupRulesListView() {
    global PopupRules, PopupLVCtrl
    if (!IsObject(PopupLVCtrl))
        return
    PopupLVCtrl.Delete()
    for rule in PopupRules {
        matchSummary := ""
        if (rule.title != "")
            matchSummary .= rule.title
        if (rule.class != "")
            matchSummary .= (matchSummary != "" ? " | " : "") . "[" . rule.class . "]"
        if (rule.text != "")
            matchSummary .= (matchSummary != "" ? " | " : "") . "{" . rule.text . "}"

        actTxt := rule.action
        if (rule.action = "Click" && rule.button != "")
            actTxt := "Click: " . rule.button

        PopupLVCtrl.Add(rule.enabled ? "Check" : "", rule.name, rule.process, matchSummary, actTxt)
    }
    PopupLVCtrl.ModifyCol(1, 170)
    PopupLVCtrl.ModifyCol(2, 115)
    PopupLVCtrl.ModifyCol(3, 210)
    PopupLVCtrl.ModifyCol(4, 90)
}

OnPopupMgrToggleEnable(*) {
    global PopupBlockerEnabled, PopupEnableChkCtrl
    PopupBlockerEnabled := PopupEnableChkCtrl.Value ? 1 : 0
    SavePopupBlockerSettings()
    ApplyPopupBlockerState()
    if (IsSet(RebuildTrayMenu))
        RebuildTrayMenu()
    if (IsSet(UpdateTrayTip))
        UpdateTrayTip()
    if (IsSet(SyncSettingsWebViewState))
        SyncSettingsWebViewState()
}

OnPopupLVItemCheck(lv, item, checked) {
    global PopupRules
    if (item >= 1 && item <= PopupRules.Length) {
        isChecked := checked ? 1 : 0
        if (PopupRules[item].enabled != isChecked) {
            PopupRules[item].enabled := isChecked
            SavePopupRules()
            RebuildPopupRulesIndex()
        }
    }
}

OnPopupLVDoubleClick(lv, item) {
    if (item >= 1)
        OpenPopupRuleEditor(item)
}

OnPopupEditBtn(*) {
    global PopupLVCtrl
    selRow := PopupLVCtrl.GetNext(0, "Focused")
    if (!selRow)
        selRow := PopupLVCtrl.GetNext(0)
    if (selRow >= 1)
        OpenPopupRuleEditor(selRow)
}

OnPopupDeleteBtn(*) {
    global PopupLVCtrl, PopupRules
    selRow := PopupLVCtrl.GetNext(0, "Focused")
    if (!selRow)
        selRow := PopupLVCtrl.GetNext(0)
    if (selRow >= 1 && selRow <= PopupRules.Length) {
        PopupRules.RemoveAt(selRow)
        SavePopupRules()
        RebuildPopupRulesIndex()
        RefreshPopupRulesListView()
    }
}

ClosePopupMgrGui(*) {
    global PopupMgrGuiObj, hPopupGui, PopupLVCtrl, PopupEnableChkCtrl, PopupStatsLblCtrl
    if (IsObject(PopupMgrGuiObj)) {
        try PopupMgrGuiObj.Destroy()
        PopupMgrGuiObj := ""
    }
    hPopupGui := 0
    PopupLVCtrl := ""
    PopupEnableChkCtrl := ""
    PopupStatsLblCtrl := ""
}

; ========================================================
; HỘP THOẠI THÊM / SỬA RULE + BẮT CỬA SỔ MẪU
; ========================================================
OpenPopupRuleEditor(editIdx := 0, prefill := "") {
    global PopupRuleGuiObj, hPopupRuleGui, hPopupGui, PopupEditIndex, PopupRules
    global PopupRuleEnabledChkCtrl, PopupRuleNameEditCtrl, PopupRuleProcEditCtrl, PopupRuleClassEditCtrl
    global PopupRuleTitleEditCtrl, PopupRuleTextEditCtrl, PopupRuleActionDDLCtrl, PopupRuleButtonEditCtrl

    PopupEditIndex := editIdx
    initBtns := []
    if (editIdx >= 1 && editIdx <= PopupRules.Length) {
        r := PopupRules[editIdx]
        initEn := r.enabled, initName := r.name, initProc := r.process, initClass := r.class
        initTitle := r.title, initText := r.text, initAct := r.action, initBtn := r.button
        dlgTitle := L("Popup_EditRuleTitle")
    } else if (IsObject(prefill)) {
        initEn := 1, initName := prefill.name, initProc := prefill.process, initClass := prefill.class
        initTitle := prefill.title, initText := prefill.text, initAct := "Close", initBtn := ""
        initBtns := prefill.buttons
        dlgTitle := L("Popup_AddRuleTitle")
    } else {
        initEn := 1, initName := "", initProc := "", initClass := ""
        initTitle := "", initText := "", initAct := "Close", initBtn := ""
        dlgTitle := L("Popup_AddRuleTitle")
    }

    if (IsObject(PopupRuleGuiObj))
        try PopupRuleGuiObj.Destroy()

    ownerOpt := (hPopupGui && WinExist("ahk_id " . hPopupGui)) ? ("+Owner" . hPopupGui . " ") : ""
    PopupRuleGuiObj := Gui(ownerOpt . "+AlwaysOnTop -MaximizeBox -MinimizeBox", dlgTitle)
    hPopupRuleGui := PopupRuleGuiObj.Hwnd
    SetGuiYellowIcon(hPopupRuleGui)
    PopupRuleGuiObj.BackColor := "F8F9FA"
    PopupRuleGuiObj.SetFont("s9 Norm c1E293B", "Segoe UI")

    PopupRuleGuiObj.AddButton("x16 y12 w418 h30", L("Popup_PickWindowBtn")).OnEvent("Click", (*) => StartPopupWindowPicker("editor"))

    PopupRuleGuiObj.AddText("x16 y54 w110 h20", L("Popup_FieldName"))
    PopupRuleNameEditCtrl := PopupRuleGuiObj.AddEdit("x130 y51 w304 h23", initName)

    PopupRuleGuiObj.AddText("x16 y86 w110 h20", L("Popup_FieldProc"))
    PopupRuleProcEditCtrl := PopupRuleGuiObj.AddEdit("x130 y83 w304 h23", initProc)

    PopupRuleGuiObj.AddText("x16 y118 w110 h20", L("Popup_FieldClass"))
    PopupRuleClassEditCtrl := PopupRuleGuiObj.AddEdit("x130 y115 w304 h23", initClass)

    PopupRuleGuiObj.AddText("x16 y150 w110 h20", L("Popup_FieldTitle"))
    PopupRuleTitleEditCtrl := PopupRuleGuiObj.AddEdit("x130 y147 w304 h23", initTitle)

    PopupRuleGuiObj.AddText("x16 y182 w110 h20", L("Popup_FieldText"))
    PopupRuleTextEditCtrl := PopupRuleGuiObj.AddEdit("x130 y179 w304 h23", initText)

    actIdx := (initAct = "Hide") ? 2 : (initAct = "Minimize") ? 3 : (initAct = "Click") ? 4 : 1
    PopupRuleGuiObj.AddText("x16 y214 w110 h20", L("Popup_FieldAction"))
    PopupRuleActionDDLCtrl := PopupRuleGuiObj.AddDropDownList("x130 y211 w304 Choose" . actIdx, ["Close", "Hide", "Minimize", "Click"])
    PopupRuleActionDDLCtrl.OnEvent("Change", OnPopupActionDDLChange)

    PopupRuleGuiObj.AddText("x16 y246 w110 h20", L("Popup_FieldButton"))
    btnItems := (initBtns.Length > 0) ? initBtns : ["Close", "Cancel", "Later", "No", "OK"]
    PopupRuleButtonEditCtrl := PopupRuleGuiObj.AddComboBox("x130 y243 w304", btnItems)
    if (initBtn != "")
        PopupRuleButtonEditCtrl.Text := initBtn
    PopupRuleButtonEditCtrl.Enabled := (actIdx = 4)

    PopupRuleEnabledChkCtrl := PopupRuleGuiObj.AddCheckbox("x130 y276 w250 h22 Checked" . initEn, L("Popup_FieldEnabled"))

    PopupRuleGuiObj.AddButton("x246 y308 w90 h28 Default", L("Popup_BtnSave")).OnEvent("Click", OnPopupRuleSaveBtn)
    PopupRuleGuiObj.AddButton("x344 y308 w90 h28", L("Popup_BtnCancel")).OnEvent("Click", ClosePopupRuleGui)

    PopupRuleGuiObj.OnEvent("Close", ClosePopupRuleGui)
    PopupRuleGuiObj.OnEvent("Escape", ClosePopupRuleGui)
    PopupRuleGuiObj.Show("w450 h350 Center")
}

OnPopupActionDDLChange(*) {
    global PopupRuleActionDDLCtrl, PopupRuleButtonEditCtrl
    PopupRuleButtonEditCtrl.Enabled := (PopupRuleActionDDLCtrl.Text = "Click")
}

StartPopupWindowPicker(mode := "editor") {
    global PopupIsPicking, PopupPickerMode, PopupRuleGuiObj, PopupMgrGuiObj, SettingsGui
    global hPopupRuleGui, hPopupGui, hSettingsGui
    global PopupLastHoverHwnd, PopupLastFrameW, PopupLastFrameH, PopupCachedHoverTip
    if (PopupIsPicking)
        return
    PopupIsPicking := 1
    PopupPickerMode := mode
    PopupLastHoverHwnd := 0
    PopupLastFrameW := 0
    PopupLastFrameH := 0
    PopupCachedHoverTip := L("Popup_PickGuideTip")

    if (IsObject(PopupRuleGuiObj))
        try PopupRuleGuiObj.Hide()
    if (IsObject(PopupMgrGuiObj))
        try PopupMgrGuiObj.Hide()
    if ((mode = "quick" || mode = "web") && IsObject(SettingsGui) && hSettingsGui && WinExist("ahk_id " . hSettingsGui))
        SettingsGui.Hide()

    hCross := DllCall("LoadCursor", "Ptr", 0, "Ptr", 32515, "Ptr")
    if (hCross) {
        for cid in [32512, 32513, 32649] {
            hCopy := DllCall("CopyIcon", "Ptr", hCross, "Ptr")
            DllCall("SetSystemCursor", "Ptr", hCopy, "UInt", cid)
        }
    }

    ToolTip(PopupCachedHoverTip)
    SetTimer(UpdatePopupPickerHover, 45)
    Hotkey("*LButton", OnPopupPickConfirm, "On")
    Hotkey("Esc", OnPopupPickCancel, "On")
}

UpdatePopupPickerHover() {
    global PopupIsPicking, PopupLastHoverHwnd, PopupCachedHoverTip, hPopupPickFrame, hPopupRuleGui, hPopupGui, hSettingsGui
    if (!PopupIsPicking)
        return

    MouseGetPos(&mx, &my, &hoverHwnd)
    if (!hoverHwnd || hoverHwnd = hPopupPickFrame || hoverHwnd = hPopupRuleGui || hoverHwnd = hPopupGui || hoverHwnd = hSettingsGui)
        return

    if (hoverHwnd != PopupLastHoverHwnd) {
        PopupLastHoverHwnd := hoverHwnd
        hProc := "", hClass := "", hTitle := ""
        try hProc := WinGetProcessName("ahk_id " . hoverHwnd)
        try hClass := WinGetClass("ahk_id " . hoverHwnd)
        try hTitle := WinGetTitle("ahk_id " . hoverHwnd)
        try {
            WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " . hoverHwnd)
            if (ww > 0 && wh > 0)
                ShowPopupPickHighlightFrame(wx, wy, ww, wh)
        }

        shortTitle := StrLen(hTitle) > 45 ? SubStr(hTitle, 1, 45) . "..." : hTitle
        PopupCachedHoverTip := L("Popup_PickGuideTip") . "`n[" . hProc . "]  Class: " . hClass . (shortTitle != "" ? "`nTitle: " . shortTitle : "")
    }
    ToolTip(PopupCachedHoverTip, mx + 18, my + 18)
}

ShowPopupPickHighlightFrame(x, y, w, h) {
    global PopupPickFrameGuiObj, hPopupPickFrame, PopupLastFrameW, PopupLastFrameH
    b := 3
    if (!IsObject(PopupPickFrameGuiObj) || !hPopupPickFrame || !WinExist("ahk_id " . hPopupPickFrame)) {
        PopupPickFrameGuiObj := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20")
        hPopupPickFrame := PopupPickFrameGuiObj.Hwnd
        PopupPickFrameGuiObj.BackColor := "FF5722"
        PopupLastFrameW := 0
        PopupLastFrameH := 0
    }
    PopupPickFrameGuiObj.Show("NoActivate x" . x . " y" . y . " w" . w . " h" . h)
    if (w != PopupLastFrameW || h != PopupLastFrameH) {
        PopupLastFrameW := w
        PopupLastFrameH := h
        ix := b, iy := b, iw := w - b, ih := h - b
        if (iw > ix && ih > iy) {
            rgn := "0-0 " . w . "-0 " . w . "-" . h . " 0-" . h . " 0-0  " . ix . "-" . iy . " " . iw . "-" . iy . " " . iw . "-" . ih . " " . ix . "-" . ih . " " . ix . "-" . iy
            WinSetRegion(rgn, "ahk_id " . hPopupPickFrame)
        }
    }
}

HidePopupPickHighlightFrame() {
    global PopupPickFrameGuiObj, hPopupPickFrame, PopupLastFrameW, PopupLastFrameH
    if (IsObject(PopupPickFrameGuiObj)) {
        try PopupPickFrameGuiObj.Destroy()
        PopupPickFrameGuiObj := ""
    }
    hPopupPickFrame := 0
    PopupLastFrameW := 0
    PopupLastFrameH := 0
}

OnPopupPickConfirm(*) {
    FinishPopupWindowPicker(true)
}

OnPopupPickCancel(*) {
    FinishPopupWindowPicker(false)
}

FinishPopupWindowPicker(confirmed) {
    global PopupIsPicking, PopupPickerMode, PopupRuleGuiObj, PopupMgrGuiObj, SettingsGui
    global hPopupRuleGui, hPopupGui, hSettingsGui, hPopupPickFrame, PopupLastHoverHwnd
    global PopupRuleProcEditCtrl, PopupRuleClassEditCtrl, PopupRuleTitleEditCtrl, PopupRuleNameEditCtrl, PopupRuleTextEditCtrl, PopupRuleButtonEditCtrl

    SetTimer(UpdatePopupPickerHover, 0)
    try Hotkey("*LButton", OnPopupPickConfirm, "Off")
    try Hotkey("Esc", OnPopupPickCancel, "Off")
    ToolTip()
    HidePopupPickHighlightFrame()
    DllCall("SystemParametersInfo", "UInt", 0x57, "UInt", 0, "Ptr", 0, "UInt", 0)
    PopupIsPicking := 0

    pickedData := ""
    if (confirmed) {
        MouseGetPos(,, &pickedHwnd)
        if (!pickedHwnd || pickedHwnd = hPopupPickFrame)
            pickedHwnd := PopupLastHoverHwnd
        if (pickedHwnd && pickedHwnd != hPopupRuleGui && pickedHwnd != hPopupGui && pickedHwnd != hSettingsGui) {
            pProc := "", pClass := "", pTitle := ""
            try pProc := WinGetProcessName("ahk_id " . pickedHwnd)
            try pClass := WinGetClass("ahk_id " . pickedHwnd)
            try pTitle := WinGetTitle("ahk_id " . pickedHwnd)
            suggestedName := pProc . (pTitle != "" ? " - " . SubStr(pTitle, 1, 28) : "")
            pTextHint := ""
            if (pTitle = "") {
                pText := ""
                try pText := WinGetText("ahk_id " . pickedHwnd)
                Loop Parse, pText, "`n", "`r" {
                    lineTxt := Trim(A_LoopField)
                    if (StrLen(lineTxt) >= 4) {
                        pTextHint := SubStr(lineTxt, 1, 60)
                        break
                    }
                }
            }
            btnItems := CollectPopupWindowButtons(pickedHwnd)
            pickedData := { name: suggestedName, process: pProc, class: pClass, title: pTitle, text: pTextHint, buttons: btnItems }
        }
    }

    if (PopupPickerMode = "quick" || PopupPickerMode = "web") {
        if (IsSet(OpenSettings) && OpenSettings is Func)
            OpenSettings("utils")
        if (IsSet(NotifyWebViewPopupPicked) && NotifyWebViewPopupPicked is Func)
            NotifyWebViewPopupPicked(PopupPickerMode, pickedData)
        return
    }

    if (IsObject(pickedData) && IsObject(PopupRuleProcEditCtrl)) {
        PopupRuleProcEditCtrl.Value := pickedData.process
        PopupRuleClassEditCtrl.Value := pickedData.class
        PopupRuleTitleEditCtrl.Value := pickedData.title
        if (PopupRuleNameEditCtrl.Value = "")
            PopupRuleNameEditCtrl.Value := pickedData.name
        if (pickedData.text != "")
            PopupRuleTextEditCtrl.Value := pickedData.text
        if (pickedData.buttons.Length > 0) {
            PopupRuleButtonEditCtrl.Delete()
            PopupRuleButtonEditCtrl.Add(pickedData.buttons)
        }
    }

    if (IsObject(PopupMgrGuiObj))
        PopupMgrGuiObj.Show()
    if (IsObject(PopupRuleGuiObj))
        PopupRuleGuiObj.Show()
}

CollectPopupWindowButtons(hwnd) {
    btns := []
    seen := Map()
    try {
        for ctrl in WinGetControls("ahk_id " . hwnd) {
            if (SubStr(ctrl, 1, 6) = "Button") {
                btnTxt := ""
                try btnTxt := ControlGetText(ctrl, "ahk_id " . hwnd)
                btnTxt := Trim(StrReplace(btnTxt, "&", ""))
                if (btnTxt != "" && !seen.Has(btnTxt)) {
                    seen[btnTxt] := 1
                    btns.Push(btnTxt)
                }
            }
        }
    }
    return btns
}

OnPopupRuleSaveBtn(*) {
    global PopupEditIndex, PopupRules
    global PopupRuleEnabledChkCtrl, PopupRuleNameEditCtrl, PopupRuleProcEditCtrl, PopupRuleClassEditCtrl
    global PopupRuleTitleEditCtrl, PopupRuleTextEditCtrl, PopupRuleActionDDLCtrl, PopupRuleButtonEditCtrl

    rProc := Trim(PopupRuleProcEditCtrl.Value)
    rClass := Trim(PopupRuleClassEditCtrl.Value)
    rTitle := Trim(PopupRuleTitleEditCtrl.Value)
    rText := Trim(PopupRuleTextEditCtrl.Value)
    rName := Trim(PopupRuleNameEditCtrl.Value)
    rBtn := Trim(PopupRuleButtonEditCtrl.Text)

    if (rProc = "") {
        MsgBox(L("Popup_ErrNoProc"), L("Popup_MgrTitle"), "Icon!")
        return
    }
    if (rClass = "" && rTitle = "" && rText = "") {
        MsgBox(L("Popup_ErrNoCondition"), L("Popup_MgrTitle"), "Icon!")
        return
    }
    if (rName = "")
        rName := rProc . (rTitle != "" ? " - " . SubStr(rTitle, 1, 28) : "")

    newRule := {
        enabled: (PopupRuleEnabledChkCtrl.Value ? 1 : 0),
        name: rName,
        process: rProc,
        class: rClass,
        title: rTitle,
        text: rText,
        action: PopupRuleActionDDLCtrl.Text,
        button: rBtn,
        _cClass: "", _cTitle: "", _cText: ""
    }

    if (PopupEditIndex >= 1 && PopupEditIndex <= PopupRules.Length)
        PopupRules[PopupEditIndex] := newRule
    else
        PopupRules.Push(newRule)

    SavePopupRules()
    RebuildPopupRulesIndex()
    RefreshPopupRulesListView()
    ClosePopupRuleGui()
}

ClosePopupRuleGui(*) {
    global PopupIsPicking, PopupRuleGuiObj, hPopupRuleGui
    if (PopupIsPicking)
        FinishPopupWindowPicker(false)
    if (IsObject(PopupRuleGuiObj)) {
        try PopupRuleGuiObj.Destroy()
        PopupRuleGuiObj := ""
    }
    hPopupRuleGui := 0
}

; ========================================================
; HỘP THOẠI NHẬT KÝ ĐÃ CHẶN
; ========================================================
OpenPopupBlockerLogGui() {
    global PopupLogGuiObj, hPopupLogGui, hPopupGui, PopupLogLVCtrl
    if (IsObject(PopupLogGuiObj) && hPopupLogGui && WinExist("ahk_id " . hPopupLogGui)) {
        RefreshPopupLogListView()
        PopupLogGuiObj.Show()
        return
    }

    ownerOpt := (hPopupGui && WinExist("ahk_id " . hPopupGui)) ? ("+Owner" . hPopupGui . " ") : ""
    PopupLogGuiObj := Gui(ownerOpt . "+AlwaysOnTop -MaximizeBox -MinimizeBox", L("Popup_LogTitle"))
    hPopupLogGui := PopupLogGuiObj.Hwnd
    SetGuiYellowIcon(hPopupLogGui)
    PopupLogGuiObj.BackColor := "F8F9FA"
    PopupLogGuiObj.SetFont("s9 Norm c1E293B", "Segoe UI")

    PopupLogLVCtrl := PopupLogGuiObj.AddListView("x14 y14 w540 h240 Grid NoSortHdr", [L("Popup_LogColTime"), L("Popup_ColProc"), L("Popup_LogColTitle"), L("Popup_ColAction")])
    PopupLogGuiObj.AddButton("x14 y264 w110 h26", L("Popup_BtnClearLog")).OnEvent("Click", OnPopupClearLogBtn)
    PopupLogGuiObj.AddButton("x464 y264 w90 h26", L("Set_Close")).OnEvent("Click", ClosePopupLogGui)

    PopupLogGuiObj.OnEvent("Close", ClosePopupLogGui)
    PopupLogGuiObj.OnEvent("Escape", ClosePopupLogGui)

    RefreshPopupLogListView()
    PopupLogGuiObj.Show("w568 h302 Center")
}

RefreshPopupLogListView() {
    global PopupBlockerLogs, PopupLogLVCtrl
    if (!IsObject(PopupLogLVCtrl))
        return
    PopupLogLVCtrl.Delete()
    if (IsObject(PopupBlockerLogs)) {
        for item in PopupBlockerLogs
            PopupLogLVCtrl.Add("", item.time, item.proc, item.title, item.action)
    }
    PopupLogLVCtrl.ModifyCol(1, 70)
    PopupLogLVCtrl.ModifyCol(2, 120)
    PopupLogLVCtrl.ModifyCol(3, 250)
    PopupLogLVCtrl.ModifyCol(4, 80)
}

OnPopupClearLogBtn(*) {
    global PopupBlockerLogs
    PopupBlockerLogs := []
    RefreshPopupLogListView()
}

ClosePopupLogGui(*) {
    global PopupLogGuiObj, hPopupLogGui, PopupLogLVCtrl
    if (IsObject(PopupLogGuiObj)) {
        try PopupLogGuiObj.Destroy()
        PopupLogGuiObj := ""
    }
    hPopupLogGui := 0
    PopupLogLVCtrl := ""
}
