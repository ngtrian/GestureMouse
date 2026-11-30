#Requires AutoHotkey v2.0
; PopupBlocker.ahk - Tự động phát hiện và chặn/đóng popup của phần mềm desktop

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

; GUI handles & controls
global PopupMgr := 0
global PopupLog := 0
global ogcListViewPopupLV := 0
global ogcListViewPopupLogLV := 0
global hPopupGui := 0
global hPopupEnableChk := 0
global hPopupLV := 0
global PopupLV := ""
global PopupEnableChk := 0
global PopupStatsLbl := ""
global hPopupRuleGui := 0
global hPopupLogGui := 0
global hPopupLogLV := 0
global PopupLogLV := ""
global hPopupPickFrame := 0
global PopupLastHoverHwnd := 0
global PopupLastFrameW := 0
global PopupLastFrameH := 0
global PopupCachedHoverTip := ""
global PopupPickerMode := "editor" ; "editor" hoặc "quick"

; State cho Rule Editor
global PopupEditIndex := 0
global PopupRuleEnabledChk := 1
global PopupRuleNameEdit := ""
global PopupRuleProcEdit := ""
global PopupRuleClassEdit := ""
global PopupRuleTitleEdit := ""
global PopupRuleTextEdit := ""
global PopupRuleActionDDL := ""
global PopupRuleButtonEdit := ""
global PopupRuleButtonLbl := ""
global PopupRulePickBtn := ""
global PopupIsPicking := 0

InitPopupBlocker() {
    global PopupBlockerEnabled, PopupPickHotkey, PopupPickRegHk, PopupRulesFilePath
    global PopupBlockerLogs, PopupPendingHwnds, PopupHandledCache, PopupPidCache, PopupWinEventHooks, PopupBlockerBlockedCount
    if (!IsObject(PopupBlockerLogs))
        PopupBlockerLogs := []
    if (!IsObject(PopupPendingHwnds))
        PopupPendingHwnds := Map()
    if (!IsObject(PopupHandledCache))
        PopupHandledCache := Map()
    if (!IsObject(PopupPidCache))
        PopupPidCache := Map()
    if (!IsObject(PopupWinEventHooks))
        PopupWinEventHooks := []
    if (PopupBlockerBlockedCount = "")
        PopupBlockerBlockedCount := 0
    if (PopupPickHotkey = "")
        PopupPickHotkey := "^!p"
    PopupPickRegHk := ""

    try {
        savedEnabled := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PopupBlockerEnabled")
        PopupBlockerEnabled := (savedEnabled = "1" || savedEnabled = 1) ? 1 : 0
    }
    try {
        savedPickHk := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PopupPickHotkey")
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
    if (!FileExist(appDir))
        DirCreate(appDir)
    return appDir . "\PopupRules.ini"
}

SavePopupBlockerSettings() {
    global PopupBlockerEnabled, PopupPickHotkey
    RegWrite((PopupBlockerEnabled ? 1 : 0), "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PopupBlockerEnabled")
    RegWrite(PopupPickHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "PopupPickHotkey")
}

ApplyPopupPickHotkey() {
    global PopupPickHotkey, PopupPickRegHk
    if (PopupPickRegHk != "") {
        try Hotkey(PopupPickRegHk, PopupPickHotkeyHandler, "Off")
        PopupPickRegHk := ""
    }
    if (PopupPickHotkey != "") {
        try {
            Hotkey(PopupPickHotkey, PopupPickHotkeyHandler, "On")
            PopupPickRegHk := PopupPickHotkey
        }
    }
}

PopupPickHotkeyHandler:
PopupPickHotkeyHandler()
return

FormatPopupPickHotkeyText(hk) {
    if ((IsSet(FormatHotkeyText) && FormatHotkeyText is Func))
        return FormatHotkeyText(hk)
    return hk
}

TogglePopupBlocker() {
    global PopupBlockerEnabled
    PopupBlockerEnabled := !PopupBlockerEnabled
    SavePopupBlockerSettings()
    ApplyPopupBlockerState()
    if ((IsSet(RebuildTrayMenu) && RebuildTrayMenu is Func))
        RebuildTrayMenu()
    if ((IsSet(UpdateTrayTip) && UpdateTrayTip is Func))
        UpdateTrayTip()
}

ApplyPopupBlockerState() {
    global PopupBlockerEnabled, PopupActiveRuleCount
    if (PopupBlockerEnabled && PopupActiveRuleCount > 0) {
        StartPopupWinEventHooks()
        ; Chỉ quét 1 lần lúc vừa bật/thêm rule, sau đó thuần 100% event-driven (0% polling)
        SetTimer(PopupBlocker_InitialScan,-100)
    } else {
        StopPopupWinEventHooks()
        SetTimer(PopupBlocker_InitialScan,0)
        SetTimer(PopupBlocker_ProcessQueue,0)
    }
}

StartPopupWinEventHooks() {
    global PopupWinEventHooks, PopupWinEventCallback
    if (PopupWinEventHooks.Length > 0)
        return

    if (!PopupWinEventCallback)
        PopupWinEventCallback := CallbackCreate(PopupBlocker_WinEventProc, "F", 7)

    ; WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS = 2
    ; EVENT_SYSTEM_FOREGROUND = 0x0003, EVENT_OBJECT_SHOW = 0x8002
    h1 := DllCall("SetWinEventHook", "UInt", 0x0003, "UInt", 0x0003, "Ptr", 0, "Ptr", PopupWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
    h2 := DllCall("SetWinEventHook", "UInt", 0x8002, "UInt", 0x8002, "Ptr", 0, "Ptr", PopupWinEventCallback, "UInt", 0, "UInt", 0, "UInt", 2, "Ptr")
    if (h1)
        PopupWinEventHooks.Push(h1)
    if (h2)
        PopupWinEventHooks.Push(h2)
}

StopPopupWinEventHooks() {
    global PopupWinEventHooks
    for _, hHook in PopupWinEventHooks {
        if (hHook)
            DllCall("UnhookWinEvent", "Ptr", hHook)
    }
    PopupWinEventHooks := []
}

CleanupPopupBlocker(*) {
    global PopupWinEventCallback
    StopPopupWinEventHooks()
    if (PopupWinEventCallback) {
        DllCall("GlobalFree", "Ptr", PopupWinEventCallback)
        PopupWinEventCallback := 0
    }
}

; Callback nhận sự kiện từ Windows - chỉ đẩy HWND vào queue rồi thoát ngay để không block hệ thống
PopupBlocker_WinEventProc(hWinEventHook, event, hwnd, idObject, idChild, dwEventThread, dwmsEventTime) {
    global PopupBlockerEnabled, PopupPendingHwnds
    if (!PopupBlockerEnabled || !hwnd || idObject != 0 || idChild != 0)
        return
    if (!IsObject(PopupPendingHwnds))
        PopupPendingHwnds := {}
    PopupPendingHwnds[hwnd] := 1 ;  V1toV2: Invalid Index errors?, try 'PopupPendingHwnds.Push(<val>)'
    SetTimer(PopupBlocker_ProcessQueue,-25)
}

PopupBlocker_ProcessQueue:
PopupBlocker_ProcessQueue()
return

ProcessPopupPendingQueue() {
    global PopupBlockerEnabled, PopupPendingHwnds
    if (!PopupBlockerEnabled) {
        PopupPendingHwnds := {}
        return
    }
    batch := PopupPendingHwnds
    PopupPendingHwnds := {}
    for hwnd, _ in batch {
        PopupBlocker_EvaluateWindow(hwnd)
    }
}

PopupBlocker_InitialScan:
PopupBlocker_InitialScan()
return

ScanVisiblePopupWindows() {
    global PopupBlockerEnabled, PopupActiveRuleCount
    if (!PopupBlockerEnabled || PopupActiveRuleCount <= 0)
        return

    owinList := WinGetList(,,,)
    awinList := Array()
    winList := owinList.Length
    For v in owinList
    {
        awinList.Push(v)
    }
    Loop awinList.Length {
        hwnd := awinList[A_Index]
        if (hwnd)
            PopupBlocker_EvaluateWindow(hwnd)
    }
}

PopupBlocker_GetWindowStyle(hwnd) {
    return DllCall(A_PtrSize = 8 ? "GetWindowLongPtrW" : "GetWindowLongW", "Ptr", hwnd, "Int", -16, "Ptr")
}

PopupBlocker_GetWindowClass(hwnd) {
    buf := Buffer(512, 0) ; V1toV2: if 'buf' is a UTF-16 string, use 'VarSetStrCapacity(&buf, 512)' and replace all instances of 'buf.Ptr' with 'StrPtr(buf)'
    DllCall("GetClassNameW", "Ptr", hwnd, "Str", buf, "Int", 256)
    return buf
}

PopupBlocker_GetWindowTitle(hwnd) {
    len := DllCall("GetWindowTextLengthW", "Ptr", hwnd)
    if (len <= 0)
        return ""
    buf := Buffer((len + 1) * 2, 0) ; V1toV2: if 'buf' is a UTF-16 string, use 'VarSetStrCapacity(&buf, (len + 1) * 2)' and replace all instances of 'buf.Ptr' with 'StrPtr(buf)'
    DllCall("GetWindowTextW", "Ptr", hwnd, "Str", buf, "Int", len + 1)
    return buf
}

PopupBlocker_GetProcessInfo(hwnd, &procName, &procLower) {
    global PopupPidCache
    if (!IsObject(PopupPidCache))
        PopupPidCache := {}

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
    ; PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
    hProc := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", pid, "Ptr")
    if (hProc) {
        size := 520
        fullPath := Buffer(size * 2, 0) ; V1toV2: if 'fullPath' is a UTF-16 string, use 'VarSetStrCapacity(&fullPath, size * 2)' and replace all instances of 'fullPath.Ptr' with 'StrPtr(fullPath)'
        ok := DllCall("Kernel32\QueryFullProcessImageNameW", "Ptr", hProc, "UInt", 0, "Str", fullPath, "UInt*", &size)
        DllCall("CloseHandle", "Ptr", hProc)
        if (ok && fullPath != "") {
            SplitPath(fullPath, &procName)
        }
    }
    if (procName = "")
        procName := WinGetProcessName("ahk_id " hwnd)
    if (procName = "")
        return false

    procLower := StrLower(procName)
    if (PopupPidCache.Count > 250)
        PopupPidCache := {}
    PopupPidCache[pid] := {name: procName, lower: procLower, ts: now} ;  V1toV2: Invalid Index errors?, try 'PopupPidCache.Push(<val>)'
    return true
}

PopupBlocker_EvaluateWindow(hwnd) {
    global PopupBlockerEnabled, PopupActiveRuleCount, PopupRulesByProc, PopupHandledCache
    if (!PopupBlockerEnabled || PopupActiveRuleCount <= 0 || !hwnd || !DllCall("IsWindowVisible", "Ptr", hwnd))
        return false

    ; Bỏ qua nhanh cửa sổ con (WS_CHILD = 0x40000000) qua Win32 API
    if (PopupBlocker_GetWindowStyle(hwnd) & 0x40000000)
        return false

    ; Cooldown tránh xử lý lặp lại cùng một HWND trong thời gian ngắn
    now := A_TickCount
    if (PopupHandledCache.Has(hwnd) && (now - PopupHandledCache[hwnd] < 1500))
        return false

    ; Lọc O(1) theo PID Cache + ProcessName trước khi đọc Class/Title/Text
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

    for _, rule in PopupRulesByProc[procLower] {
        if (rule._cClass && !PopupBlocker_MatchCompiled(winClass, rule._cClass))
            continue

        if (rule._cTitle && !PopupBlocker_MatchCompiled(winTitle, rule._cTitle))
            continue

        if (rule._cText) {
            if (!hasLoadedText) {
                winText := WinGetText("ahk_id " hwnd)
                hasLoadedText := true
            }
            if (!PopupBlocker_MatchCompiled(winText, rule._cText))
                continue
        }

        ; Đã khớp rule -> thực thi hành động
        PopupHandledCache[hwnd] := now ;  V1toV2: Invalid Index errors?, try 'PopupHandledCache.Push(<val>)'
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
    for _, k in toRemove
        PopupHandledCache.Delete(k)
}

PopupBlocker_IsSafeToSkip(hwnd, procLower, winClass) {
    ; Bỏ qua cửa sổ hệ thống cốt lõi
    if (procLower = "explorer.exe") {
        if (winClass = "Shell_TrayWnd" || winClass = "Shell_SecondaryTrayWnd" || winClass = "Progman" || winClass = "WorkerW" || winClass = "NotifyIconOverflowWindow")
            return true
    }
    if (procLower = "shellexperiencehost.exe" || procLower = "searchhost.exe" || procLower = "startmenuexperiencehost.exe")
        return true

    ; Bỏ qua hộp thoại Open / Save As chuẩn của Windows (#32770 có ComboBoxEx321 + Edit1)
    if (winClass = "#32770") {
        hCombo := ControlGetHwnd("ComboBoxEx321", "ahk_id " hwnd)
        hEdit := ControlGetHwnd("Edit1", "ahk_id " hwnd)
        if (hCombo && hEdit)
            return true
    }
    return false
}

PopupBlocker_CompilePattern(pattern) {
    if (pattern = "")
        return ""
    if (SubStr(pattern, 1, 6) = "regex:")
        return {isRegex: true, raw: SubStr(pattern, 7)}
    parts := []
    Loop Parse, pattern, "|"
    {
        part := Trim(A_LoopField)
        if (part != "")
            parts.Push(part)
    }
    return parts.Length ? {isRegex: false, parts: parts} : ""
}

PopupBlocker_MatchCompiled(haystack, compiled) {
    if (!IsObject(compiled))
        return true
    if (compiled.isRegex) {
        try {
            return (RegExMatch(haystack, compiled.raw) > 0)
        } Catch {
            return false
        }
    }
    for _, part in compiled.parts {
        if (InStr(haystack, part))
            return true
    }
    return false
}

PopupBlocker_ExecuteAction(hwnd, procName, winTitle, rule) {
    global PopupBlockerBlockedCount, PopupBlockerLogs, hPopupGui, PopupStatsLbl, hPopupLogGui
    action := rule.action
    if (action = "Hide") {
        WinHide("ahk_id " hwnd)
    } else if (action = "Minimize") {
        WinMinimize("ahk_id " hwnd)
    } else if (action = "Click" && rule.button != "") {
        btnText := rule.button
        ControlClick(btnText, "ahk_id " hwnd, , , , "NA")
    } else {
        ; Mặc định: Close
        PostMessage(0x0010, 0, 0, , "ahk_id " hwnd) ; WM_CLOSE
    }

    if (!IsObject(PopupBlockerLogs))
        PopupBlockerLogs := []
    PopupBlockerBlockedCount++
    timeStr := FormatTime(, "HH:mm:ss")
    PopupBlockerLogs.InsertAt(1, {time: timeStr, proc: procName, title: (winTitle != "" ? winTitle : rule.name), action: action, ruleName: rule.name})
    if (PopupBlockerLogs.Length > 100)
        PopupBlockerLogs.Pop()

    if (hPopupGui && WinExist("ahk_id " . hPopupGui)) {
        ogcPopupStatsLbl.Value := Format(L("Popup_StatsFormat"), PopupBlockerBlockedCount)
    }
    if (hPopupLogGui && WinExist("ahk_id " . hPopupLogGui)) {
        RefreshPopupLogListView()
    }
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

    countStr := IniRead(PopupRulesFilePath, "Meta", "Count", 0)
    count := countStr + 0
    Loop count {
        sec := "Rule_" . A_Index
        rEnabled := IniRead(PopupRulesFilePath, sec, "Enabled", 1)
        rName := IniRead(PopupRulesFilePath, sec, "Name")
        rProc := IniRead(PopupRulesFilePath, sec, "Process")
        rClass := IniRead(PopupRulesFilePath, sec, "Class")
        rTitle := IniRead(PopupRulesFilePath, sec, "Title")
        rText := IniRead(PopupRulesFilePath, sec, "Text")
        rAction := IniRead(PopupRulesFilePath, sec, "Action", "Close")
        rButton := IniRead(PopupRulesFilePath, sec, "Button")

        if (rProc != "") {
            PopupRules.Push({enabled: (rEnabled = "1" ? 1 : 0)
                , name: rName
                , process: rProc
                , class: rClass
                , title: rTitle
                , text: rText
                , action: (rAction != "" ? rAction : "Close")
                , button: rButton})
        }
    }
    RebuildPopupRulesIndex()
}

SavePopupRules() {
    global PopupRules, PopupRulesFilePath
    if (FileExist(PopupRulesFilePath))
        Try FileDelete(PopupRulesFilePath)

    count := PopupRules.Length
    IniWrite(count, PopupRulesFilePath, "Meta", "Count")
    for idx, rule in PopupRules {
        sec := "Rule_" . idx
        IniWrite((rule.enabled ? 1 : 0), PopupRulesFilePath, sec, "Enabled")
        IniWrite(rule.name, PopupRulesFilePath, sec, "Name")
        IniWrite(rule.process, PopupRulesFilePath, sec, "Process")
        IniWrite(rule.class, PopupRulesFilePath, sec, "Class")
        IniWrite(rule.title, PopupRulesFilePath, sec, "Title")
        IniWrite(rule.text, PopupRulesFilePath, sec, "Text")
        IniWrite(rule.action, PopupRulesFilePath, sec, "Action")
        IniWrite(rule.button, PopupRulesFilePath, sec, "Button")
    }
}

RebuildPopupRulesIndex() {
    global PopupRules, PopupRulesByProc, PopupActiveRuleCount
    PopupRulesByProc := Map()
    PopupActiveRuleCount := 0
    for _, rule in PopupRules {
        if (!rule.enabled || rule.process = "")
            continue
        if (rule.class = "" && rule.title = "" && rule.text = "")
            continue

        rule._cClass := PopupBlocker_CompilePattern(rule.class)
        rule._cTitle := PopupBlocker_CompilePattern(rule.title)
        rule._cText  := PopupBlocker_CompilePattern(rule.text)

        tmpProc := rule.process
        procLower := StrLower(tmpProc)
        if (!PopupRulesByProc.Has(procLower))
            PopupRulesByProc[procLower] := [] ;  V1toV2: Invalid Index errors?, try 'PopupRulesByProc.Push(<val>)'
        PopupRulesByProc[procLower].Push(rule)
        PopupActiveRuleCount++
    }
    ApplyPopupBlockerState()
}

CreateDefaultPopupRules() {
    global PopupRules
    PopupRules := []
    PopupRules.Push({enabled: 1, name: "WinRAR - License Reminder", process: "WinRAR.exe", class: "#32770", title: "Please purchase WinRAR|WinRAR Evaluation", text: "", action: "Close", button: ""})
    PopupRules.Push({enabled: 1, name: "IDM - Update Available", process: "IDMan.exe", class: "#32770", title: "Internet Download Manager Update|New version of IDM", text: "", action: "Close", button: ""})
    PopupRules.Push({enabled: 1, name: "IDM - Registration Prompt", process: "IDMan.exe", class: "#32770", title: "Internet Download Manager Registration", text: "", action: "Close", button: ""})
    PopupRules.Push({enabled: 1, name: "Adobe Reader - Updater", process: "AdobeARM.exe", class: "", title: "Adobe Reader|Update", text: "", action: "Close", button: ""})
    PopupRules.Push({enabled: 0, name: "Driver Booster - Promo / Pro", process: "DriverBooster.exe", class: "", title: "Special Offer|Upgrade|PRO|Update", text: "", action: "Close", button: ""})
    PopupRules.Push({enabled: 0, name: "Zalo - Update / Promo Popup", process: "Zalo.exe", class: "Qt5QWindowPopupDropShadowSaveBits", title: "Cập nhật|Update|Quảng cáo", text: "", action: "Close", button: ""})
    PopupRules.Push({enabled: 0, name: "Teams - Update Notification", process: "ms-teams.exe", class: "", title: "Update|Cập nhật", text: "", action: "Close", button: ""})
}

; ========================================================
; GIAO DIỆN QUẢN LÝ CHẶN POPUP
; ========================================================
OpenPopupBlockerGui() {
    global PopupMgr, ogcListViewPopupLV
    global hPopupGui, hPopupEnableChk, hPopupLV, PopupLV, PopupEnableChk, PopupStatsLbl
    global PopupBlockerEnabled, PopupBlockerBlockedCount, hSettingsGui

    if (hPopupGui && WinExist(hPopupGui) && PopupMgr) {
        RefreshPopupRulesListView()
        PopupMgr.Show()
        WinActivate(hPopupGui)
        return
    }

    ownerOpt := (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui)) ? "+Owner" hSettingsGui : ""
    PopupMgr := Gui(ownerOpt " +AlwaysOnTop -MaximizeBox -MinimizeBox", L("Popup_MgrTitle")), hPopupGui := PopupMgr.Hwnd
    PopupMgr.OnEvent("Close", PopupMgrGuiClose)
    PopupMgr.OnEvent("Escape", PopupMgrGuiEscape)
    PopupMgr.BackColor := "F8F9FA"
    PopupMgr.SetFont("s9.5 Bold c1E293B", "Segoe UI")
    ogcCheckboxPopupEnableChk := PopupMgr.Add("Checkbox", "x16 y12 w360 h22 vPopupEnableChk Checked" PopupBlockerEnabled, L("Popup_EnableLabel")), hPopupEnableChk := ogcCheckboxPopupEnableChk.hwnd
    ogcCheckboxPopupEnableChk.OnEvent("Click", OnPopupMgrToggleEnable.Bind("Normal"))

    PopupMgr.SetFont("s9 Norm c475569", "Segoe UI")
    ogcTextPopupStatsLbl := PopupMgr.Add("Text", "x386 y14 w240 h20 Right vPopupStatsLbl", Format(L("Popup_StatsFormat"), PopupBlockerBlockedCount))

    PopupMgr.SetFont("s9 Norm c1E293B", "Segoe UI")
    ogcListViewPopupLV := PopupMgr.Add("ListView", "x16 y42 w610 h270 Checked Grid NoSortHdr vPopupLV", [L("Popup_ColName"), L("Popup_ColProc"), L("Popup_ColMatch"), L("Popup_ColAction")]), hPopupLV := ogcListViewPopupLV.hwnd
    ogcListViewPopupLV.OnEvent("ItemCheck", OnPopupItemCheck)
    ogcListViewPopupLV.OnEvent("DoubleClick", OnPopupListViewDoubleClick)

    ogcButtonLPopup_QuickPickBtn := PopupMgr.Add("Button", "x16 y322 w138 h28", L("Popup_QuickPickBtn"))
    ogcButtonLPopup_QuickPickBtn.OnEvent("Click", OnPopupQuickPickBtn.Bind("Normal"))
    ogcButtonLPopup_BtnAdd := PopupMgr.Add("Button", "x160 y322 w100 h28", L("Popup_BtnAdd"))
    ogcButtonLPopup_BtnAdd.OnEvent("Click", OnPopupAddBtn.Bind("Normal"))
    ogcButtonLPopup_BtnEdit := PopupMgr.Add("Button", "x266 y322 w76 h28", L("Popup_BtnEdit"))
    ogcButtonLPopup_BtnEdit.OnEvent("Click", OnPopupEditBtn.Bind("Normal"))
    ogcButtonLPopup_BtnDelete := PopupMgr.Add("Button", "x348 y322 w76 h28", L("Popup_BtnDelete"))
    ogcButtonLPopup_BtnDelete.OnEvent("Click", OnPopupDeleteBtn.Bind("Normal"))
    ogcButtonLPopup_BtnLog := PopupMgr.Add("Button", "x430 y322 w94 h28", L("Popup_BtnLog"))
    ogcButtonLPopup_BtnLog.OnEvent("Click", OnPopupLogBtn.Bind("Normal"))
    ogcButtonLSet_Close := PopupMgr.Add("Button", "x530 y322 w96 h28", L("Set_Close"))
    ogcButtonLSet_Close.OnEvent("Click", OnPopupCloseBtn.Bind("Normal"))

    PopupMgr.SetFont("s8.5 Norm c64748B", "Segoe UI")
    PopupMgr.Add("Text", "x16 y358 w610 h20", L("Popup_HintSafety"))

    RefreshPopupRulesListView()
    PopupMgr.Title := L("Popup_MgrTitle")
    PopupMgr.Show("w642 h386 Center")
}

RefreshPopupRulesListView() {
    global PopupRules, hPopupLV, ogcListViewPopupLV
    if (!hPopupLV || !ogcListViewPopupLV)
        return
    ogcListViewPopupLV.Delete()
    for _, rule in PopupRules {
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

        checkOpt := rule.enabled ? "Check" : ""
        ogcListViewPopupLV.Add(checkOpt, rule.name, rule.process, matchSummary, actTxt)
    }
    ogcListViewPopupLV.ModifyCol(1, 170)
    ogcListViewPopupLV.ModifyCol(2, 115)
    ogcListViewPopupLV.ModifyCol(3, 210)
    ogcListViewPopupLV.ModifyCol(4, 90)
}

OnPopupMgrToggleEnable:
OnPopupMgrToggleEnable()
return

OnPopupListViewEvent:
OnPopupListViewEvent()
return

OnPopupQuickPickBtn:
OnPopupQuickPickBtn()
return

OnPopupAddBtn:
OnPopupAddBtn()
return

OnPopupEditBtn:
OnPopupEditBtn()
return

OnPopupDeleteBtn:
OnPopupDeleteBtn()
return

OnPopupLogBtn:
OnPopupLogBtn()
return

OnPopupCloseBtn:
OnPopupCloseBtn()
return
PopupMgrGuiClose:
PopupMgrGuiClose()
return
PopupMgrGuiEscape:
PopupMgrGuiEscape()
return

; ========================================================
; HỘP THOẠI THÊM / SỬA RULE + BẮT CỬA SỔ MẪU (WINDOW PICKER)
; ========================================================
OpenPopupRuleEditor(editIdx := 0, prefill := "") {
    global hPopupRuleGui, hPopupGui, PopupEditIndex, PopupRules
    global PopupRuleEnabledChk, PopupRuleNameEdit, PopupRuleProcEdit, PopupRuleClassEdit
    global PopupRuleTitleEdit, PopupRuleTextEdit, PopupRuleActionDDL, PopupRuleButtonEdit, PopupRuleButtonLbl, PopupRulePickBtn

    PopupEditIndex := editIdx
    initBtns := ""
    if (editIdx >= 1 && editIdx <= PopupRules.Length) {
        r := PopupRules[editIdx]
        initEn := r.enabled
        initName := r.name
        initProc := r.process
        initClass := r.class
        initTitle := r.title
        initText := r.text
        initAct := r.action
        initBtn := r.button
        dlgTitle := L("Popup_EditRuleTitle")
    } else if (IsObject(prefill)) {
        initEn := 1
        initName := prefill.name
        initProc := prefill.process
        initClass := prefill.class
        initTitle := prefill.title
        initText := prefill.text
        initAct := "Close"
        initBtn := ""
        initBtns := prefill.buttons
        dlgTitle := L("Popup_AddRuleTitle")
    } else {
        initEn := 1
        initName := ""
        initProc := ""
        initClass := ""
        initTitle := ""
        initText := ""
        initAct := "Close"
        initBtn := ""
        dlgTitle := L("Popup_AddRuleTitle")
    }

    if (hPopupRuleGui && WinExist("ahk_id " . hPopupRuleGui))
        Try PopupRule.Destroy()

    ownerOpt := (hPopupGui && WinExist("ahk_id " . hPopupGui)) ? "+Owner" . hPopupGui : ""
    PopupRule := Gui(ownerOpt . " +AlwaysOnTop -MaximizeBox -MinimizeBox", dlgTitle), hPopupRuleGui := PopupRule.Hwnd
    PopupRule.OnEvent("Close", PopupRuleGuiClose)
    PopupRule.OnEvent("Escape", PopupRuleGuiEscape)
    PopupRule.BackColor := "F8F9FA"
    PopupRule.SetFont("s9 Norm c1E293B", "Segoe UI")

    ogcButtonPopupRulePickBtn := PopupRule.Add("Button", "x16 y12 w418 h30 vPopupRulePickBtn", L("Popup_PickWindowBtn"))
    ogcButtonPopupRulePickBtn.OnEvent("Click", OnPopupStartWindowPicker.Bind("Normal"))

    PopupRule.Add("Text", "x16 y54 w110 h20", L("Popup_FieldName"))
    ogcPopupRuleNameEdit := PopupRule.Add("Edit", "x130 y51 w304 h23 vPopupRuleNameEdit", initName)

    PopupRule.Add("Text", "x16 y86 w110 h20", L("Popup_FieldProc"))
    ogcPopupRuleProcEdit := PopupRule.Add("Edit", "x130 y83 w304 h23 vPopupRuleProcEdit", initProc)

    PopupRule.Add("Text", "x16 y118 w110 h20", L("Popup_FieldClass"))
    ogcPopupRuleClassEdit := PopupRule.Add("Edit", "x130 y115 w304 h23 vPopupRuleClassEdit", initClass)

    PopupRule.Add("Text", "x16 y150 w110 h20", L("Popup_FieldTitle"))
    ogcPopupRuleTitleEdit := PopupRule.Add("Edit", "x130 y147 w304 h23 vPopupRuleTitleEdit", initTitle)

    PopupRule.Add("Text", "x16 y182 w110 h20", L("Popup_FieldText"))
    ogcPopupRuleTextEdit := PopupRule.Add("Edit", "x130 y179 w304 h23 vPopupRuleTextEdit", initText)

    actIdx := (initAct = "Hide") ? 2 : (initAct = "Minimize") ? 3 : (initAct = "Click") ? 4 : 1
    PopupRule.Add("Text", "x16 y214 w110 h20", L("Popup_FieldAction"))
    ogcDropDownListPopupRuleActionDDL := PopupRule.Add("DropDownList", "x130 y211 w304 vPopupRuleActionDDL Choose" . actIdx, ["Close", "Hide", "Minimize", "Click"])
    ogcDropDownListPopupRuleActionDDL.OnEvent("Change", OnPopupActionDDLChange.Bind("Normal"))

    ogcTextPopupRuleButtonLbl := PopupRule.Add("Text", "x16 y246 w110 h20 vPopupRuleButtonLbl", L("Popup_FieldButton"))
    btnList := (initBtns != "") ? initBtns : ((initBtn != "") ? initBtn . "||Close|Cancel|Later|No|OK" : "Close|Cancel|Later|No|OK")
    ogcComboBoxPopupRuleButtonEdit := PopupRule.Add("ComboBox", "x130 y243 w304 vPopupRuleButtonEdit", StrSplit(btnList, "|")) ; V1toV2: Ensure ComboBox has correct choose value
    if (initBtn != "")
        ogcComboBoxPopupRuleButtonEdit.Text := initBtn

    ogcCheckboxPopupRuleEnabledChk := PopupRule.Add("Checkbox", "x130 y276 w250 h22 vPopupRuleEnabledChk Checked" . initEn, L("Popup_FieldEnabled"))

    ogcButtonLPopup_BtnSave := PopupRule.Add("Button", "x246 y308 w90 h28 Default", L("Popup_BtnSave"))
    ogcButtonLPopup_BtnSave.OnEvent("Click", OnPopupRuleSaveBtn.Bind("Normal"))
    ogcButtonLPopup_BtnCancel := PopupRule.Add("Button", "x344 y308 w90 h28", L("Popup_BtnCancel"))
    ogcButtonLPopup_BtnCancel.OnEvent("Click", PopupRuleGuiClose.Bind("Normal"))

    btnEnable := (actIdx = 4) ? 1 : 0
    ogcComboBoxPopupRuleButtonEdit.%"Enable" btnEnable%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
    PopupRule.Title := dlgTitle
    PopupRule.Show("w450 h350 Center")
}

OnPopupActionDDLChange:
OnPopupActionDDLChange()
return

OnPopupStartWindowPicker:
OnPopupStartWindowPicker()
return

StartPopupWindowPicker(mode := "editor") {
    global PopupIsPicking, PopupPickerMode, hPopupRuleGui, hPopupGui, hSettingsGui
    global PopupLastHoverHwnd, PopupLastFrameW, PopupLastFrameH, PopupCachedHoverTip
    if (PopupIsPicking)
        return
    PopupIsPicking := 1
    PopupPickerMode := mode
    PopupLastHoverHwnd := 0
    PopupLastFrameW := 0
    PopupLastFrameH := 0
    PopupCachedHoverTip := L("Popup_PickGuideTip")

    if (hPopupRuleGui)
        PopupRule.Hide()
    if (hPopupGui)
        PopupMgr.Hide()
    if (mode = "quick" && hSettingsGui && WinExist("ahk_id " . hSettingsGui))
        Settings.Hide()

    ; Đổi con trỏ chuột sang Crosshair để báo hiệu chế độ chọn cửa sổ
    hCross := DllCall("LoadCursor", "Ptr", 0, "Ptr", 32515, "Ptr")
    if (hCross) {
        for _, cid in [32512, 32513, 32649] {
            hCopy := DllCall("CopyIcon", "Ptr", hCross, "Ptr")
            DllCall("SetSystemCursor", "Ptr", hCopy, "UInt", cid)
        }
    }

    ToolTip(PopupCachedHoverTip)
    SetTimer(PopupPicker_TrackHover,45)
    Hotkey("*LButton", OnPopupPickConfirm, "On")
    Hotkey("Esc", OnPopupPickCancel, "On")
}

PopupPicker_TrackHover:
PopupPicker_TrackHover()
return

UpdatePopupPickerHover() {
    global PopupIsPicking, PopupLastHoverHwnd, PopupCachedHoverTip, hPopupPickFrame, hPopupRuleGui, hPopupGui, hSettingsGui
    if (!PopupIsPicking)
        return

    MouseGetPos(&mx, &my, &hoverHwnd)
    if (!hoverHwnd || hoverHwnd = hPopupPickFrame || hoverHwnd = hPopupRuleGui || hoverHwnd = hPopupGui || hoverHwnd = hSettingsGui)
        return

    if (hoverHwnd != PopupLastHoverHwnd) {
        PopupLastHoverHwnd := hoverHwnd
        hProc := WinGetProcessName("ahk_id " hoverHwnd)
        hClass := WinGetClass("ahk_id " hoverHwnd)
        hTitle := WinGetTitle("ahk_id " hoverHwnd)
        WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " hoverHwnd)
        if (ww > 0 && wh > 0)
            ShowPopupPickHighlightFrame(wx, wy, ww, wh)

        shortTitle := StrLen(hTitle) > 45 ? SubStr(hTitle, 1, 45) . "..." : hTitle
        PopupCachedHoverTip := L("Popup_PickGuideTip") . "`n[" . hProc . "]  Class: " . hClass . (shortTitle != "" ? "`nTitle: " . shortTitle : "")
    }
    ToolTip(PopupCachedHoverTip, (mx + 18), (my + 18))
}

ShowPopupPickHighlightFrame(x, y, w, h) {
    global hPopupPickFrame, PopupLastFrameW, PopupLastFrameH
    b := 3
    if (!hPopupPickFrame || !WinExist("ahk_id " . hPopupPickFrame)) {
        PopupPickFrame := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20"), hPopupPickFrame := PopupPickFrame.Hwnd
        PopupPickFrame.BackColor := "FF5722"
        PopupLastFrameW := 0
        PopupLastFrameH := 0
    }
    PopupPickFrame.Show("NoActivate x" . x . " y" . y . " w" . w . " h" . h)
    if (w != PopupLastFrameW || h != PopupLastFrameH) {
        PopupLastFrameW := w
        PopupLastFrameH := h
        ix := b, iy := b, iw := w - b, ih := h - b
        if (iw > ix && ih > iy) {
            WinSetRegion("0-0 " w "-0 " w "-" h " 0-" h " 0-0  " ix "-" iy " " iw "-" iy " " iw "-" ih " " ix "-" ih " " ix "-" iy, "ahk_id " hPopupPickFrame)
        }
    }
}

HidePopupPickHighlightFrame() {
    global hPopupPickFrame, PopupLastFrameW, PopupLastFrameH
    if (hPopupPickFrame && WinExist("ahk_id " . hPopupPickFrame))
        Try PopupPickFrame.Destroy()
    hPopupPickFrame := 0
    PopupLastFrameW := 0
    PopupLastFrameH := 0
}

OnPopupPickConfirm:
OnPopupPickConfirm()
return

OnPopupPickCancel:
OnPopupPickCancel()
return

FinishPopupWindowPicker(confirmed) {
    global PopupIsPicking, PopupPickerMode, hPopupRuleGui, hPopupGui, hSettingsGui, hPopupPickFrame, PopupLastHoverHwnd
    SetTimer(PopupPicker_TrackHover,0)
    Hotkey("*LButton", "Off")
    Hotkey("Esc", "Off")
    ToolTip()
    HidePopupPickHighlightFrame()
    DllCall("SystemParametersInfo", "UInt", 0x57, "UInt", 0, "Ptr", 0, "UInt", 0)
    PopupIsPicking := 0

    pickedData := ""
    if (confirmed) {
        MouseGetPos(, , &pickedHwnd)
        if (!pickedHwnd || pickedHwnd = hPopupPickFrame)
            pickedHwnd := PopupLastHoverHwnd
        if (pickedHwnd && pickedHwnd != hPopupRuleGui && pickedHwnd != hPopupGui && pickedHwnd != hSettingsGui) {
            pProc := WinGetProcessName("ahk_id " pickedHwnd)
            pClass := WinGetClass("ahk_id " pickedHwnd)
            pTitle := WinGetTitle("ahk_id " pickedHwnd)
            suggestedName := pProc . (pTitle != "" ? " - " . SubStr(pTitle, 1, 28) : "")
            pTextHint := ""
            if (pTitle = "") {
                pText := WinGetText("ahk_id " pickedHwnd)
                Loop Parse, pText, "`n", "`r"
                {
                    lineTxt := Trim(A_LoopField)
                    if (StrLen(lineTxt) >= 4) {
                        pTextHint := SubStr(lineTxt, 1, 60)
                        break
                    }
                }
            }
            btnItems := CollectPopupWindowButtons(pickedHwnd)
            pickedData := {name: suggestedName, process: pProc, class: pClass, title: pTitle, text: pTextHint, buttons: btnItems}
        }
    }

    if (PopupPickerMode = "quick") {
        if (hSettingsGui && WinExist("ahk_id " . hSettingsGui))
            Settings.Show()
        if (hPopupGui)
            PopupMgr.Show()
        if (IsObject(pickedData))
            OpenPopupRuleEditor(0, pickedData)
        return
    }

    if (IsObject(pickedData)) {
        ogcPopupRuleProcEdit.Value := pickedData.process
        ogcPopupRuleClassEdit.Value := pickedData.class
        ogcPopupRuleTitleEdit.Value := pickedData.title
        curName := ogcPopupRuleNameEdit.Value
        if (curName = "")
            ogcPopupRuleNameEdit.Value := pickedData.name
        if (pickedData.text != "")
            ogcPopupRuleTextEdit.Value := pickedData.text
        if (pickedData.buttons != "") {
            ogcComboBoxPopupRuleButtonEdit.Delete()
            ogcComboBoxPopupRuleButtonEdit.Add(StrSplit(pickedData.buttons, "|"))
        }
    }

    if (hPopupGui)
        PopupMgr.Show()
    if (hPopupRuleGui)
        PopupRule.Show()
}

CollectPopupWindowButtons(hwnd) {
    octrlList := WinGetControls("ahk_id " hwnd,,,)
    For v in octrlList
    {
        ctrlList .= A_index=1 ? v : "`r`n" v
    }
    btns := ""
    seen := Map()
    Loop Parse, ctrlList, "`n"
    {
        ctrl := Trim(A_LoopField)
        if (SubStr(ctrl, 1, 6) = "Button") {
            btnTxt := ControlGetText(ctrl, "ahk_id " hwnd)
            btnTxt := Trim(StrReplace(btnTxt, "&", ""))
            if (btnTxt != "" && !seen.Has(btnTxt)) {
                seen[btnTxt] := 1 ;  V1toV2: Invalid Index errors?, try 'seen.Push(<val>)'
                btns .= (btns = "" ? "" : "|") . btnTxt
            }
        }
    }
    return btns
}

OnPopupRuleSaveBtn:
OnPopupRuleSaveBtn()
return

PopupRuleGuiClose:
PopupRuleGuiClose()
return
PopupRuleGuiEscape:
PopupRuleGuiEscape()
return

; ========================================================
; HỘP THOẠI NHẬT KÝ ĐÃ CHẶN
; ========================================================
OpenPopupBlockerLogGui() {
    global PopupLog, ogcListViewPopupLogLV
    global hPopupLogGui, hPopupLogLV, hPopupGui, PopupLogLV, PopupBlockerLogs
    if (hPopupLogGui && WinExist(hPopupLogGui) && PopupLog) {
        RefreshPopupLogListView()
        PopupLog.Show()
        return
    }

    PopupLog := Gui("+Owner" hPopupGui " +AlwaysOnTop -MaximizeBox -MinimizeBox", L("Popup_LogTitle")), hPopupLogGui := PopupLog.Hwnd
    PopupLog.OnEvent("Close", PopupLogGuiClose)
    PopupLog.OnEvent("Escape", PopupLogGuiEscape)
    PopupLog.BackColor := "F8F9FA"
    PopupLog.SetFont("s9 Norm c1E293B", "Segoe UI")
    ogcListViewPopupLogLV := PopupLog.Add("ListView", "x14 y14 w540 h240 Grid NoSortHdr vPopupLogLV", [L("Popup_LogColTime"), L("Popup_ColProc"), L("Popup_LogColTitle"), L("Popup_ColAction")]), hPopupLogLV := ogcListViewPopupLogLV.hwnd
    ogcButtonLPopup_BtnClearLog := PopupLog.Add("Button", "x14 y264 w110 h26", L("Popup_BtnClearLog"))
    ogcButtonLPopup_BtnClearLog.OnEvent("Click", OnPopupClearLogBtn.Bind("Normal"))
    ogcButtonLSet_Close := PopupLog.Add("Button", "x464 y264 w90 h26", L("Set_Close"))
    ogcButtonLSet_Close.OnEvent("Click", PopupLogGuiClose.Bind("Normal"))

    RefreshPopupLogListView()
    PopupLog.Title := L("Popup_LogTitle")
    PopupLog.Show("w568 h302 Center")
}

RefreshPopupLogListView() {
    global PopupBlockerLogs, hPopupLogLV, ogcListViewPopupLogLV
    if (!ogcListViewPopupLogLV)
        return
    ogcListViewPopupLogLV.Delete()
    if (IsObject(PopupBlockerLogs)) {
        for _, item in PopupBlockerLogs {
            ogcListViewPopupLogLV.Add("", item.time, item.proc, item.title, item.action)
        }
    }
    ogcListViewPopupLogLV.ModifyCol(1, 70)
    ogcListViewPopupLogLV.ModifyCol(2, 120)
    ogcListViewPopupLogLV.ModifyCol(3, 250)
    ogcListViewPopupLogLV.ModifyCol(4, 80)
}

OnPopupClearLogBtn:
OnPopupClearLogBtn()
return

PopupLogGuiClose:
PopupLogGuiClose()
return
PopupLogGuiEscape:
PopupLogGuiEscape()
return

;###############  V1toV2 FUNCS  ###############
PopupPickHotkeyHandler(ThisHotkey:="") { ; V1toV2: Lbl->Func
    global
    if (PopupIsPicking)
        FinishPopupWindowPicker(false)
    else
        StartPopupWindowPicker("quick")
return
}
;##############################################
PopupBlocker_ProcessQueue() { ; V1toV2: Lbl->Func
    global
    ProcessPopupPendingQueue()
return
}
;##############################################
PopupBlocker_InitialScan() { ; V1toV2: Lbl->Func
    global
    ScanVisiblePopupWindows()
return
}
;##############################################
OnPopupMgrToggleEnable(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := PopupMgr.Submit(0)
    Try PopupEnableChk := oSaved.PopupEnableChk
    Try PopupLV := oSaved.PopupLV
    PopupBlockerEnabled := PopupEnableChk ? 1 : 0
    SavePopupBlockerSettings()
    ApplyPopupBlockerState()
    if ((IsSet(RebuildTrayMenu) && RebuildTrayMenu is Func))
        RebuildTrayMenu()
    if ((IsSet(UpdateTrayTip) && UpdateTrayTip is Func))
        UpdateTrayTip()
    if ((IsSet(SyncPopupBlockerSettingsUI) && SyncPopupBlockerSettingsUI is Func))
        SyncPopupBlockerSettingsUI()
return
}
;##############################################
OnPopupItemCheck(lv, row, checked) {
    global PopupRules
    if (row >= 1 && row <= PopupRules.Length) {
        isChecked := checked ? 1 : 0
        if (PopupRules[row].enabled != isChecked) {
            PopupRules[row].enabled := isChecked
            SavePopupRules()
            RebuildPopupRulesIndex()
        }
    }
}

OnPopupListViewDoubleClick(lv, row) {
    if (row >= 1)
        OpenPopupRuleEditor(row)
}
;##############################################
OnPopupQuickPickBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    StartPopupWindowPicker("quick")
return
}
;##############################################
OnPopupAddBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    OpenPopupRuleEditor(0)
return
}
;##############################################
OnPopupEditBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    ;Gui, PopupMgr:Default ; V1toV2: removed, but applied
    V1toV2_LineFill := true ; remove me after inspection
    ;Gui, PopupMgr:ListView, PopupLV ; V1toV2: removed, but applied
    V1toV2_LineFill := true ; remove me after inspection
    selRow := ogcListViewPopupLV.GetNext(0,"Focused")
    if (!selRow)
        selRow := ogcListViewPopupLV.GetNext(0)
    if (selRow >= 1)
        OpenPopupRuleEditor(selRow)
return
}
;##############################################
OnPopupDeleteBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    ;Gui, PopupMgr:Default ; V1toV2: removed, but applied
    V1toV2_LineFill := true ; remove me after inspection
    ;Gui, PopupMgr:ListView, PopupLV ; V1toV2: removed, but applied
    V1toV2_LineFill := true ; remove me after inspection
    selRow := ogcListViewPopupLV.GetNext(0,"Focused")
    if (!selRow)
        selRow := ogcListViewPopupLV.GetNext(0)
    if (selRow >= 1 && selRow <= PopupRules.Length) {
        PopupRules.RemoveAt(selRow)
        SavePopupRules()
        RebuildPopupRulesIndex()
        RefreshPopupRulesListView()
    }
return
}
;##############################################
OnPopupLogBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    OpenPopupBlockerLogGui()
return
}
;##############################################
OnPopupCloseBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
PopupMgrGuiEscape()
}
;##############################################
PopupMgrGuiClose(*) { ; V1toV2: Lbl->Func
global
PopupMgrGuiEscape()
}
;##############################################
PopupMgrGuiEscape(*) { ; V1toV2: Lbl->Func
    global
    Try PopupMgr.Destroy()
    hPopupGui := 0
    hPopupLV := 0
return
}
;##############################################
OnPopupActionDDLChange(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := PopupRule.Submit(0)
    Try PopupRuleEnabledChk := oSaved.PopupRuleEnabledChk
    Try PopupRuleButtonEdit := oSaved.PopupRuleButtonEdit
    Try PopupRuleActionDDL := oSaved.PopupRuleActionDDL
    Try PopupRuleClassEdit := oSaved.PopupRuleClassEdit
    Try PopupRuleNameEdit := oSaved.PopupRuleNameEdit
    Try PopupRuleProcEdit := oSaved.PopupRuleProcEdit
    Try PopupRuleTextEdit := oSaved.PopupRuleTextEdit
    Try PopupRuleTitleEdit := oSaved.PopupRuleTitleEdit
    isClick := (PopupRuleActionDDL = "Click") ? 1 : 0
    ogcComboBoxPopupRuleButtonEdit.%"Enable" isClick%() ; V1toV2: SubCommand passed as variable, check variable contents and docs
return
}
;##############################################
OnPopupStartWindowPicker(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    StartPopupWindowPicker("editor")
return
}
;##############################################
PopupPicker_TrackHover() { ; V1toV2: Lbl->Func
    global
    UpdatePopupPickerHover()
return
}
;##############################################
OnPopupPickConfirm(ThisHotkey:="") { ; V1toV2: Lbl->Func
    global
    FinishPopupWindowPicker(true)
return
}
;##############################################
OnPopupPickCancel(ThisHotkey:="") { ; V1toV2: Lbl->Func
    global
    FinishPopupWindowPicker(false)
return
}
;##############################################
OnPopupRuleSaveBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    oSaved := PopupRule.Submit(0)
    Try PopupRuleEnabledChk := oSaved.PopupRuleEnabledChk
    Try PopupRuleButtonEdit := oSaved.PopupRuleButtonEdit
    Try PopupRuleActionDDL := oSaved.PopupRuleActionDDL
    Try PopupRuleClassEdit := oSaved.PopupRuleClassEdit
    Try PopupRuleNameEdit := oSaved.PopupRuleNameEdit
    Try PopupRuleProcEdit := oSaved.PopupRuleProcEdit
    Try PopupRuleTextEdit := oSaved.PopupRuleTextEdit
    Try PopupRuleTitleEdit := oSaved.PopupRuleTitleEdit
    rProc := Trim(PopupRuleProcEdit)
    rClass := Trim(PopupRuleClassEdit)
    rTitle := Trim(PopupRuleTitleEdit)
    rText := Trim(PopupRuleTextEdit)
    rName := Trim(PopupRuleNameEdit)
    rBtn := Trim(PopupRuleButtonEdit)

    if (rProc = "") {
        MsgBox(L("Popup_ErrNoProc"), L("Popup_MgrTitle"), 48)
        return
    }
    if (rClass = "" && rTitle = "" && rText = "") {
        MsgBox(L("Popup_ErrNoCondition"), L("Popup_MgrTitle"), 48)
        return
    }
    if (rName = "")
        rName := rProc . (rTitle != "" ? " - " . SubStr(rTitle, 1, 28) : "")

    newRule := {enabled: (PopupRuleEnabledChk ? 1 : 0)
        , name: rName
        , process: rProc
        , class: rClass
        , title: rTitle
        , text: rText
        , action: PopupRuleActionDDL
        , button: rBtn}

    if (PopupEditIndex >= 1 && PopupEditIndex <= PopupRules.Length)
        PopupRules[PopupEditIndex] := newRule ;  V1toV2: Invalid Index errors?, try 'PopupRules.Push(<val>)'
    else
        PopupRules.Push(newRule)

    SavePopupRules()
    RebuildPopupRulesIndex()
    RefreshPopupRulesListView()
    Try PopupRule.Destroy()
    hPopupRuleGui := 0
return
}
;##############################################
PopupRuleGuiClose(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
PopupRuleGuiEscape()
}
;##############################################
PopupRuleGuiEscape(*) { ; V1toV2: Lbl->Func
    global
    if (PopupIsPicking)
        FinishPopupWindowPicker(false)
    Try PopupRule.Destroy()
    hPopupRuleGui := 0
return
}
;##############################################
OnPopupClearLogBtn(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
    global
    PopupBlockerLogs := []
    RefreshPopupLogListView()
return
}
;##############################################
PopupLogGuiClose(A_GuiEvent:="", A_GuiControl:="", Info:="", *) { ; V1toV2: Lbl->Func
global
PopupLogGuiEscape()
}
;##############################################
PopupLogGuiEscape(*) { ; V1toV2: Lbl->Func
    global
    Try PopupLog.Destroy()
    hPopupLogGui := 0
    hPopupLogLV := 0
return
}
