; WorkerIPC.ahk - Hạ tầng Multi-Process + IPC (WM_COPYDATA + Job Object) cho AutoHotkey v2
#Requires AutoHotkey v2.0

global GM_IsWorkerUI := false
global GM_CoreHwnd := 0
global GM_WorkerUIHwnd := 0
global GM_WorkerUIPid := 0
global GM_WorkerJob := 0
global GM_WorkerPendingQueue := []
global GM_WorkerSettingsReady := false
global GM_WorkerSettingsHwnd := 0

global GM_IPC_MAGIC := 0x474D574B ; "GMWK"

WorkerIPC_InitCore() {
    global GM_WorkerJob
    _WorkerIPC_AllowMessages()
    OnMessage(0x004A, _WorkerIPC_OnCopyData) ; WM_COPYDATA
    if (!GM_WorkerJob)
        GM_WorkerJob := _WorkerIPC_CreateKillOnCloseJob()
    OnExit(_WorkerIPC_OnCoreExit)
}

WorkerIPC_InitWorker(coreHwnd) {
    global GM_IsWorkerUI, GM_CoreHwnd
    GM_IsWorkerUI := true
    GM_CoreHwnd := coreHwnd
    _WorkerIPC_AllowMessages()
    OnMessage(0x004A, _WorkerIPC_OnCopyData) ; WM_COPYDATA
}

_WorkerIPC_AllowMessages() {
    global WM_GM_IPC
    try {
        ; MSGFLT_ALLOW = 1: cho phép nhận WM_COPYDATA & WM_GM_IPC giữa các mức Integrity (UIAccess)
        DllCall("User32\ChangeWindowMessageFilterEx", "Ptr", A_ScriptHwnd, "UInt", 0x004A, "UInt", 1, "Ptr", 0)
        if (IsSet(WM_GM_IPC) && WM_GM_IPC)
            DllCall("User32\ChangeWindowMessageFilterEx", "Ptr", A_ScriptHwnd, "UInt", WM_GM_IPC, "UInt", 1, "Ptr", 0)
    }
}

_WorkerIPC_CreateKillOnCloseJob() {
    hJob := DllCall("Kernel32\CreateJobObjectW", "Ptr", 0, "Ptr", 0, "Ptr")
    if (!hJob)
        return 0
    bufSize := (A_PtrSize = 8) ? 144 : 112
    info := Buffer(bufSize, 0)
    NumPut("UInt", 0x2000, info, 16) ; JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
    DllCall("Kernel32\SetInformationJobObject", "Ptr", hJob, "Int", 9, "Ptr", info.Ptr, "UInt", bufSize)
    return hJob
}

_WorkerIPC_AttachPidToJob(pid) {
    global GM_WorkerJob
    if (!GM_WorkerJob || !pid)
        return
    ; PROCESS_SET_QUOTA (0x0100) | PROCESS_TERMINATE (0x0001)
    hProc := DllCall("Kernel32\OpenProcess", "UInt", 0x0101, "Int", 0, "UInt", pid, "Ptr")
    if (hProc) {
        DllCall("Kernel32\AssignProcessToJobObject", "Ptr", GM_WorkerJob, "Ptr", hProc)
        DllCall("Kernel32\CloseHandle", "Ptr", hProc)
    }
}

WorkerUI_EnsureStarted() {
    global GM_IsWorkerUI, GM_WorkerUIHwnd, GM_WorkerUIPid
    if (GM_IsWorkerUI)
        return true
    if (GM_WorkerUIHwnd && DllCall("IsWindow", "Ptr", GM_WorkerUIHwnd))
        return true

    GM_WorkerUIHwnd := 0
    if (GM_WorkerUIPid && ProcessExist(GM_WorkerUIPid))
        return false ; Đang khởi động, chờ WORKER_READY

    cmd := A_IsCompiled
        ? ('"' . A_ScriptFullPath . '" /worker_ui ' . A_ScriptHwnd)
        : ('"' . A_AhkPath . '" "' . A_ScriptFullPath . '" /worker_ui ' . A_ScriptHwnd)
    pid := 0
    try {
        Run(cmd, A_ScriptDir, "Hide", &pid)
        GM_WorkerUIPid := pid
        _WorkerIPC_AttachPidToJob(pid)
        return false
    } catch {
        GM_WorkerUIPid := 0
        return false
    }
}

WorkerIPC_SendToUI(cmd, payload := "") {
    global GM_IsWorkerUI, GM_WorkerUIHwnd, GM_WorkerPendingQueue, GM_WorkerUIPid
    if (GM_IsWorkerUI)
        return false

    if (WorkerUI_EnsureStarted()) {
        if (GM_WorkerUIPid)
            try DllCall("User32\AllowSetForegroundWindow", "UInt", GM_WorkerUIPid)
        if (_WorkerIPC_SendCopyData(GM_WorkerUIHwnd, cmd . "|" . payload))
            return true
        GM_WorkerUIHwnd := 0
        WorkerUI_EnsureStarted()
    }
    GM_WorkerPendingQueue.Push({ cmd: cmd, payload: payload })
    return true
}

WorkerIPC_SendToCore(cmd, payload := "") {
    global GM_CoreHwnd
    if (!GM_CoreHwnd || !DllCall("IsWindow", "Ptr", GM_CoreHwnd))
        return false
    return _WorkerIPC_SendCopyData(GM_CoreHwnd, cmd . "|" . payload)
}

_WorkerIPC_SendCopyData(targetHwnd, text, timeoutMs := 4000) {
    global GM_IPC_MAGIC
    if (!targetHwnd || !DllCall("IsWindow", "Ptr", targetHwnd))
        return false
    strBuf := Buffer(StrPut(text, "UTF-16"), 0)
    StrPut(text, strBuf, "UTF-16")
    cds := Buffer(A_PtrSize * 3, 0)
    NumPut("Ptr", GM_IPC_MAGIC, cds, 0)
    NumPut("UInt", strBuf.Size, cds, A_PtrSize)
    NumPut("Ptr", strBuf.Ptr, cds, A_PtrSize * 2)
    prevDHW := DetectHiddenWindows(true)
    try {
        res := SendMessage(0x004A, A_ScriptHwnd, cds.Ptr, , "ahk_id " . targetHwnd, , , , timeoutMs)
        DetectHiddenWindows(prevDHW)
        return (res = 1)
    } catch {
        DetectHiddenWindows(prevDHW)
        return false
    }
}

_WorkerIPC_OnCopyData(wParam, lParam, msg, hwnd) {
    global GM_IPC_MAGIC, GM_IsWorkerUI
    dwData := NumGet(lParam, 0, "Ptr")
    if (dwData != GM_IPC_MAGIC)
        return 0
    cbData := NumGet(lParam, A_PtrSize, "UInt")
    lpData := NumGet(lParam, A_PtrSize * 2, "Ptr")
    if (!lpData || cbData <= 0)
        return 0

    raw := StrGet(lpData, "UTF-16")
    sep := InStr(raw, "|")
    cmd := sep ? SubStr(raw, 1, sep - 1) : raw
    payload := sep ? SubStr(raw, sep + 1) : ""

    if (GM_IsWorkerUI) {
        if (cmd = "FLUSH_STICKYNOTE") {
            if (IsSet(SN_ShutdownPopouts))
                SN_ShutdownPopouts()
            if (IsSet(SN_FlushPendingBackup))
                SN_FlushPendingBackup()
            return 1
        }
        SetTimer(() => _WorkerIPC_HandleInUI(cmd, payload), -1)
    } else {
        SetTimer(() => _WorkerIPC_HandleInCore(cmd, payload), -1)
    }
    return 1
}

_WorkerIPC_HandleInCore(cmd, payload) {
    global GM_WorkerUIHwnd, GM_WorkerUIPid, GM_WorkerPendingQueue, GM_WorkerSettingsReady, GM_WorkerSettingsHwnd, PendingWebModalMsg, hSettingsGui
    switch cmd {
        case "WORKER_READY":
            GM_WorkerUIHwnd := Integer(payload)
            if (GM_WorkerUIHwnd)
                try DllCall("User32\GetWindowThreadProcessId", "Ptr", GM_WorkerUIHwnd, "UInt*", &GM_WorkerUIPid)
            q := GM_WorkerPendingQueue
            GM_WorkerPendingQueue := []
            for _, item in q {
                if (GM_WorkerUIPid)
                    try DllCall("User32\AllowSetForegroundWindow", "UInt", GM_WorkerUIPid)
                _WorkerIPC_SendCopyData(GM_WorkerUIHwnd, item.cmd . "|" . item.payload)
            }
        case "SETTINGS_READY":
            GM_WorkerSettingsReady := true
            GM_WorkerSettingsHwnd := payload != "" ? Integer(payload) : 0
            hSettingsGui := GM_WorkerSettingsHwnd
            if (IsSet(PendingWebModalMsg) && PendingWebModalMsg != "") {
                WorkerIPC_SendToUI("SETTINGS_POST_WEB", PendingWebModalMsg)
                PendingWebModalMsg := ""
            }
        case "SETTINGS_HIDDEN":
            if (IsSet(CancelInlineHotkeyCapture))
                CancelInlineHotkeyCapture()
        case "SETTINGS_CLOSED":
            GM_WorkerSettingsReady := false
            GM_WorkerSettingsHwnd := 0
            hSettingsGui := 0
            if (IsSet(CancelInlineHotkeyCapture))
                CancelInlineHotkeyCapture()
        case "SETTINGS_WEB_MSG":
            if (IsSet(OnSettingsWebMessage))
                OnSettingsWebMessage(payload)
    }
}

_WorkerIPC_HandleInUI(cmd, payload) {
    global SettingsWV
    switch cmd {
        case "OPEN_SETTINGS":
            tab := payload != "" ? payload : "general"
            _Settings_OpenLocal(tab)
        case "SETTINGS_POST_WEB":
            if (IsObject(SettingsWV))
                try SettingsWV.PostWebMessageAsJson(payload)
        case "SETTINGS_THEME":
            if (IsSet(hSettingsGui) && hSettingsGui && DllCall("IsWindow", "Ptr", hSettingsGui))
                ApplySettingsWindowTheme(hSettingsGui, payload = "1")
        case "SETTINGS_TITLE":
            if (IsSet(SettingsGui) && IsObject(SettingsGui))
                SettingsGui.Title := "GestureMouse - " . payload
        case "CLOSE_SETTINGS":
            if (IsSet(SettingsGui) && IsObject(SettingsGui))
                OnSettingsGuiClose(SettingsGui)
        case "SET_LANG":
            if (IsSet(InitLanguage))
                InitLanguage()
        case "SHOW_STICKYNOTE":
            _QuickNote_ShowLocal(payload = "1")
        case "FLUSH_STICKYNOTE":
            if (IsSet(SN_ShutdownPopouts))
                SN_ShutdownPopouts()
            if (IsSet(SN_FlushPendingBackup))
                SN_FlushPendingBackup()
        case "RESTORE_POPOUTS":
            if (IsSet(SN_RestoreOpenPopouts))
                SN_RestoreOpenPopouts()
        case "SHOW_TRANSLATE":
            _QuickTranslate_ShowLocal(payload)
        case "QUIT":
            if (IsSet(SN_FlushPendingBackup))
                SN_FlushPendingBackup()
            ExitApp()
    }
}

_WorkerIPC_OnCoreExit(ExitReason, ExitCode) {
    global GM_WorkerUIHwnd
    if (GM_WorkerUIHwnd && DllCall("IsWindow", "Ptr", GM_WorkerUIHwnd)) {
        _WorkerIPC_SendCopyData(GM_WorkerUIHwnd, "FLUSH_STICKYNOTE|", 500)
        _WorkerIPC_SendCopyData(GM_WorkerUIHwnd, "QUIT|", 250)
    }
}

RunWorkerUI(coreHwnd) {
    if (IsSet(InitLanguage))
        InitLanguage()
    if (IsSet(InitQuickTextTransform))
        InitQuickTextTransform(true)
    WorkerIPC_InitWorker(coreHwnd)
    WorkerIPC_SendToCore("WORKER_READY", String(A_ScriptHwnd))
    if (IsSet(PrewarmQuickNoteWebView))
        SetTimer(PrewarmQuickNoteWebView, -500)
    SetTimer(PrewarmSettingsWebView, -1200)
    SetTimer(_WorkerUI_WatchCore, 2000)
}

_WorkerUI_WatchCore() {
    global GM_CoreHwnd
    if (!GM_CoreHwnd || !DllCall("IsWindow", "Ptr", GM_CoreHwnd)) {
        if (IsSet(SN_FlushPendingBackup))
            SN_FlushPendingBackup()
        ExitApp()
    }
}
