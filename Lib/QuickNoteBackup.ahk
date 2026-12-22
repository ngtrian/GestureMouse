; ========================================================
; QuickNoteBackup.ahk - Sao lưu ZIP & đồng bộ Cloud cho Quick Note
; ========================================================

SN_CleanDriveEmailFromLabel(lbl) {
    if (lbl = "")
        return ""
    if (RegExMatch(lbl, "([A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,})", &m))
        return m[1]
    cleaned := RegExReplace(lbl, "i)\s*-\s*(?:Google(?:\s*Drive)?|Goo\.\.\.|G)$", "")
    cleaned := Trim(cleaned)
    if (cleaned = "" || cleaned = "Google Drive")
        return ""
    return cleaned
}

SN_GetAllGoogleDriveAccounts() {
    list := []
    seen := Map()
    drives := ""
    try drives := DriveGetList()
    if (drives = "")
        drives := "DEFGHIJKLMNOPQRSTUVWXYZ"
    Loop Parse, drives {
        drv := StrUpper(A_LoopField)
        if (drv = "A" || drv = "B" || drv = "C")
            continue
        for sub in ["My Drive", "Drive của tôi", "Google Drive"] {
            p := drv . ":\" . sub
            if (DirExist(p)) {
                key := StrLower(p)
                if (!seen.Has(key)) {
                    seen[key] := true
                    lbl := ""
                    try lbl := DriveGetLabel(drv . ":")
                    email := SN_CleanDriveEmailFromLabel(lbl)
                    list.Push({ kind: "gdrive", root: p, drive: drv . ":", email: email })
                }
                break
            }
        }
    }
    pUser := EnvGet("UserProfile") . "\Google Drive"
    if (DirExist(pUser) && !seen.Has(StrLower(pUser)))
        list.Push({ kind: "gdrive", root: pUser, drive: "", email: "" })
    return list
}

SN_FindGoogleDriveRoot() {
    list := SN_GetAllGoogleDriveAccounts()
    return list.Length > 0 ? list[1].root : ""
}

SN_GetAllOneDriveAccounts() {
    list := []
    seen := Map()
    try {
        Loop Reg, "HKEY_CURRENT_USER\Software\Microsoft\OneDrive\Accounts", "K" {
            subKey := "HKEY_CURRENT_USER\Software\Microsoft\OneDrive\Accounts\" . A_LoopRegName
            folder := ""
            email := ""
            try folder := RTrim(RegRead(subKey, "UserFolder"), "\/")
            try email := Trim(RegRead(subKey, "UserEmail"))
            if (folder != "" && DirExist(folder)) {
                key := StrLower(folder)
                if (!seen.Has(key)) {
                    seen[key] := true
                    list.Push({ kind: "onedrive", root: folder, drive: "", email: email })
                }
            }
        }
    }
    for envPath in [EnvGet("OneDriveConsumer"), EnvGet("OneDrive")] {
        ep := RTrim(envPath, "\/")
        if (ep != "" && DirExist(ep) && !seen.Has(StrLower(ep))) {
            seen[StrLower(ep)] := true
            list.Push({ kind: "onedrive", root: ep, drive: "", email: "" })
        }
    }
    return list
}

SN_FindOneDriveInfo() {
    list := SN_GetAllOneDriveAccounts()
    if (list.Length > 0)
        return { root: list[1].root, email: list[1].email }
    return { root: "", email: "" }
}

SN_FindOneDriveRoot() {
    return SN_FindOneDriveInfo().root
}

SN_GetBackupAccountInfo(dirPath, gdList := "", odList := "") {
    if (dirPath = "")
        return { kind: "", provider: "", email: "", sub: "" }
    normDir := RTrim(dirPath, "\/")
    if (!IsObject(odList))
        odList := SN_GetAllOneDriveAccounts()
    if (!IsObject(gdList))
        gdList := SN_GetAllGoogleDriveAccounts()
    for _, od in odList {
        r := RTrim(od.root, "\/")
        if (normDir = r || InStr(normDir, r . "\") = 1) {
            return { kind: "onedrive", provider: "OneDrive", email: od.email, sub: "OneDrive" }
        }
    }
    for _, gd in gdList {
        r := RTrim(gd.root, "\/")
        if (normDir = r || InStr(normDir, r . "\") = 1) {
            subTxt := "Google Drive" . (gd.drive != "" ? " (" . gd.drive . ")" : "")
            return { kind: "gdrive", provider: "Google Drive", email: gd.email, sub: subTxt }
        }
    }
    return { kind: "local", provider: L("SN_BackupLocalAccount"), email: "", sub: normDir }
}

SN_DetectGoogleDriveDir() {
    gd := SN_FindGoogleDriveRoot()
    if (gd != "")
        return gd
    od := SN_FindOneDriveRoot()
    if (od != "")
        return od
    return A_MyDocuments
}

SN_GetTarExePath() {
    p := A_WinDir . "\System32\tar.exe"
    return FileExist(p) ? p : ""
}

_SN_BuildZipPlan(srcDir, &tmpZip) {
    if (!DirExist(srcDir))
        return ""
    items := []
    if (FileExist(srcDir . "\notes.json"))
        items.Push("notes.json")
    if (DirExist(srcDir . "\images"))
        items.Push("images")
    if (items.Length = 0)
        return ""

    tmpZip := A_Temp . "\gm_sn_bk_" . A_TickCount . ".zip"
    if (FileExist(tmpZip))
        try FileDelete(tmpZip)

    cmds := []
    tarExe := SN_GetTarExePath()
    if (tarExe != "") {
        itemArgs := ""
        for _, it in items
            itemArgs .= ' "' . it . '"'
        cmds.Push('"' . tarExe . '" -a -c -f "' . tmpZip . '" -C "' . srcDir . '"' . itemArgs)
    }

    psItems := ""
    for idx, it in items
        psItems .= (idx > 1 ? "," : "") . "'" . StrReplace(srcDir . "\" . it, "'", "''") . "'"
    psZip := StrReplace(tmpZip, "'", "''")
    q := Chr(39)
    cmds.Push('powershell -NoProfile -ExecutionPolicy Bypass -Command "Compress-Archive -Path ' . psItems . ' -DestinationPath ' . q . psZip . q . ' -Force"')
    return cmds
}

_SN_FinalizeZip(tmpZip, zipOutPath) {
    SplitPath(zipOutPath, , &outDir)
    if (outDir != "" && !DirExist(outDir))
        try DirCreate(outDir)
    try {
        FileMove(tmpZip, zipOutPath, 1)
        return FileExist(zipOutPath) ? true : false
    } catch {
        try FileDelete(tmpZip)
        return false
    }
}

SN_RunZipCreate(srcDir, zipOutPath) {
    cmds := _SN_BuildZipPlan(srcDir, &tmpZip)
    if (!IsObject(cmds))
        return false

    ok := false
    for _, cmd in cmds {
        if (FileExist(tmpZip))
            try FileDelete(tmpZip)
        try {
            code := RunWait(cmd, srcDir, "Hide")
            if (code = 0 && FileExist(tmpZip) && FileGetSize(tmpZip) > 0) {
                ok := true
                break
            }
        }
    }
    if (!ok) {
        if (FileExist(tmpZip))
            try FileDelete(tmpZip)
        return false
    }
    return _SN_FinalizeZip(tmpZip, zipOutPath)
}

SN_RunZipCreateAsync(srcDir, zipOutPath, onDone) {
    cmds := _SN_BuildZipPlan(srcDir, &tmpZip)
    if (!IsObject(cmds)) {
        onDone(false)
        return
    }
    _SN_RunZipStepAsync(cmds, 1, srcDir, tmpZip, zipOutPath, onDone)
}

_SN_RunZipStepAsync(cmds, idx, srcDir, tmpZip, zipOutPath, onDone) {
    if (idx > cmds.Length) {
        if (FileExist(tmpZip))
            try FileDelete(tmpZip)
        onDone(false)
        return
    }
    if (FileExist(tmpZip))
        try FileDelete(tmpZip)

    pid := 0
    try Run(cmds[idx], srcDir, "Hide", &pid)
    catch {
        _SN_RunZipStepAsync(cmds, idx + 1, srcDir, tmpZip, zipOutPath, onDone)
        return
    }

    hProc := pid ? DllCall("OpenProcess", "UInt", 0x00100400, "Int", 0, "UInt", pid, "Ptr") : 0
    startTick := A_TickCount
    pollFn := ""
    pollFn := (*) => _SN_PollZipStep(hProc, pid, startTick, cmds, idx, srcDir, tmpZip, zipOutPath, onDone, pollFn)
    SetTimer(pollFn, 80)
}

_SN_PollZipStep(hProc, pid, startTick, cmds, idx, srcDir, tmpZip, zipOutPath, onDone, pollFn) {
    done := false
    exitCode := 1
    if (hProc) {
        waitRes := DllCall("WaitForSingleObject", "Ptr", hProc, "UInt", 0, "UInt")
        if (waitRes = 0) {
            done := true
            DllCall("GetExitCodeProcess", "Ptr", hProc, "UInt*", &exitCode)
        }
    } else if (!ProcessExist(pid)) {
        done := true
        exitCode := 0
    }

    if (!done) {
        if (A_TickCount - startTick >= 60000) {
            SetTimer(pollFn, 0)
            if (hProc)
                DllCall("CloseHandle", "Ptr", hProc)
            _SN_RunZipStepAsync(cmds, idx + 1, srcDir, tmpZip, zipOutPath, onDone)
        }
        return
    }

    SetTimer(pollFn, 0)
    if (hProc)
        DllCall("CloseHandle", "Ptr", hProc)

    if (exitCode = 0 && FileExist(tmpZip) && FileGetSize(tmpZip) > 0) {
        onDone(_SN_FinalizeZip(tmpZip, zipOutPath))
        return
    }
    _SN_RunZipStepAsync(cmds, idx + 1, srcDir, tmpZip, zipOutPath, onDone)
}

SN_ValidateBackupZip(zipPath) {
    if (!FileExist(zipPath))
        return false
    tarExe := SN_GetTarExePath()
    if (tarExe != "") {
        tmpList := A_Temp . "\gm_sn_list_" . A_TickCount . ".txt"
        cmd := A_ComSpec . ' /c ""' . tarExe . '" -t -f "' . zipPath . '" > "' . tmpList . '""'
        try {
            code := RunWait(cmd, "", "Hide")
            if (code = 0 && FileExist(tmpList)) {
                txt := FileRead(tmpList, "UTF-8")
                try FileDelete(tmpList)
                return RegExMatch(txt, "im)^(?:\./)?notes\.json\r?$") ? true : false
            }
        }
        if (FileExist(tmpList))
            try FileDelete(tmpList)
    }
    psZip := StrReplace(zipPath, "'", "''")
    q := Chr(39)
    psCmd := 'powershell -NoProfile -ExecutionPolicy Bypass -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; $z=[IO.Compression.ZipFile]::OpenRead(' . q . psZip . q . '); $ok=$z.Entries|Where-Object{$_.FullName -eq ' . q . 'notes.json' . q . '}; $z.Dispose(); if($ok){exit 0}else{exit 1}"'
    try return (RunWait(psCmd, "", "Hide") = 0)
    return false
}

SN_ExtractBackupZip(zipPath, destDir) {
    if (!DirExist(destDir))
        try DirCreate(destDir)
    tarExe := SN_GetTarExePath()
    if (tarExe != "") {
        cmd := '"' . tarExe . '" -x -f "' . zipPath . '" -C "' . destDir . '"'
        try {
            if (RunWait(cmd, destDir, "Hide") = 0 && FileExist(destDir . "\notes.json"))
                return true
        }
    }
    psZip := StrReplace(zipPath, "'", "''")
    psDest := StrReplace(destDir, "'", "''")
    q := Chr(39)
    psCmd := 'powershell -NoProfile -ExecutionPolicy Bypass -Command "Expand-Archive -Path ' . q . psZip . q . ' -DestinationPath ' . q . psDest . q . ' -Force"'
    try {
        if (RunWait(psCmd, destDir, "Hide") = 0 && FileExist(destDir . "\notes.json"))
            return true
    }
    return false
}

SN_MarkBackupDirty() {
    global SN_BackupDirty, SN_BackupAuto, SN_BackupDir
    SN_BackupDirty := true
    if (SN_BackupAuto && SN_BackupDir != "" && DirExist(SN_BackupDir))
        SetTimer(SN_RunAutoBackupTimer, -120000)
}

SN_FormatFileSize(bytes) {
    if (bytes < 1024)
        return bytes . " B"
    if (bytes < 1048576)
        return Format("{:.1f} KB", bytes / 1024.0)
    return Format("{:.2f} MB", bytes / 1048576.0)
}

SN_CountNotesInJson(dataJson) {
    pos := RegExMatch(dataJson, '"notes"\s*:\s*\[')
    if (!pos)
        return 0
    bracketPos := InStr(dataJson, "[", , pos)
    if (!bracketPos)
        return 0
    count := 0
    depth := 0
    inJsonStr := false
    esc := false
    len := StrLen(dataJson)
    i := bracketPos
    while (i <= len) {
        ch := SubStr(dataJson, i, 1)
        if (inJsonStr) {
            if (esc)
                esc := false
            else if (ch = "\")
                esc := true
            else if (ch = '"')
                inJsonStr := false
        } else {
            if (ch = '"')
                inJsonStr := true
            else if (ch = "{") {
                if (depth = 1)
                    count += 1
                depth += 1
            } else if (ch = "[") {
                depth += 1
            } else if (ch = "}") {
                depth -= 1
            } else if (ch = "]") {
                depth -= 1
                if (depth <= 0)
                    break
            }
        }
        i += 1
    }
    return count
}

SN_CountImageFiles() {
    imgCount := 0
    imgDir := GetStickyNoteImagesDir()
    if (DirExist(imgDir)) {
        Loop Files, imgDir . "\*.*" {
            if (RegExMatch(A_LoopFileName, "i)^[A-Za-z0-9_.-]+\.(?:webp|png|jpe?g)$"))
                imgCount += 1
        }
    }
    return imgCount
}

SN_RecordBackupMetadata(zipPath) {
    global SN_BackupLastTime, SN_BackupLastFile, SN_BackupLastSize, SN_BackupLastNotes, SN_BackupLastImages
    SN_BackupLastTime := FormatTime(, "HH:mm - dd/MM/yyyy")
    SN_BackupLastFile := zipPath
    sz := 0
    try sz := FileGetSize(zipPath)
    SN_BackupLastSize := SN_FormatFileSize(sz)
    dataJson := LoadStickyNoteDataJson()
    SN_BackupLastNotes := SN_CountNotesInJson(dataJson)
    SN_BackupLastImages := SN_CountImageFiles()
    SaveStickyNoteBackupPrefs()
}

SN_BackfillLastBackupMetadata() {
    global SN_BackupDir, SN_BackupLastTime, SN_BackupLastFile, SN_BackupLastSize, SN_BackupLastNotes, SN_BackupLastImages
    if (SN_BackupLastFile != "" && FileExist(SN_BackupLastFile))
        return
    if (SN_BackupDir = "" || !DirExist(SN_BackupDir))
        return
    candidate := RTrim(SN_BackupDir, "\/") . "\GestureMouse_Notes_Backup.zip"
    if (!FileExist(candidate))
        return
    SN_BackupLastFile := candidate
    sz := 0
    try sz := FileGetSize(candidate)
    SN_BackupLastSize := SN_FormatFileSize(sz)
    if (SN_BackupLastTime = "") {
        try {
            mt := FileGetTime(candidate, "M")
            if (mt != "")
                SN_BackupLastTime := FormatTime(mt, "HH:mm - dd/MM/yyyy")
        }
    }
    if (SN_BackupLastNotes = 0 && SN_BackupLastImages = 0) {
        dataJson := LoadStickyNoteDataJson()
        SN_BackupLastNotes := SN_CountNotesInJson(dataJson)
        SN_BackupLastImages := SN_CountImageFiles()
    }
    SaveStickyNoteBackupPrefs()
}

SN_OpenLastBackupFolder() {
    global SN_BackupLastFile, SN_BackupDir
    if (SN_BackupLastFile != "" && FileExist(SN_BackupLastFile)) {
        try Run('explorer.exe /select,"' . SN_BackupLastFile . '"')
        return
    }
    if (SN_BackupLastFile != "") {
        SplitPath(SN_BackupLastFile, , &parentDir)
        if (parentDir != "" && DirExist(parentDir)) {
            try Run('explorer.exe "' . parentDir . '"')
            return
        }
    }
    if (SN_BackupDir != "" && DirExist(SN_BackupDir))
        try Run('explorer.exe "' . SN_BackupDir . '"')
}

SN_RunAutoBackupTimer() {
    global SN_BackupDirty, SN_BackupAuto, SN_BackupDir, SN_WebReady, SN_WV
    if (!SN_BackupAuto || SN_BackupDir = "" || !SN_BackupDirty)
        return
    if (!DirExist(SN_BackupDir)) {
        try DirCreate(SN_BackupDir)
        catch
            return
    }
    destZip := RTrim(SN_BackupDir, "\/") . "\GestureMouse_Notes_Backup.zip"
    SN_RunZipCreateAsync(GetStickyNoteDataDir(), destZip, (ok) => (
        ok ? (
            SN_BackupDirty := false,
            SN_RecordBackupMetadata(destZip),
            (SN_WebReady && IsObject(SN_WV)) ? PushStickyNoteState() : 0
        ) : 0
    ))
}

SN_FlushPendingBackup() {
    global SN_BackupDirty, SN_BackupAuto, SN_BackupDir, GM_IsWorkerUI
    if (!GM_IsWorkerUI)
        return
    SetTimer(SN_RunAutoBackupTimer, 0)
    if (SN_BackupDirty && SN_BackupAuto && SN_BackupDir != "" && DirExist(SN_BackupDir))
        SN_RunAutoBackupTimer()
}

SN_PostBackupToast(msg, isError := false) {
    global SN_WV, SN_WebReady
    if (!SN_WebReady || !IsObject(SN_WV))
        return
    try SN_WV.PostWebMessageAsJson('{"type":"backupToast","msg":"' . EscapeJsonStr(msg) . '","error":' . (isError ? "true" : "false") . '}')
}

SN_BackupNow() {
    global SN_PickingFile, SN_BackupDir, SN_BackupLastTime, SN_BackupDirty
    SN_PickingFile := true
    defaultDir := (SN_BackupDir != "" && DirExist(SN_BackupDir)) ? SN_BackupDir : SN_DetectGoogleDriveDir()
    out := FileSelect("S16", RTrim(defaultDir, "\/") . "\GestureMouse_Notes_Backup.zip", L("SN_BackupSaveTitle"), "ZIP Archive (*.zip)")
    SN_PickingFile := false
    if (out = "")
        return
    if (!RegExMatch(out, "i)\.zip$"))
        out .= ".zip"
    SN_RunZipCreateAsync(GetStickyNoteDataDir(), out, (ok) => (
        ok ? (
            SN_BackupDirty := false,
            SN_RecordBackupMetadata(out),
            PushStickyNoteState(),
            SN_PostBackupToast(L("SN_BackupOkToast"), false)
        ) : SN_PostBackupToast(L("SN_BackupErrToast"), true)
    ))
}

SN_SelectBackupDir() {
    global SN_PickingFile, SN_BackupDir, SN_BackupAuto, SN_BackupDirty
    SN_PickingFile := true
    startDir := (SN_BackupDir != "" && DirExist(SN_BackupDir)) ? SN_BackupDir : SN_DetectGoogleDriveDir()
    chosen := DirSelect("*" . startDir, 3, L("SN_BackupPickDirTitle"))
    SN_PickingFile := false
    if (chosen = "")
        return
    SN_BackupDir := chosen
    SaveStickyNoteBackupPrefs()
    PushStickyNoteState()
    if (SN_BackupAuto) {
        SN_BackupDirty := true
        SN_RunAutoBackupTimer()
    }
}

SN_QuickSetupCloudBackup(kind, customRoot := "") {
    global SN_BackupDir, SN_BackupAuto, SN_BackupDirty, SN_BackupLastTime
    root := ""
    if (customRoot != "" && DirExist(customRoot)) {
        root := customRoot
    } else {
        root := (kind = "onedrive") ? SN_FindOneDriveRoot() : SN_FindGoogleDriveRoot()
    }
    if (root = "")
        return
    targetDir := RTrim(root, "\/") . "\GestureMouse Backup"
    if (!DirExist(targetDir)) {
        try DirCreate(targetDir)
        catch {
            SN_PostBackupToast(L("SN_BackupErrToast"), true)
            return
        }
    }
    SN_BackupDir := targetDir
    SN_BackupAuto := true
    SaveStickyNoteBackupPrefs()
    SN_BackupDirty := true
    destZip := RTrim(SN_BackupDir, "\/") . "\GestureMouse_Notes_Backup.zip"
    SN_RunZipCreateAsync(GetStickyNoteDataDir(), destZip, (ok) => (
        ok ? (
            SN_BackupDirty := false,
            SN_RecordBackupMetadata(destZip),
            PushStickyNoteState(),
            SN_PostBackupToast(L("SN_BackupOkToast"), false)
        ) : (
            PushStickyNoteState(),
            SN_PostBackupToast(L("SN_BackupErrToast"), true)
        )
    ))
}

SN_ToggleAutoBackup(enable) {
    global SN_BackupAuto, SN_BackupDir, SN_BackupDirty
    SN_BackupAuto := enable ? true : false
    SaveStickyNoteBackupPrefs()
    if (SN_BackupAuto) {
        if (SN_BackupDir = "" || !DirExist(SN_BackupDir)) {
            SN_SelectBackupDir()
            if (SN_BackupDir = "") {
                SN_BackupAuto := false
                SaveStickyNoteBackupPrefs()
            }
        } else {
            SN_BackupDirty := true
            SetTimer(SN_RunAutoBackupTimer, -1000)
        }
    } else {
        SetTimer(SN_RunAutoBackupTimer, 0)
    }
    PushStickyNoteState()
}

SN_RestoreBackup() {
    global SN_PickingFile, SN_BackupDir, SN_BackupLastFile, SN_BackupDirty, SN_Hwnd
    SN_PickingFile := true
    if (SN_BackupLastFile != "" && FileExist(SN_BackupLastFile))
        startTarget := SN_BackupLastFile
    else
        startTarget := (SN_BackupDir != "" && DirExist(SN_BackupDir)) ? SN_BackupDir : SN_DetectGoogleDriveDir()
    zipPath := FileSelect(3, startTarget, L("SN_RestorePickTitle"), "ZIP Archive (*.zip)")
    SN_PickingFile := false
    if (zipPath = "")
        return

    if (!SN_ValidateBackupZip(zipPath)) {
        SN_PostBackupToast(L("SN_RestoreInvalidToast"), true)
        return
    }

    SN_PickingFile := true
    ownerOpt := SN_Hwnd ? (" Owner" . SN_Hwnd) : ""
    ans := MsgBox(L("SN_RestoreConfirmMsg"), L("SN_RestoreConfirmTitle"), "YesNo Icon? 0x40000" . ownerOpt)
    SN_PickingFile := false
    if (ans != "Yes")
        return

    dataDir := GetStickyNoteDataDir()
    bakPath := dataDir . "\notes_pre_restore.bak.zip"
    SN_RunZipCreate(dataDir, bakPath)

    stageDir := A_Temp . "\gm_sn_restore_" . A_TickCount
    if (!SN_ExtractBackupZip(zipPath, stageDir)) {
        try DirDelete(stageDir, true)
        SN_PostBackupToast(L("SN_RestoreErrToast"), true)
        return
    }

    try {
        raw := FileRead(stageDir . "\notes.json", "UTF-8")
        sanitized := SN_SanitizeJsonRaw(Trim(raw, " `t`r`n"))
        if (SubStr(sanitized, 1, 1) != "{")
            throw Error("Invalid JSON")
        SaveStickyNoteDataJson(sanitized, false)

        imgDir := GetStickyNoteImagesDir()
        Loop Files, imgDir . "\*.*" {
            try FileDelete(A_LoopFileFullPath)
        }
        if (DirExist(stageDir . "\images")) {
            Loop Files, stageDir . "\images\*.*" {
                try FileCopy(A_LoopFileFullPath, imgDir . "\" . A_LoopFileName, 1)
            }
        }
        try DirDelete(stageDir, true)
        SN_BackupDirty := false
        PushStickyNoteState()
        SN_PostBackupToast(L("SN_RestoreOkToast"), false)
    } catch {
        try DirDelete(stageDir, true)
        SN_PostBackupToast(L("SN_RestoreErrToast"), true)
    }
}
