; ========================================================
; QuickNotePopout.ahk - Cửa sổ Pop-out riêng cho từng ghi chú
; ========================================================

SN_LoadPopoutState(noteId, &outX, &outY, &outW, &outH, &outPinned) {
    outX := ""
    outY := ""
    outW := 320
    outH := 260
    outPinned := true
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse\Popouts"
    raw := ""
    try raw := RegRead(regKey, noteId)
    if (raw = "") {
        try raw := RegRead(regKey, "_default")
    }
    if (RegExMatch(raw, "^(-?\d+),(-?\d+),(\d+),(\d+),([01])$", &m)) {
        outX := Integer(m[1])
        outY := Integer(m[2])
        outW := Max(260, Min(2000, Integer(m[3])))
        outH := Max(180, Min(1600, Integer(m[4])))
        outPinned := (m[5] = "1")
    } else if (RegExMatch(raw, "^(\d+),(\d+)$", &m)) {
        outW := Max(260, Min(2000, Integer(m[1])))
        outH := Max(180, Min(1600, Integer(m[2])))
    }
}

SN_SavePopoutState(noteId, x, y, w, h, pinned := true) {
    if (noteId = "" || w < 260 || h < 180)
        return
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse\Popouts"
    val := Integer(x) . "," . Integer(y) . "," . Integer(w) . "," . Integer(h) . "," . (pinned ? "1" : "0")
    try RegWrite(val, "REG_SZ", regKey, noteId)
    try RegWrite(Integer(w) . "," . Integer(h), "REG_SZ", regKey, "_default")
}

SN_CapturePopoutGeometry(noteId) {
    global SN_PopoutMap
    if (!SN_PopoutMap.Has(noteId))
        return
    info := SN_PopoutMap[noteId]
    if (!info.hwnd || !DllCall("IsWindow", "Ptr", info.hwnd))
        return
    rc := Buffer(16, 0)
    if (DllCall("GetWindowRect", "Ptr", info.hwnd, "Ptr", rc.Ptr)) {
        wl := NumGet(rc, 0, "Int"), wt := NumGet(rc, 4, "Int")
        wr := NumGet(rc, 8, "Int"), wb := NumGet(rc, 12, "Int")
        dpiScale := A_ScreenDPI / 96.0
        logW := Max(260, Round((wr - wl) / dpiScale))
        logH := Max(180, Round((wb - wt) / dpiScale))
        info.x := wl
        info.y := wt
        info.w := logW
        info.h := logH
        SN_SavePopoutState(noteId, wl, wt, logW, logH, info.pinned)
    }
}

SN_SaveOpenPopouts() {
    global SN_PopoutMap
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse\Popouts"
    idsStr := ""
    for nid, info in SN_PopoutMap {
        if (!info.isDraft && nid != "")
            idsStr .= (idsStr != "" ? "|" : "") . nid
    }
    try RegWrite(idsStr, "REG_SZ", regKey, "_openIds")
}

SN_RestoreOpenPopouts() {
    global GM_IsWorkerUI
    static restored := false
    if (restored)
        return
    restored := true
    if (!GM_IsWorkerUI) {
        WorkerIPC_SendToUI("RESTORE_POPOUTS", "")
        return
    }
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse\Popouts"
    rawIds := ""
    try rawIds := RegRead(regKey, "_openIds")
    if (rawIds = "")
        return
    dataJson := LoadStickyNoteDataJson()
    validIds := ""
    for _, nid in StrSplit(rawIds, "|") {
        nid := Trim(nid)
        if (nid = "")
            continue
        if (SN_ExtractSingleNoteJson(dataJson, nid) != "") {
            validIds .= (validIds != "" ? "|" : "") . nid
            OpenStickyNotePopout(nid, false, true)
        }
    }
    if (validIds != rawIds) {
        try RegWrite(validIds, "REG_SZ", regKey, "_openIds")
    }
}

SN_ShutdownPopouts() {
    global SN_PopoutMap, SN_ShuttingDown, GM_IsWorkerUI
    if (!GM_IsWorkerUI)
        return
    SN_ShuttingDown := true
    for nid, _ in SN_PopoutMap
        SN_CapturePopoutGeometry(nid)
    SN_SaveOpenPopouts()
    for _, info in SN_PopoutMap {
        if (IsObject(info.wv))
            try info.wv.Close()
        if (IsObject(info.gui))
            try info.gui.Destroy()
    }
    SN_PopoutMap.Clear()
}

OpenStickyNotePopout(noteId, isDraft := false, noActivate := false) {
    global SN_PopoutMap
    if (noteId = "")
        return

    if (SN_PopoutMap.Has(noteId)) {
        info := SN_PopoutMap[noteId]
        if (info.hwnd && DllCall("IsWindow", "Ptr", info.hwnd)) {
            if (!noActivate) {
                try info.gui.Show()
                try WinActivate("ahk_id " . info.hwnd)
                if (IsObject(info.wv))
                    info.wv.Focus()
            }
            return
        }
        SN_PopoutMap.Delete(noteId)
    }

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    SN_LoadPopoutState(noteId, &savedX, &savedY, &w, &h, &pinned)
    w := Min(w, Max(260, waR - waL - 32))
    h := Min(h, Max(180, waB - waT - 32))

    g := Gui((pinned ? "+AlwaysOnTop " : "") . "-Caption +Resize +MinSize260x180", L("SN_PopoutTitle"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"

    if (IsInteger(savedX) && IsInteger(savedY) && savedX >= waL - 40 && savedX <= waR - 80 && savedY >= waT - 20 && savedY <= waB - 60) {
        px := savedX
        py := savedY
    } else {
        offset := Mod(SN_PopoutMap.Count, 6) * 24
        px := Min(Max(waL + 16, waL + ((waR - waL - w) // 2) + offset), waR - w - 16)
        py := Min(Max(waT + 16, waT + ((waB - waT - h) // 2) + offset), waB - h - 16)
    }

    host := g.AddText("x3 y3 w" . (w - 6) . " h" . (h - 6) . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")
    info := {
        noteId: noteId,
        gui: g,
        hwnd: g.Hwnd,
        host: host,
        wv: "",
        ready: false,
        pinned: pinned,
        isDraft: isDraft,
        x: px,
        y: py,
        w: w,
        h: h,
        canSaveSize: false
    }
    SN_PopoutMap[noteId] := info

    g.OnEvent("Size", (guiObj, minMax, width, height) => OnPopoutSize(noteId, minMax, width, height))
    g.OnEvent("Close", (*) => CloseStickyNotePopout(noteId))

    g.Show((noActivate ? "NoActivate " : "") . "x" . px . " y" . py . " w" . w . " h" . h)
    info.canSaveSize := true
    if (!isDraft)
        SN_SaveOpenPopouts()
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    try {
        wv := WebView2Host(host, "", (wObj) => OnPopoutWebReady(noteId, wObj), bgArgb)
        wv.OnMessage := (msg) => OnPopoutWebMessage(noteId, msg)
        info.wv := wv
    }
}

OnPopoutSize(noteId, minMax, width, height) {
    global SN_PopoutMap
    if (minMax = -1 || !SN_PopoutMap.Has(noteId))
        return
    info := SN_PopoutMap[noteId]
    if (info.canSaveSize && width >= 260 && height >= 180) {
        SN_CapturePopoutGeometry(noteId)
    }
    if (IsObject(info.host)) {
        info.host.Move(3, 3, Max(1, width - 6), Max(1, height - 6))
        if (IsObject(info.wv))
            info.wv.Resize()
    }
}

OnPopoutWebReady(noteId, wv) {
    wv.SetVirtualHostNameToFolderMapping("sn-images.local", GetStickyNoteImagesDir(), 1)
    wv.NavigateToString(GetStickyNotePopoutHtml())
}

OnPopoutWebMessage(noteId, jsonStr) {
    global SN_PopoutMap
    if (!SN_PopoutMap.Has(noteId))
        return
    info := SN_PopoutMap[noteId]
    action := SN_ExtractRawJsonStr(jsonStr, "action")

    switch action {
        case "ready":
            info.ready := true
            PushPopoutState(noteId)
        case "dragWindow":
            if (info.hwnd) {
                DllCall("ReleaseCapture")
                PostMessage(0x0112, 0xF012, 0, , "ahk_id " . info.hwnd)
            }
        case "togglePin":
            info.pinned := !info.pinned
            try info.gui.Opt(info.pinned ? "+AlwaysOnTop" : "-AlwaysOnTop")
            SN_CapturePopoutGeometry(noteId)
            PushPopoutState(noteId)
        case "pickingFile":
            global SN_PickingFile
            SN_PickingFile := JsonGetBool(jsonStr, "active")
        case "saveImage":
            fn := SN_ExtractRawJsonStr(jsonStr, "fileName")
            du := SN_ExtractRawJsonStr(jsonStr, "dataUrl")
            if (fn != "" && du != "" && SN_SaveImageFromDataUrl(fn, du) && IsObject(info.wv))
                try info.wv.PostWebMessageAsJson('{"type":"saveImageDone","fileName":"' . EscapeJsonStr(fn) . '"}')
        case "copyImage":
            du := SN_ExtractRawJsonStr(jsonStr, "dataUrl")
            ok := (du != "") ? SN_CopyImageFromDataUrl(du) : false
            if (IsObject(info.wv))
                try info.wv.PostWebMessageAsJson('{"type":"copyImageDone","ok":' . (ok ? "true" : "false") . '}')
        case "readImageForCopy":
            fn := SN_ExtractRawJsonStr(jsonStr, "fileName")
            du := (fn != "") ? SN_ReadImageAsDataUrl(fn) : ""
            if (du != "" && IsObject(info.wv))
                try info.wv.PostWebMessageAsJson('{"type":"copyImageData","dataUrl":"' . du . '"}')
        case "deletePopoutNote":
            if (!info.isDraft) {
                curData := LoadStickyNoteDataJson()
                updatedData := SN_DeleteNoteFromDataJson(curData, noteId)
                if (updatedData != "") {
                    SaveStickyNoteDataJson(updatedData)
                    PushStickyNoteState("data")
                    SyncAllStickyNotePopouts(noteId)
                }
            }
            info.isDraft := true
        case "closeWindow":
            SetTimer(() => CloseStickyNotePopout(noteId), -1)
        case "openMainNotes":
            SetTimer(() => ShowStickyNote(), -1)
        case "newPopoutNote":
            nowMs := DateDiff(A_NowUTC, "19700101000000", "Seconds") * 1000 + Mod(A_TickCount, 1000)
            while (SN_PopoutMap.Has("n" . nowMs))
                nowMs += 1
            newId := "n" . nowMs
            SetTimer(() => OpenStickyNotePopout(newId, true), -1)
        case "openUrl":
            u := SN_ExtractRawJsonStr(jsonStr, "url")
            if (RegExMatch(u, "i)^https?://"))
                try Run(u)
        case "copyItem":
            txt := SN_ExtractRawJsonStr(jsonStr, "text")
            if (txt != "")
                A_Clipboard := txt
        case "requestPaste":
            PostWebCtxPaste(info.wv)
        case "showCtxMenu":
            kind := SN_ExtractRawJsonStr(jsonStr, "kind")
            hasSel := JsonGetBool(jsonStr, "hasSel")
            hasVal := JsonGetBool(jsonStr, "hasVal")
            isPinned := JsonGetBool(jsonStr, "isPinned")
            hasImg := JsonGetBool(jsonStr, "hasImg")
            ShowWebCtxMenu(info.wv, kind, hasSel, hasVal, true, isPinned, hasImg)
        case "trashPopoutNote":
            if (!info.isDraft) {
                curData := LoadStickyNoteDataJson()
                updatedData := SN_TrashNoteInDataJson(curData, noteId)
                if (updatedData != "") {
                    SaveStickyNoteDataJson(updatedData)
                    PushStickyNoteState("data")
                    SyncAllStickyNotePopouts(noteId)
                }
            }
            SetTimer(() => CloseStickyNotePopout(noteId), -1)
        case "savePopoutNote":
            enc := SN_ExtractRawJsonStr(jsonStr, "noteEnc")
            nj := (enc != "") ? QT_UrlDecode(enc) : SN_ExtractRawJsonStr(jsonStr, "noteJson")
            nj := Trim(nj, " `t`r`n")
            if (SubStr(nj, 1, 1) = "{") {
                wasDraft := info.isDraft
                info.isDraft := false
                curData := LoadStickyNoteDataJson()
                updatedData := SN_UpsertNoteInDataJson(curData, noteId, SN_SanitizeJsonRaw(nj))
                if (updatedData != "") {
                    SaveStickyNoteDataJson(updatedData)
                    if (wasDraft)
                        SN_SaveOpenPopouts()
                    PushStickyNoteState("data")
                    SyncAllStickyNotePopouts(noteId)
                } else {
                    SN_LogClientError("popout", "savePopoutNote", "SN_UpsertNoteInDataJson returned empty", nj)
                    if (IsObject(info.wv))
                        try info.wv.PostWebMessageAsJson('{"type":"syncError","message":"Sync error: failed to update note"}')
                }
            } else {
                SN_LogClientError("popout", "savePopoutNote", "Invalid JSON payload", nj)
                if (IsObject(info.wv))
                    try info.wv.PostWebMessageAsJson('{"type":"syncError","message":"Sync error: invalid note payload"}')
            }
        case "logClientError":
            src := SN_ExtractRawJsonStr(jsonStr, "source")
            ctx := SN_ExtractRawJsonStr(jsonStr, "context")
            msg := SN_ExtractRawJsonStr(jsonStr, "message")
            stk := SN_ExtractRawJsonStr(jsonStr, "stack")
            SN_LogClientError(src != "" ? src : "popout", ctx, msg, stk)
    }
}

PushPopoutState(noteId) {
    global SN_PopoutMap, SN_AutoColor
    if (!SN_PopoutMap.Has(noteId))
        return
    info := SN_PopoutMap[noteId]
    if (!info.ready || !IsObject(info.wv))
        return

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    try info.gui.BackColor := isDark ? "1E2028" : "FFFFFF"
    try info.host.Opt("Background" . (isDark ? "1E2028" : "FFFFFF"))
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", info.hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    dataJson := LoadStickyNoteDataJson()
    nextColor := 0
    noteJson := SN_ExtractSingleNoteJson(dataJson, noteId, &nextColor)
    payload := '{"type":"popoutState"'
        . ',"noteId":"' . EscapeJsonStr(noteId) . '"'
        . ',"isDraft":' . (info.isDraft ? "true" : "false")
        . ',"dark":' . (isDark ? "true" : "false")
        . ',"autoColor":' . (SN_AutoColor ? "true" : "false")
        . ',"pinned":' . (info.pinned ? "true" : "false")
        . ',"nextColor":' . nextColor
        . ',"title":"' . EscapeJsonStr(L("SN_PopoutTitle")) . '"'
        . ',"listTip":"' . EscapeJsonStr(L("SN_Title")) . '"'
        . ',"addTip":"' . EscapeJsonStr(L("SN_AddTip")) . '"'
        . ',"addImageTip":"' . EscapeJsonStr(L("SN_AddImageTip")) . '"'
        . ',"copyImgTip":"' . EscapeJsonStr(L("SN_CtxCopyImg")) . '"'
        . ',"pinTip":"' . EscapeJsonStr(L("SN_PopoutPinTip")) . '"'
        . ',"closeTip":"' . EscapeJsonStr(L("SN_CloseTip")) . '"'
        . ',"ctxCut":"' . EscapeJsonStr(L("SN_CtxCut")) . '"'
        . ',"ctxCopy":"' . EscapeJsonStr(L("SN_CtxCopy")) . '"'
        . ',"ctxPaste":"' . EscapeJsonStr(L("SN_CtxPaste")) . '"'
        . ',"ctxInsertImg":"' . EscapeJsonStr(L("SN_CtxInsertImg")) . '"'
        . ',"ctxSelectAll":"' . EscapeJsonStr(L("SN_CtxSelectAll")) . '"'
        . ',"note":' . (noteJson != "" ? noteJson : "null") . '}'
    try info.wv.PostWebMessageAsJson(payload)
}

SyncAllStickyNotePopouts(skipNoteId := "") {
    global SN_PopoutMap
    if (SN_PopoutMap.Count = 0)
        return
    ids := []
    for nid, _ in SN_PopoutMap {
        if (nid != skipNoteId)
            ids.Push(nid)
    }
    for _, nid in ids
        PushPopoutState(nid)
}

CloseStickyNotePopout(noteId) {
    global SN_PopoutMap, SN_ShuttingDown
    if (!SN_PopoutMap.Has(noteId))
        return
    SN_CapturePopoutGeometry(noteId)
    info := SN_PopoutMap[noteId]
    SN_PopoutMap.Delete(noteId)
    if (!SN_ShuttingDown)
        SN_SaveOpenPopouts()
    if (IsObject(info.wv))
        try info.wv.Close()
    if (IsObject(info.gui))
        try info.gui.Destroy()
}

SN_ExtractSingleNoteJson(dataJson, noteId, &nextColor := 0) {
    nextColor := 0
    if (!SN_FindJsonArrayBounds(dataJson, "notes", &arrStart, &arrEnd))
        return ""
    pos := arrStart + 1
    inStr := false, esc := false, depth := 0, objStart := 0
    firstSeen := false
    while (pos < arrEnd) {
        ch := SubStr(dataJson, pos, 1)
        if (inStr) {
            if (esc)
                esc := false
            else if (ch = "\")
                esc := true
            else if (ch = '"')
                inStr := false
        } else {
            if (ch = '"') {
                inStr := true
            } else if (ch = "{") {
                if (depth = 0)
                    objStart := pos
                depth += 1
            } else if (ch = "}") {
                depth -= 1
                if (depth = 0 && objStart > 0) {
                    objStr := SubStr(dataJson, objStart, pos - objStart + 1)
                    if (!firstSeen) {
                        firstSeen := true
                        if (RegExMatch(objStr, '"color"\s*:\s*(\d+)', &cm))
                            nextColor := Mod(Integer(cm[1]) + 1, 10)
                    }
                    if (SN_ExtractRawJsonStr(objStr, "id") = noteId)
                        return objStr
                    objStart := 0
                }
            }
        }
        pos += 1
    }
    return ""
}

SN_TrashNoteInDataJson(dataJson, noteId) {
    nextColor := 0
    noteStr := SN_ExtractSingleNoteJson(dataJson, noteId, &nextColor)
    if (noteStr = "")
        return ""
    removedData := SN_DeleteNoteFromDataJson(dataJson, noteId)
    if (removedData = "")
        return ""
    if (SN_FindJsonArrayBounds(removedData, "trash", &tStart, &tEnd)) {
        inner := Trim(SubStr(removedData, tStart + 1, tEnd - tStart - 1), " `t`r`n")
        return SubStr(removedData, 1, tStart) . noteStr . (inner != "" ? "," : "") . SubStr(removedData, tStart + 1)
    }
    return removedData
}

SN_DeleteNoteFromDataJson(dataJson, noteId) {
    if (!SN_FindJsonArrayBounds(dataJson, "notes", &arrStart, &arrEnd))
        return ""
    pos := arrStart + 1
    inStr := false, esc := false, depth := 0, objStart := 0
    while (pos < arrEnd) {
        ch := SubStr(dataJson, pos, 1)
        if (inStr) {
            if (esc)
                esc := false
            else if (ch = "\")
                esc := true
            else if (ch = '"')
                inStr := false
        } else {
            if (ch = '"') {
                inStr := true
            } else if (ch = "{") {
                if (depth = 0)
                    objStart := pos
                depth += 1
            } else if (ch = "}") {
                depth -= 1
                if (depth = 0 && objStart > 0) {
                    objStr := SubStr(dataJson, objStart, pos - objStart + 1)
                    if (SN_ExtractRawJsonStr(objStr, "id") = noteId) {
                        left := SubStr(dataJson, 1, objStart - 1)
                        right := SubStr(dataJson, pos + 1)
                        if (RegExMatch(right, "^\s*,"))
                            right := RegExReplace(right, "^\s*,", "", , 1)
                        else if (RegExMatch(left, ",\s*$"))
                            left := RegExReplace(left, ",\s*$", "", , 1)
                        return left . right
                    }
                    objStart := 0
                }
            }
        }
        pos += 1
    }
    return ""
}

SN_UpsertNoteInDataJson(dataJson, noteId, newNoteJson) {
    if (!RegExMatch(dataJson, '"notes"\s*:\s*\['))
        return ""
    RegExMatch(dataJson, '"notes"\s*:\s*\[', &m)
    arrOpenEnd := m.Pos + m.Len - 1
    pos := m.Pos + m.Len
    len := StrLen(dataJson)
    inStr := false, esc := false, depth := 0, objStart := 0
    hasAnyObj := false

    while (pos <= len) {
        ch := SubStr(dataJson, pos, 1)
        if (inStr) {
            if (esc)
                esc := false
            else if (ch = "\")
                esc := true
            else if (ch = '"')
                inStr := false
        } else {
            if (ch = '"') {
                inStr := true
            } else if (ch = "{") {
                if (depth = 0)
                    objStart := pos
                depth += 1
                hasAnyObj := true
            } else if (ch = "}") {
                depth -= 1
                if (depth = 0 && objStart > 0) {
                    objStr := SubStr(dataJson, objStart, pos - objStart + 1)
                    if (SN_ExtractRawJsonStr(objStr, "id") = noteId) {
                        return SubStr(dataJson, 1, objStart - 1) . newNoteJson . SubStr(dataJson, pos + 1)
                    }
                    objStart := 0
                }
            } else if (ch = "]" && depth = 0) {
                break
            }
        }
        pos += 1
    }
    return SubStr(dataJson, 1, arrOpenEnd) . newNoteJson . (hasAnyObj ? "," : "") . SubStr(dataJson, arrOpenEnd + 1)
}

GetStickyNotePopoutHtml() {
    html := SN_LoadNoteEditorAsset("quicknote-popout.html")
    if (html = "")
        return "<!DOCTYPE html><html><body>Missing quicknote-popout.html</body></html>"
    html := StrReplace(html, "{{SHARED_KEEP_THUMBS_CSS}}", SN_GetSharedKeepThumbsCss())
    html := StrReplace(html, "{{SHARED_CTX_MENU_CSS}}", SN_GetSharedCtxMenuCss())
    html := StrReplace(html, "{{SHARED_NOTE_EDITOR_CSS}}", SN_GetSharedNoteEditorCss())
    html := StrReplace(html, "{{SHARED_LIGHTBOX_CSS}}", SN_GetSharedLightboxCss())
    html := StrReplace(html, "{{SHARED_LIGHTBOX_HTML}}", SN_GetSharedLightboxHtml())
    html := StrReplace(html, "{{SHARED_IMAGE_JS}}", SN_GetSharedImageJs())
    html := StrReplace(html, "{{SHARED_LIGHTBOX_JS}}", SN_GetSharedLightboxJs())
    html := StrReplace(html, "{{SHARED_NOTE_EDITOR_JS}}", SN_GetSharedNoteEditorJs())
    return html
}
