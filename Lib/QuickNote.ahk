; ========================================================
; QuickNote.ahk - Ghi chú nổi (WebView2 Sticky Note)
; ========================================================
global SN_PickingFile := false
global SN_IconBig := 0
global SN_IconSmall := 0

SN_SetWindowAppId(hwnd, appId) {
    if (!hwnd || appId = "")
        return false
    iidStore := Buffer(16, 0)
    if (DllCall("Ole32\CLSIDFromString", "WStr", "{886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99}", "Ptr", iidStore.Ptr, "Int") < 0)
        return false
    pStore := 0
    hr := DllCall("Shell32\SHGetPropertyStoreForWindow", "Ptr", hwnd, "Ptr", iidStore.Ptr, "Ptr*", &pStore, "Int")
    if (hr < 0 || !pStore)
        return false
    pkey := Buffer(20, 0)
    DllCall("Ole32\CLSIDFromString", "WStr", "{9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3}", "Ptr", pkey.Ptr, "Int")
    NumPut("UInt", 5, pkey, 16) ; PKEY_AppUserModel_ID
    propVar := Buffer(24, 0)
    NumPut("UShort", 31, propVar, 0) ; VT_LPWSTR
    NumPut("Ptr", StrPtr(appId), propVar, 8)
    ok := false
    try {
        hrSet := ComCall(6, pStore, "Ptr", pkey.Ptr, "Ptr", propVar.Ptr, "Int") ; SetValue
        if (hrSet >= 0) {
            ComCall(7, pStore, "Int") ; Commit
            ok := true
        }
    }
    ObjRelease(pStore)
    return ok
}

SN_CreateStickyNoteIcon(size := 32) {
    static gdipToken := 0
    if (!gdipToken) {
        si := Buffer(24, 0)
        NumPut("UInt", 1, si, 0)
        if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &gdipToken, "Ptr", si.Ptr, "Ptr", 0) != 0)
            return 0
    }
    pBitmap := 0
    if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", size, "Int", size, "Int", 0, "UInt", 0x26200A, "Ptr", 0, "Ptr*", &pBitmap) != 0 || !pBitmap)
        return 0
    pGraphics := 0
    if (DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics) != 0 || !pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return 0
    }
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4) ; HighQuality

    pad := size * 0.08
    w := size - pad * 2
    r := size * 0.16
    fold := size * 0.24

    ; Thân tờ ghi chú màu vàng hổ phách (#FBBF24)
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    x1 := pad, y1 := pad, x2 := pad + w, y2 := pad + w
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x1, "Float", y1, "Float", r * 2, "Float", r * 2, "Float", 180, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x2 - r * 2, "Float", y1, "Float", r * 2, "Float", r * 2, "Float", 270, "Float", 90)
    DllCall("gdiplus\GdipAddPathLine", "Ptr", pPath, "Float", x2, "Float", y1 + r, "Float", x2, "Float", y2 - fold)
    DllCall("gdiplus\GdipAddPathLine", "Ptr", pPath, "Float", x2, "Float", y2 - fold, "Float", x2 - fold, "Float", y2)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x1, "Float", y2 - r * 2, "Float", r * 2, "Float", r * 2, "Float", 90, "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)

    pBrushBody := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFFBBF24, "Ptr*", &pBrushBody)
    DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBrushBody, "Ptr", pPath)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrushBody)

    pPenBorder := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFFD97706, "Float", Max(1.0, size * 0.045), "Int", 2, "Ptr*", &pPenBorder)
    DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pPenBorder, "Ptr", pPath)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pPenBorder)
    DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)

    ; Góc gập sáng màu (#FEF3C7)
    pFoldPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pFoldPath)
    DllCall("gdiplus\GdipAddPathLine", "Ptr", pFoldPath, "Float", x2 - fold, "Float", y2, "Float", x2 - fold, "Float", y2 - fold)
    DllCall("gdiplus\GdipAddPathLine", "Ptr", pFoldPath, "Float", x2 - fold, "Float", y2 - fold, "Float", x2, "Float", y2 - fold)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", pFoldPath)
    pBrushFold := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFFEF3C7, "Ptr*", &pBrushFold)
    DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBrushFold, "Ptr", pFoldPath)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrushFold)
    DllCall("gdiplus\GdipDeletePath", "Ptr", pFoldPath)

    ; 3 dòng chữ tối màu (#78350F)
    pPenLine := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0xCC78350F, "Float", Max(1.2, size * 0.07), "Int", 2, "Ptr*", &pPenLine)
    DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPenLine, "Int", 2) ; RoundCap
    DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPenLine, "Int", 2)
    lx1 := x1 + w * 0.20
    lx2 := x2 - w * 0.20
    lx3 := x2 - w * 0.34
    DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPenLine, "Float", lx1, "Float", y1 + w * 0.30, "Float", lx2, "Float", y1 + w * 0.30)
    DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPenLine, "Float", lx1, "Float", y1 + w * 0.50, "Float", lx2, "Float", y1 + w * 0.50)
    DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPenLine, "Float", lx1, "Float", y1 + w * 0.70, "Float", lx3, "Float", y1 + w * 0.70)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pPenLine)

    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    hIcon := 0
    DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", pBitmap, "Ptr*", &hIcon)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    return hIcon
}

SN_ApplyStickyNoteIcon(hwnd) {
    global SN_IconBig, SN_IconSmall
    if (!hwnd)
        return
    if (!SN_IconBig)
        SN_IconBig := SN_CreateStickyNoteIcon(48)
    if (!SN_IconSmall)
        SN_IconSmall := SN_CreateStickyNoteIcon(16)
    if (SN_IconBig)
        DllCall("SendMessageW", "Ptr", hwnd, "UInt", 0x0080, "Ptr", 1, "Ptr", SN_IconBig, "Ptr") ; WM_SETICON ICON_BIG
    if (SN_IconSmall)
        DllCall("SendMessageW", "Ptr", hwnd, "UInt", 0x0080, "Ptr", 0, "Ptr", SN_IconSmall, "Ptr") ; WM_SETICON ICON_SMALL
}

; ========================================================
; GHI CHÚ NỔI HIỆN ĐẠI (WEBVIEW2 STICKY NOTE)
; ========================================================
GetStickyNoteDataDir() {
    dir := A_AppData . "\GestureMouse"
    if (!DirExist(dir))
        try DirCreate(dir)
    return dir
}

GetStickyNoteImagesDir() {
    dir := GetStickyNoteDataDir() . "\images"
    if (!DirExist(dir))
        try DirCreate(dir)
    return dir
}

SN_DecodeDataUrlBase64(dataUrl, &buf, &byteLen) {
    commaPos := InStr(dataUrl, ",")
    b64 := commaPos ? SubStr(dataUrl, commaPos + 1) : dataUrl
    if (b64 = "")
        return false
    byteLen := 0
    if (!DllCall("Crypt32\CryptStringToBinaryW", "WStr", b64, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &byteLen, "Ptr", 0, "Ptr", 0) || byteLen <= 0)
        return false
    buf := Buffer(byteLen, 0)
    return !!DllCall("Crypt32\CryptStringToBinaryW", "WStr", b64, "UInt", 0, "UInt", 1, "Ptr", buf.Ptr, "UInt*", &byteLen, "Ptr", 0, "Ptr", 0)
}

SN_SaveImageFromDataUrl(fileName, dataUrl) {
    if (!RegExMatch(fileName, "i)^[A-Za-z0-9_.-]+\.(?:webp|png|jpe?g)$"))
        return false
    if (!SN_DecodeDataUrlBase64(dataUrl, &buf, &byteLen))
        return false
    outPath := GetStickyNoteImagesDir() . "\" . fileName
    try {
        f := FileOpen(outPath, "w")
        f.RawWrite(buf, byteLen)
        f.Close()
        return true
    }
    return false
}

SN_CopyImageFromDataUrl(dataUrl) {
    static gdipToken := 0
    if (!SN_DecodeDataUrlBase64(dataUrl, &buf, &byteLen))
        return false
    if (!gdipToken) {
        si := Buffer(24, 0)
        NumPut("UInt", 1, si, 0)
        if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &gdipToken, "Ptr", si.Ptr, "Ptr", 0) != 0)
            return false
    }
    pStream := DllCall("Shlwapi\SHCreateMemStream", "Ptr", buf.Ptr, "UInt", byteLen, "Ptr")
    if (!pStream)
        return false
    pBitmap := 0
    hr := DllCall("gdiplus\GdipCreateBitmapFromStream", "Ptr", pStream, "Ptr*", &pBitmap, "Int")
    ObjRelease(pStream)
    if (hr != 0 || !pBitmap)
        return false
    w := 0, h := 0
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", pBitmap, "UInt*", &w)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", pBitmap, "UInt*", &h)
    hBitmap := 0
    hr2 := DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0xFFFFFFFF, "Int")
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    if (hr2 != 0 || !hBitmap || w <= 0 || h <= 0) {
        if (hBitmap)
            DllCall("DeleteObject", "Ptr", hBitmap)
        return false
    }

    imgSize := w * h * 4
    hDib := DllCall("GlobalAlloc", "UInt", 0x0042, "UPtr", 40 + imgSize, "Ptr")
    if (!hDib) {
        DllCall("DeleteObject", "Ptr", hBitmap)
        return false
    }
    pDib := DllCall("GlobalLock", "Ptr", hDib, "Ptr")
    NumPut("UInt", 40, "Int", w, "Int", h, "UShort", 1, "UShort", 32, "UInt", 0, "UInt", imgSize, pDib, 0)
    hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    DllCall("GetDIBits", "Ptr", hdc, "Ptr", hBitmap, "UInt", 0, "UInt", h, "Ptr", pDib + 40, "Ptr", pDib, "UInt", 0)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
    DllCall("GlobalUnlock", "Ptr", hDib)
    DllCall("DeleteObject", "Ptr", hBitmap)

    cfPng := DllCall("RegisterClipboardFormatW", "WStr", "PNG", "UInt")
    hPng := DllCall("GlobalAlloc", "UInt", 0x0042, "UPtr", byteLen, "Ptr")
    if (hPng) {
        pPng := DllCall("GlobalLock", "Ptr", hPng, "Ptr")
        DllCall("RtlMoveMemory", "Ptr", pPng, "Ptr", buf.Ptr, "UPtr", byteLen)
        DllCall("GlobalUnlock", "Ptr", hPng)
    }

    opened := false
    Loop 4 {
        if (DllCall("OpenClipboard", "Ptr", A_ScriptHwnd)) {
            opened := true
            break
        }
        Sleep(15)
    }
    if (!opened) {
        DllCall("GlobalFree", "Ptr", hDib)
        if (hPng)
            DllCall("GlobalFree", "Ptr", hPng)
        return false
    }
    DllCall("EmptyClipboard")
    okDib := DllCall("SetClipboardData", "UInt", 8, "Ptr", hDib, "Ptr") ; CF_DIB = 8
    if (!okDib)
        DllCall("GlobalFree", "Ptr", hDib)
    if (cfPng && hPng) {
        if (!DllCall("SetClipboardData", "UInt", cfPng, "Ptr", hPng, "Ptr"))
            DllCall("GlobalFree", "Ptr", hPng)
    }
    DllCall("CloseClipboard")
    return !!okDib
}

SN_ReadImageAsDataUrl(fileName) {
    if (!RegExMatch(fileName, "i)^[A-Za-z0-9_.-]+\.(webp|png|jpe?g)$", &m))
        return ""
    fp := GetStickyNoteImagesDir() . "\" . fileName
    if (!FileExist(fp))
        return ""
    try {
        f := FileOpen(fp, "r")
        len := f.Length
        if (len <= 0) {
            f.Close()
            return ""
        }
        buf := Buffer(len, 0)
        f.RawRead(buf, len)
        f.Close()
    } catch {
        return ""
    }
    cch := 0
    if (!DllCall("Crypt32\CryptBinaryToStringW", "Ptr", buf.Ptr, "UInt", len, "UInt", 0x40000001, "Ptr", 0, "UInt*", &cch) || cch <= 0)
        return ""
    outBuf := Buffer(cch * 2, 0)
    if (!DllCall("Crypt32\CryptBinaryToStringW", "Ptr", buf.Ptr, "UInt", len, "UInt", 0x40000001, "Ptr", outBuf.Ptr, "UInt*", &cch))
        return ""
    b64 := StrGet(outBuf, "UTF-16")
    ext := StrLower(m[1])
    if (ext = "jpg")
        ext := "jpeg"
    return "data:image/" . ext . ";base64," . b64
}

SN_GcStickyNoteImages(keepStr) {
    keepMap := Map()
    if (keepStr != "") {
        for _, fn in StrSplit(keepStr, "|") {
            fn := Trim(fn)
            if (fn != "")
                keepMap[fn] := true
        }
    }
    imgDir := GetStickyNoteImagesDir()
    Loop Files, imgDir . "\*.*" {
        if (RegExMatch(A_LoopFileName, "i)^[A-Za-z0-9_.-]+\.(?:webp|png|jpe?g)$") && !keepMap.Has(A_LoopFileName)) {
            try FileDelete(A_LoopFileFullPath)
        }
    }
}

GetStickyNoteFilePath() {
    return GetStickyNoteDataDir() . "\stickynote.txt"
}

GetStickyNoteJsonPath() {
    return GetStickyNoteDataDir() . "\notes.json"
}

SN_SanitizeJsonRaw(raw) {
    out := ""
    inStr := false
    esc := false
    len := StrLen(raw)
    i := 1
    while (i <= len) {
        ch := SubStr(raw, i, 1)
        if (inStr) {
            if (esc) {
                out .= ch
                esc := false
            } else if (ch = "\") {
                nxt := (i < len) ? SubStr(raw, i + 1, 1) : ""
                isValidEsc := (nxt = '"' || nxt = "\" || nxt = "/" || nxt = "b" || nxt = "f" || nxt = "n" || nxt = "r" || nxt = "t")
                    || (nxt = "u" && i + 5 <= len && RegExMatch(SubStr(raw, i + 2, 4), "i)^[0-9a-f]{4}$"))
                if (isValidEsc) {
                    out .= ch
                    esc := true
                } else {
                    out .= "\\"
                }
            } else if (ch = '"') {
                out .= ch
                inStr := false
            } else if (ch = "`r") {
                if (i < len && SubStr(raw, i + 1, 1) = "`n")
                    i += 1
                out .= "\n"
            } else if (ch = "`n") {
                out .= "\n"
            } else if (ch = "`t") {
                out .= "\t"
            } else {
                out .= ch
            }
        } else {
            if (ch = '"')
                inStr := true
            out .= ch
        }
        i += 1
    }
    return out
}

LoadStickyNoteDataJson() {
    jsonPath := GetStickyNoteJsonPath()
    if (FileExist(jsonPath)) {
        try {
            raw := Trim(FileRead(jsonPath, "UTF-8"), " `t`r`n")
            if (SubStr(raw, 1, 1) = "{") {
                fixed := SN_SanitizeJsonRaw(raw)
                if (fixed != raw)
                    SaveStickyNoteDataJson(fixed)
                return fixed
            }
            if (SubStr(raw, 1, 1) = "[") {
                migrated := '{"notes":' . SN_SanitizeJsonRaw(raw) . ',"trash":[]}'
                SaveStickyNoteDataJson(migrated)
                return migrated
            }
        }
    }
    ; Tự động migrate từ stickynote.txt cũ nếu có
    txtPath := GetStickyNoteFilePath()
    if (FileExist(txtPath)) {
        try {
            oldTxt := FileRead(txtPath, "UTF-8")
            oldNorm := StrReplace(oldTxt, "`r`n", "`n")
            parts := StrSplit(oldNorm, "──────────")
            arrJson := "["
            first := true
            idx := 0
            for _, p in parts {
                trimmed := Trim(p, " `t`r`n")
                if (trimmed = "")
                    continue
                if (!first)
                    arrJson .= ","
                first := false
                arrJson .= '{"id":"n' . A_TickCount . '_' . idx . '","text":"' . EscapeJsonStr(trimmed) . '","color":' . Mod(idx, 4) . '}'
                idx += 1
            }
            arrJson .= "]"
            migrated := '{"notes":' . arrJson . ',"trash":[]}'
            SaveStickyNoteDataJson(migrated)
            return migrated
        }
    }
    return '{"notes":[],"trash":[]}'
}

SaveStickyNoteDataJson(jsonObjStr) {
    fp := GetStickyNoteJsonPath()
    tmpFp := fp . ".tmp"
    try {
        if (FileExist(tmpFp))
            FileDelete(tmpFp)
        FileAppend(jsonObjStr, tmpFp, "UTF-8")
        FileMove(tmpFp, fp, 1)
    }
}

SN_ExtractNotesArrayFromData(dataJson) {
    if RegExMatch(dataJson, 's)"notes"\s*:\s*(\[.*?\])\s*,\s*"trash"\s*:', &m)
        return m[1]
    if RegExMatch(dataJson, 's)"notes"\s*:\s*(\[.*\])', &m)
        return m[1]
    return "[]"
}

LoadStickyNoteText() {
    dataJson := LoadStickyNoteDataJson()
    notesArr := SN_ExtractNotesArrayFromData(dataJson)
    if (notesArr = "[]")
        return ""
    out := ""
    pos := 1
    while (pos <= StrLen(notesArr)) {
        t := SN_ExtractRawJsonStr(notesArr, "text", pos, &nextPos)
        if (!nextPos)
            break
        t := StrReplace(t, "`n", "`r`n")
        if (t != "")
            out .= (out != "" ? "`r`n──────────`r`n" : "") . t
        pos := nextPos
    }
    return out
}

AppendToStickyNote(txt) {
    global SN_IsVisible, SN_WebReady, SN_WV, StickyNoteHotkey
    trimmed := Trim(txt, " `t`r`n")
    if (trimmed = "")
        return

    dataJson := Trim(LoadStickyNoteDataJson(), " `t`r`n")
    notesArr := SN_ExtractNotesArrayFromData(dataJson)
    trashArr := "[]"
    if RegExMatch(dataJson, 's)"trash"\s*:\s*(\[.*\])\s*\}$', &tm)
        trashArr := tm[1]

    colorIdx := 0
    if RegExMatch(notesArr, '"color"\s*:\s*(\d+)', &cm)
        colorIdx := Mod(Integer(cm[1]) + 1, 4)
    newItem := '{"id":"n' . A_TickCount . '","text":"' . EscapeJsonStr(trimmed) . '","color":' . colorIdx . '}'
    if (notesArr = "" || notesArr = "[]")
        updatedNotes := "[" . newItem . "]"
    else
        updatedNotes := "[" . newItem . "," . SubStr(notesArr, 2)

    SaveStickyNoteDataJson('{"notes":' . updatedNotes . ',"trash":' . trashArr . '}')

    if (SN_IsVisible && SN_WebReady && IsObject(SN_WV))
        PushStickyNoteState()

    ShowAddedToNoteToast()
}

ShowAddedToNoteToast() {
    static toastGui := ""
    static toastHwnd := 0
    static toastBmp := 0
    static closeTimer := 0
    static hoverTimer := 0
    static clickHook := ""
    static cursorHook := ""
    static toastRect := { x: 0, y: 0, w: 0, h: 0 }
    static wasHovered := false

    closeToast(*) {
        if (closeTimer) {
            SetTimer(closeTimer, 0)
            closeTimer := 0
        }
        if (hoverTimer) {
            SetTimer(hoverTimer, 0)
            hoverTimer := 0
        }
        if (clickHook != "") {
            try OnMessage(0x0201, clickHook, 0)
            clickHook := ""
        }
        if (cursorHook != "") {
            try OnMessage(0x0020, cursorHook, 0)
            cursorHook := ""
        }
        if (toastBmp) {
            DllCall("DeleteObject", "Ptr", toastBmp)
            toastBmp := 0
        }
        if (IsObject(toastGui)) {
            try toastGui.Destroy()
            toastGui := ""
        }
        toastHwnd := 0
        wasHovered := false
    }
    openNotesFromToast(*) {
        closeToast()
        ShowStickyNote()
    }
    onToastClick(wParam, lParam, msg, hwnd) {
        if (toastHwnd && hwnd = toastHwnd) {
            SetTimer(openNotesFromToast, -1)
            return 0
        }
    }
    onToastCursor(wParam, lParam, msg, hwnd) {
        if (toastHwnd && hwnd = toastHwnd) {
            DllCall("SetCursor", "Ptr", DllCall("LoadCursor", "Ptr", 0, "Ptr", 32649, "Ptr")) ; IDC_HAND
            return 1
        }
    }
    checkToastHover(*) {
        if (!toastHwnd || !DllCall("IsWindow", "Ptr", toastHwnd))
            return
        ptH := Buffer(8, 0)
        DllCall("GetCursorPos", "Ptr", ptH.Ptr)
        cx := NumGet(ptH, 0, "Int"), cy := NumGet(ptH, 4, "Int")
        inRect := (cx >= toastRect.x && cx <= toastRect.x + toastRect.w && cy >= toastRect.y && cy <= toastRect.y + toastRect.h)
        if (inRect) {
            wasHovered := true
            if (closeTimer)
                SetTimer(closeTimer, 0)
        } else if (wasHovered) {
            wasHovered := false
            if (closeTimer)
                SetTimer(closeTimer, -1500)
        }
    }

    closeToast()

    scale := A_ScreenDPI / 96.0
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    bgCol := isDark ? 0xFA1E2430 : 0xFAFFFFFF
    brdCol := isDark ? 0xCC64748B : 0xCC94A3B8
    innerHi := isDark ? 0x24FFFFFF : 0x00000000
    fgCol := isDark ? 0xFFF8FAFC : 0xFF0F172A
    btnBg := isDark ? 0xFF3B82F6 : 0xFF2563EB
    btnFg := 0xFFFFFFFF

    msgTxt := L("SN_NoteAddedPill")
    btnTxt := L("SN_NoteAddedOpen")

    ; Đo kích thước text bằng GDI+ để không bao giờ bị cắt chữ ở mọi DPI
    pTmpBmp := 0, pTmpG := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 1, "Int", 1, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pTmpBmp)
    if (!pTmpBmp)
        return
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pTmpBmp, "Ptr*", &pTmpG)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pTmpG, "Int", 4)

    pFam := 0, pFontMsg := 0, pFontBtn := 0, pFmt := 0
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFam)
    DllCall("gdiplus\GdipCreateFont", "Ptr", pFam, "Float", 9.5 * scale, "Int", 1, "Int", 3, "Ptr*", &pFontMsg)
    DllCall("gdiplus\GdipCreateFont", "Ptr", pFam, "Float", 8.8 * scale, "Int", 1, "Int", 3, "Ptr*", &pFontBtn)
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0x4000, "Int", 0, "Ptr*", &pFmt)
    DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFmt, "Int", 0)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFmt, "Int", 1)

    layout := Buffer(16, 0), NumPut("Float", 0, "Float", 0, "Float", 2000.0, "Float", 200.0, layout)
    rcMsg := Buffer(16, 0), rcBtn := Buffer(16, 0)
    DllCall("gdiplus\GdipMeasureString", "Ptr", pTmpG, "WStr", msgTxt, "Int", -1, "Ptr", pFontMsg, "Ptr", layout.Ptr, "Ptr", pFmt, "Ptr", rcMsg.Ptr, "Int*", 0, "Int*", 0)
    DllCall("gdiplus\GdipMeasureString", "Ptr", pTmpG, "WStr", btnTxt, "Int", -1, "Ptr", pFontBtn, "Ptr", layout.Ptr, "Ptr", pFmt, "Ptr", rcBtn.Ptr, "Int*", 0, "Int*", 0)
    msgW := Ceil(NumGet(rcMsg, 8, "Float"))
    btnTxtW := Ceil(NumGet(rcBtn, 8, "Float"))

    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pTmpG)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pTmpBmp)

    shPad := Round(7 * scale)
    padL := Round(14 * scale), padR := Round(8 * scale), gap := Round(10 * scale)
    btnW := Max(Round(44 * scale), btnTxtW + Round(18 * scale))
    btnH := Round(23 * scale)
    pillH := Round(36 * scale)
    pillW := padL + msgW + gap + btnW + padR
    w := pillW + shPad * 2
    h := pillH + shPad * 2

    pBitmap := 0, pGraphics := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBitmap)
    if (!pBitmap) {
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFmt)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFontMsg)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFontBtn)
        DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFam)
        return
    }
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", pGraphics, "Int", 2)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", 0x00000000)

    ; Bóng đổ mềm nhiều lớp để nổi bật trên cả nền trắng và nền đen
    for idx, alpha in [0x10000000, 0x18000000, 0x22000000] {
        spread := (4 - idx) * 1.6 * scale
        offY := (4 - idx) * 0.8 * scale
        sPath := CreateMicRoundedRectPath(shPad - spread, shPad - spread + offY, pillW + spread * 2, pillH + spread * 2, (pillH + spread * 2) / 2.0)
        if (sPath) {
            pShBrush := 0
            DllCall("gdiplus\GdipCreateSolidFill", "UInt", alpha, "Ptr*", &pShBrush)
            if (pShBrush) {
                DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pShBrush, "Ptr", sPath)
                DllCall("gdiplus\GdipDeleteBrush", "Ptr", pShBrush)
            }
            DllCall("gdiplus\GdipDeletePath", "Ptr", sPath)
        }
    }

    pillPath := CreateMicRoundedRectPath(Float(shPad), Float(shPad), Float(pillW), Float(pillH), pillH / 2.0)
    if (pillPath) {
        pBgBrush := 0, pBrdPen := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", bgCol, "Ptr*", &pBgBrush)
        if (pBgBrush) {
            DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBgBrush, "Ptr", pillPath)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
        }
        DllCall("gdiplus\GdipCreatePen1", "UInt", brdCol, "Float", 1.25 * scale, "Int", 2, "Ptr*", &pBrdPen)
        if (pBrdPen) {
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pBrdPen, "Ptr", pillPath)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pBrdPen)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", pillPath)
    }
    if (innerHi) {
        inPath := CreateMicRoundedRectPath(shPad + 1.2 * scale, shPad + 1.2 * scale, pillW - 2.4 * scale, pillH - 2.4 * scale, (pillH - 2.4 * scale) / 2.0)
        if (inPath) {
            pInPen := 0
            DllCall("gdiplus\GdipCreatePen1", "UInt", innerHi, "Float", 1.0 * scale, "Int", 2, "Ptr*", &pInPen)
            if (pInPen) {
                DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pInPen, "Ptr", inPath)
                DllCall("gdiplus\GdipDeletePen", "Ptr", pInPen)
            }
            DllCall("gdiplus\GdipDeletePath", "Ptr", inPath)
        }
    }

    pFgBrush := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", fgCol, "Ptr*", &pFgBrush)
    if (pFgBrush) {
        rMsg := Buffer(16, 0), NumPut("Float", Float(shPad + padL), "Float", Float(shPad), "Float", msgW + 4.0, "Float", Float(pillH), rMsg)
        DllCall("gdiplus\GdipDrawString", "Ptr", pGraphics, "WStr", msgTxt, "Int", -1, "Ptr", pFontMsg, "Ptr", rMsg.Ptr, "Ptr", pFmt, "Ptr", pFgBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pFgBrush)
    }

    btnX := shPad + padL + msgW + gap
    btnY := shPad + (pillH - btnH) / 2.0
    btnPath := CreateMicRoundedRectPath(Float(btnX), Float(btnY), Float(btnW), Float(btnH), btnH / 2.0)
    if (btnPath) {
        pBtnBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", btnBg, "Ptr*", &pBtnBrush)
        if (pBtnBrush) {
            DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBtnBrush, "Ptr", btnPath)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBtnBrush)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", btnPath)
    }

    pBtnFgBrush := 0
    DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFmt, "Int", 1)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", btnFg, "Ptr*", &pBtnFgBrush)
    if (pBtnFgBrush) {
        rBtn := Buffer(16, 0), NumPut("Float", Float(btnX), "Float", Float(btnY), "Float", Float(btnW), "Float", Float(btnH), rBtn)
        DllCall("gdiplus\GdipDrawString", "Ptr", pGraphics, "WStr", btnTxt, "Int", -1, "Ptr", pFontBtn, "Ptr", rBtn.Ptr, "Ptr", pFmt, "Ptr", pBtnFgBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBtnFgBrush)
    }

    DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFmt)
    DllCall("gdiplus\GdipDeleteFont", "Ptr", pFontMsg)
    DllCall("gdiplus\GdipDeleteFont", "Ptr", pFontBtn)
    DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFam)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    if (!hBitmap)
        return
    toastBmp := hBitmap

    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt.Ptr)
    mx := NumGet(pt, 0, "Int"), my := NumGet(pt, 4, "Int")
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    px := Min(Max(mx - (w // 2), waL + 6), waR - w - 6)
    py := my - h - Round(6 * scale)
    if (py < waT + 6)
        py := Min(waB - h - 6, my + Round(10 * scale))

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x08000000 -DPIScale")
    g.Show("NoActivate x" . px . " y" . py . " w" . w . " h" . h)
    toastGui := g
    toastHwnd := g.Hwnd
    toastRect := { x: px + shPad, y: py + shPad, w: pillW, h: pillH }

    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", toastBmp, "Ptr")
    ptDst := Buffer(8, 0), NumPut("Int", px, "Int", py, ptDst)
    sz := Buffer(8, 0), NumPut("Int", w, "Int", h, sz)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0), NumPut("UChar", 0, "UChar", 0, "UChar", 255, "UChar", 1, blend)
    DllCall("UpdateLayeredWindow", "Ptr", toastHwnd, "Ptr", hdcScreen, "Ptr", ptDst.Ptr, "Ptr", sz.Ptr, "Ptr", hdcMem, "Ptr", ptSrc.Ptr, "UInt", 0, "Ptr", blend.Ptr, "UInt", 2)
    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

    clickHook := onToastClick
    cursorHook := onToastCursor
    OnMessage(0x0201, clickHook)
    OnMessage(0x0020, cursorHook)
    closeTimer := closeToast
    hoverTimer := checkToastHover
    SetTimer(closeTimer, -3200)
    SetTimer(hoverTimer, 120)
}

ToggleStickyNote() {
    global QuickTextEnabled, SN_Gui, SN_IsVisible
    if (!QuickTextEnabled)
        return
    if (SN_IsVisible && IsObject(SN_Gui))
        HideStickyNote()
    else
        ShowStickyNote()
}

ShowStickyNote(noActivate := false) {
    global SN_Gui, SN_Hwnd, SN_BodyHost, SN_WV, SN_WebReady, SN_IsVisible
    global SN_Pinned, SN_ViewMode, SN_TrashOpen, SN_Collapsed
    global SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH, SN_IsDark, SN_UserResized

    SN_UserResized := false
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    SN_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    if (IsObject(SN_Gui) && SN_Hwnd && DllCall("IsWindow", "Ptr", SN_Hwnd)) {
        if (SN_Collapsed)
            ToggleStickyNoteCollapse()
        SN_Gui.BackColor := isDark ? "1E2028" : "FFFFFF"
        try SN_BodyHost.Opt("Background" . (isDark ? "1E2028" : "FFFFFF"))
        try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)
        if (IsObject(SN_WV))
            SN_WV.SetVisible(true)
        SN_Gui.Show(noActivate ? "NoActivate" : "")
        if (!noActivate) {
            WinActivate("ahk_id " . SN_Hwnd)
            if (IsObject(SN_WV))
                SN_WV.Focus()
        }
        SN_IsVisible := true
        if (SN_WebReady)
            PushStickyNoteState()
        if (SN_AutoHide)
            SetTimer(CheckStickyNoteFocus, 90)
        return
    }

    SN_WebReady := false
    SN_Collapsed := false
    SN_TrashOpen := false
    toolOpt := SN_AutoHide ? "+ToolWindow " : ""
    g := Gui((SN_Pinned ? "+AlwaysOnTop " : "") . "-Caption +Resize " . toolOpt . "+MinSize420x42", L("SN_Title"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    SN_Gui := g
    SN_Hwnd := g.Hwnd
    SN_SetWindowAppId(SN_Hwnd, "GestureMouse.QuickNote")
    SN_ApplyStickyNoteIcon(SN_Hwnd)
    SN_ApplyTaskbarWindowMode(false)

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    initW := Min(Max(420, SN_LastWidth), Max(420, waR - waL - 40))
    initH := Min(Max(320, SN_LastExpandedH), Max(320, waB - waT - 40))

    ; Host duy nhất cho WebView2 (chừa viền 3px để kéo resize góc/cạnh mượt và không chớp header)
    SN_BodyHost := g.AddText("x3 y3 w" . (initW - 6) . " h" . (initH - 6) . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")

    g.OnEvent("Size", OnStickyNoteSize)
    g.OnEvent("Close", (*) => HideStickyNote())
    g.OnEvent("Escape", (*) => HideStickyNote())

    if (SN_LastX >= waL && SN_LastX <= waR - 80 && SN_LastY >= waT && SN_LastY <= waB - 60) {
        px := SN_LastX
        py := SN_LastY
    } else {
        px := waL + ((waR - waL - initW) // 2)
        py := waT + ((waB - waT - initH) // 2)
    }
    g.Show((noActivate ? "NoActivate " : "") . "x" . px . " y" . py . " w" . initW . " h" . initH)

    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    SN_IsVisible := true
    try {
        SN_WV := WebView2Host(SN_BodyHost, "", OnStickyNoteWebReady, bgArgb)
        SN_WV.OnMessage := OnStickyNoteWebMessage
    }
    if (SN_AutoHide)
        SetTimer(CheckStickyNoteFocus, 90)
}

CaptureStickyNoteGeometry() {
    global SN_Hwnd, SN_Collapsed, SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH
    if (!SN_Hwnd || !DllCall("IsWindow", "Ptr", SN_Hwnd))
        return
    rc := Buffer(16, 0)
    if (DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr)) {
        wl := NumGet(rc, 0, "Int"), wt := NumGet(rc, 4, "Int")
        wr := NumGet(rc, 8, "Int"), wb := NumGet(rc, 12, "Int")
        dpiScale := A_ScreenDPI / 96.0
        logW := Round((wr - wl) / dpiScale)
        logH := Round((wb - wt) / dpiScale)
        SN_LastX := wl
        SN_LastY := wt
        if (logW >= 420)
            SN_LastWidth := logW
        if (!SN_Collapsed && logH >= 320)
            SN_LastExpandedH := logH
    }
}

ToggleStickyNotePin(*) {
    global SN_Gui, SN_Pinned
    SN_Pinned := !SN_Pinned
    if (IsObject(SN_Gui))
        SN_Gui.Opt(SN_Pinned ? "+AlwaysOnTop" : "-AlwaysOnTop")
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    PushStickyNoteState()
}

SN_ApplyTaskbarWindowMode(reShow := false) {
    global SN_Gui, SN_Hwnd, SN_AutoHide, SN_IsVisible, SN_WV
    if (!IsObject(SN_Gui) || !SN_Hwnd)
        return
    if (reShow && SN_IsVisible)
        SN_Gui.Hide()
    if (SN_AutoHide) {
        SN_Gui.Opt("+ToolWindow")
        try WinSetExStyle("-0x00040000", "ahk_id " . SN_Hwnd) ; -WS_EX_APPWINDOW
    } else {
        SN_Gui.Opt("-ToolWindow")
        try WinSetExStyle("+0x00040000", "ahk_id " . SN_Hwnd) ; +WS_EX_APPWINDOW
    }
    if (reShow && SN_IsVisible) {
        SN_Gui.Show()
        WinActivate("ahk_id " . SN_Hwnd)
        if (IsObject(SN_WV)) {
            SN_WV.SetVisible(true)
            SN_WV.Resize()
        }
    }
}

ToggleStickyNoteAutoHide(*) {
    global SN_AutoHide
    SN_AutoHide := !SN_AutoHide
    if (SN_AutoHide)
        SetTimer(CheckStickyNoteFocus, 90)
    else
        SetTimer(CheckStickyNoteFocus, 0)
    SN_ApplyTaskbarWindowMode(true)
    SaveStickyNoteWinState()
    PushStickyNoteState()
}

ToggleStickyNoteView(*) {
    global SN_ViewMode, SN_TrashOpen
    SN_TrashOpen := false
    SN_ViewMode := (SN_ViewMode = "card") ? "list" : "card"
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    PushStickyNoteState()
}

ToggleStickyNoteTrash(*) {
    global SN_TrashOpen
    SN_TrashOpen := !SN_TrashOpen
    PushStickyNoteState()
}

ToggleStickyNoteCollapse(*) {
    global SN_Gui, SN_Hwnd, SN_Collapsed, SN_LastExpandedH, SN_AutoSizing
    if (!IsObject(SN_Gui) || !SN_Hwnd)
        return
    SN_Collapsed := !SN_Collapsed
    rc := Buffer(16, 0)
    if (DllCall("GetWindowRect", "Ptr", SN_Hwnd, "Ptr", rc.Ptr)) {
        dpiScale := A_ScreenDPI / 96.0
        cw := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
        ch := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
        if (SN_Collapsed)
            SN_LastExpandedH := Max(320, Round(ch / dpiScale))
        newH := Round((SN_Collapsed ? 42 : Max(320, SN_LastExpandedH)) * dpiScale)
        SN_AutoSizing := true
        DllCall("SetWindowPos", "Ptr", SN_Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", cw, "Int", newH, "UInt", 0x0016)
        SN_AutoSizing := false
    }
    PushStickyNoteState()
}

OnStickyNoteWebReady(wv) {
    wv.SetVirtualHostNameToFolderMapping("sn-images.local", GetStickyNoteImagesDir(), 1)
    wv.NavigateToString(GetStickyNoteHtml())
}

OnStickyNoteWebMessage(jsonStr) {
    global SN_Hwnd, SN_WV, SN_Collapsed, SN_LastExpandedH, SN_WebReady, SN_TrashOpen, SN_UserResized, SN_AutoSizing

    action := SN_ExtractRawJsonStr(jsonStr, "action")
    switch action {
        case "ready":
            SN_WebReady := true
            PushStickyNoteState()
        case "dragWindow":
            if (SN_Hwnd) {
                DllCall("ReleaseCapture")
                PostMessage(0x0112, 0xF012, 0, , "ahk_id " . SN_Hwnd)
            }
        case "togglePin":
            ToggleStickyNotePin()
        case "toggleAutoHide":
            ToggleStickyNoteAutoHide()
        case "pickingFile":
            global SN_PickingFile
            SN_PickingFile := JsonGetBool(jsonStr, "active")
        case "toggleView":
            ToggleStickyNoteView()
        case "toggleTrash":
            ToggleStickyNoteTrash()
        case "toggleCollapse":
            ToggleStickyNoteCollapse()
        case "closeWindow":
            HideStickyNote()
        case "saveData":
            enc := SN_ExtractRawJsonStr(jsonStr, "dataEnc")
            dj := (enc != "") ? QT_UrlDecode(enc) : SN_ExtractRawJsonStr(jsonStr, "dataJson")
            dj := Trim(dj, " `t`r`n")
            if (SubStr(dj, 1, 1) = "{")
                SaveStickyNoteDataJson(SN_SanitizeJsonRaw(dj))
        case "closeTrash":
            SN_TrashOpen := false
        case "copyItem":
            txt := SN_ExtractRawJsonStr(jsonStr, "text")
            if (txt != "")
                A_Clipboard := txt
        case "copyImage":
            du := SN_ExtractRawJsonStr(jsonStr, "dataUrl")
            ok := (du != "") ? SN_CopyImageFromDataUrl(du) : false
            if (IsObject(SN_WV))
                try SN_WV.PostWebMessageAsJson('{"type":"copyImageDone","ok":' . (ok ? "true" : "false") . '}')
        case "readImageForCopy":
            fn := SN_ExtractRawJsonStr(jsonStr, "fileName")
            du := (fn != "") ? SN_ReadImageAsDataUrl(fn) : ""
            if (du != "" && IsObject(SN_WV))
                try SN_WV.PostWebMessageAsJson('{"type":"copyImageData","dataUrl":"' . du . '"}')
        case "requestPaste":
            PostWebCtxPaste(SN_WV)
        case "showCtxMenu":
            kind := SN_ExtractRawJsonStr(jsonStr, "kind")
            hasSel := JsonGetBool(jsonStr, "hasSel")
            hasVal := JsonGetBool(jsonStr, "hasVal")
            isPinned := JsonGetBool(jsonStr, "isPinned")
            hasImg := JsonGetBool(jsonStr, "hasImg")
            ShowWebCtxMenu(SN_WV, kind, hasSel, hasVal, true, isPinned, hasImg)
        case "autoHeight":
            ; Giữ nguyên kích thước mặc định/đã nhớ (640x700) của QuickNote
            return
        case "openUrl":
            u := SN_ExtractRawJsonStr(jsonStr, "url")
            if (u != "")
                try Run(u)
        case "saveImage":
            fn := SN_ExtractRawJsonStr(jsonStr, "fileName")
            du := SN_ExtractRawJsonStr(jsonStr, "dataUrl")
            if (fn != "" && du != "")
                SN_SaveImageFromDataUrl(fn, du)
        case "gcImages":
            keep := SN_ExtractRawJsonStr(jsonStr, "keep")
            SN_GcStickyNoteImages(keep)
    }
}

PushStickyNoteState() {
    global SN_WV, SN_WebReady, SN_ViewMode, SN_TrashOpen, SN_Pinned, SN_AutoHide, SN_Collapsed
    if (!SN_WebReady || !IsObject(SN_WV))
        return
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    dataJson := LoadStickyNoteDataJson()
    payload := '{"type":"state"'
        . ',"dark":' . (isDark ? "true" : "false")
        . ',"title":"' . EscapeJsonStr(L("SN_ShortTitle")) . '"'
        . ',"pinned":' . (SN_Pinned ? "true" : "false")
        . ',"autoHide":' . (SN_AutoHide ? "true" : "false")
        . ',"collapsed":' . (SN_Collapsed ? "true" : "false")
        . ',"viewMode":"' . EscapeJsonStr(SN_ViewMode) . '"'
        . ',"trashMode":' . (SN_TrashOpen ? "true" : "false")
        . ',"addTip":"' . EscapeJsonStr(L("SN_AddTip")) . '"'
        . ',"searchTip":"' . EscapeJsonStr(L("SN_SearchTip")) . '"'
        . ',"pinTip":"' . EscapeJsonStr(L("SN_PinTip")) . '"'
        . ',"autoHideTip":"' . EscapeJsonStr(L("SN_AutoHideTip")) . '"'
        . ',"viewTip":"' . EscapeJsonStr(L("SN_ViewTip")) . '"'
        . ',"trashTip":"' . EscapeJsonStr(L("SN_TrashTip")) . '"'
        . ',"collapseTip":"' . EscapeJsonStr(L("SN_CollapseTip")) . '"'
        . ',"closeTip":"' . EscapeJsonStr(L("SN_CloseTip")) . '"'
        . ',"placeholder":"' . EscapeJsonStr(L("SN_Placeholder")) . '"'
        . ',"searchPlaceholder":"' . EscapeJsonStr(L("SN_SearchPlaceholder")) . '"'
        . ',"cardCopy":"' . EscapeJsonStr(L("SN_CardCopy")) . '"'
        . ',"cardDelete":"' . EscapeJsonStr(L("SN_CardDelete")) . '"'
        . ',"cardPin":"' . EscapeJsonStr(L("SN_CardPin")) . '"'
        . ',"cardUnpin":"' . EscapeJsonStr(L("SN_CardUnpin")) . '"'
        . ',"ctxCut":"' . EscapeJsonStr(L("SN_CtxCut")) . '"'
        . ',"ctxCopy":"' . EscapeJsonStr(L("SN_CtxCopy")) . '"'
        . ',"ctxPaste":"' . EscapeJsonStr(L("SN_CtxPaste")) . '"'
        . ',"ctxSelectAll":"' . EscapeJsonStr(L("SN_CtxSelectAll")) . '"'
        . ',"ctxEdit":"' . EscapeJsonStr(L("SN_CtxEdit")) . '"'
        . ',"deletedToast":"' . EscapeJsonStr(L("SN_DeletedToast")) . '"'
        . ',"undoLabel":"' . EscapeJsonStr(L("SN_Undo")) . '"'
        . ',"emptySearch":"' . EscapeJsonStr(L("SN_EmptySearch")) . '"'
        . ',"trashTitle":"' . EscapeJsonStr(L("SN_TrashTitle")) . '"'
        . ',"trashEmpty":"' . EscapeJsonStr(L("SN_TrashEmpty")) . '"'
        . ',"trashRestore":"' . EscapeJsonStr(L("SN_TrashRestore")) . '"'
        . ',"trashDeletePerm":"' . EscapeJsonStr(L("SN_TrashDeletePerm")) . '"'
        . ',"trashClearAll":"' . EscapeJsonStr(L("SN_TrashClearAll")) . '"'
        . ',"trashBack":"' . EscapeJsonStr(L("SN_TrashBack")) . '"'
        . ',"addImageTip":"' . EscapeJsonStr(L("SN_AddImageTip")) . '"'
        . ',"copyImgTip":"' . EscapeJsonStr(L("SN_CtxCopyImg")) . '"'
        . ',"ctxInsertImg":"' . EscapeJsonStr(L("SN_CtxInsertImg")) . '"'
        . ',"data":' . dataJson
        . '}'
    try SN_WV.PostWebMessageAsJson(payload)
}

OnStickyNoteSize(guiObj, minMax, width, height) {
    global SN_BodyHost, SN_WV, SN_LastWidth, SN_LastExpandedH, SN_Collapsed, SN_AutoSizing, SN_UserResized
    if (minMax = -1)
        return
    if (!SN_AutoSizing && !SN_Collapsed)
        SN_UserResized := true
    if (width >= 420)
        SN_LastWidth := width
    if (!SN_Collapsed && height >= 320)
        SN_LastExpandedH := height
    if (IsObject(SN_BodyHost)) {
        SN_BodyHost.Move(3, 3, Max(1, width - 6), Max(1, height - 6))
        if (IsObject(SN_WV))
            SN_WV.Resize()
    }
}

CheckStickyNoteFocus() {
    global SN_IsVisible, SN_Hwnd, SN_Pinned, SN_AutoHide, QT_CtxMenuOpen, SN_PickingFile
    if (!SN_IsVisible || !SN_Hwnd || !SN_AutoHide) {
        SetTimer(CheckStickyNoteFocus, 0)
        return
    }
    if (SN_Pinned || QT_CtxMenuOpen || SN_PickingFile)
        return
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg != SN_Hwnd && !DllCall("IsChild", "Ptr", SN_Hwnd, "Ptr", fg))
        HideStickyNote()
}

HideStickyNote(*) {
    global SN_Gui, SN_WV, SN_IsVisible
    SetTimer(CheckStickyNoteFocus, 0)
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    if (IsObject(SN_WV))
        SN_WV.SetVisible(false)
    if (IsObject(SN_Gui))
        SN_Gui.Hide()
    SN_IsVisible := false
}

GetStickyNoteHtml() {
    return '
(
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<style>
:root {
  --bg: #ffffff;
  --hdr-bg: #f1f5f9;
  --menu-bg: #ffffff;
  --composer-bg: #f8fafc;
  --border: #e2e8f0;
  --text: #0f172a;
  --muted: #64748b;
  --accent: #2563eb;
  --accent-bg: rgba(37, 99, 235, 0.12);
  --hover: rgba(15, 23, 42, 0.08);
  --danger: #dc2626;
  --danger-bg: rgba(239, 68, 68, 0.12);
  --scroll: rgba(100, 116, 139, 0.35);
}
[data-theme="dark"] {
  --bg: #1e2028;
  --hdr-bg: #252832;
  --menu-bg: #262934;
  --composer-bg: #252834;
  --border: #333846;
  --text: #f1f5f9;
  --muted: #94a3b8;
  --accent: #38bdf8;
  --accent-bg: rgba(56, 189, 248, 0.16);
  --hover: rgba(255, 255, 255, 0.09);
  --danger: #f87171;
  --danger-bg: rgba(248, 113, 113, 0.16);
  --scroll: rgba(148, 163, 184, 0.35);
}
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
  height: 100%;
  background: var(--bg);
  color: var(--text);
  font-family: "Segoe UI", system-ui, sans-serif;
  overflow: hidden;
}
.app {
  height: 100%;
  display: flex;
  flex-direction: column;
  position: relative;
}
.sn-header {
  height: 36px;
  background: var(--hdr-bg);
  border-bottom: 1px solid var(--border);
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 0 6px 0 11px;
  flex-shrink: 0;
  cursor: move;
  user-select: none;
}
.sn-title {
  font-size: 12.5px;
  font-weight: 600;
  color: var(--text);
  white-space: nowrap;
  flex-shrink: 0;
}
.sn-hdr-actions {
  display: flex;
  align-items: center;
  gap: 1px;
  flex-shrink: 0;
}
.sn-hdr-btn {
  width: 24px;
  height: 24px;
  border: none;
  border-radius: 6px;
  background: transparent;
  color: var(--muted);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: background-color 0.12s ease, color 0.12s ease;
}
.sn-hdr-btn:hover { background: var(--hover); color: var(--text); }
.sn-hdr-btn.active { background: var(--accent-bg); color: var(--accent); }
.sn-hdr-btn.danger-active { background: var(--danger-bg); color: var(--danger); }
.sn-hdr-btn.close:hover { background: var(--danger-bg); color: var(--danger); }
.sn-hdr-btn svg { width: 14px; height: 14px; }
.sn-hdr-menu {
  position: fixed;
  top: 38px;
  right: 8px;
  min-width: 205px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  box-shadow: var(--shadow);
  padding: 4px;
  display: none;
  flex-direction: column;
  gap: 1px;
  z-index: 120;
}
.sn-hdr-menu.open { display: flex; }
.sn-hdr-menu-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  padding: 6px 8px;
  border-radius: 6px;
  cursor: pointer;
  display: flex;
  align-items: center;
  gap: 8px;
  text-align: left;
  width: 100%;
}
.sn-hdr-menu-item:hover { background: var(--hover); }
.sn-hdr-menu-item.active { color: var(--accent); font-weight: 500; }
.sn-hdr-menu-item.danger-active { color: var(--danger); font-weight: 500; }
.sn-hdr-menu-item svg { width: 14px; height: 14px; flex-shrink: 0; }
.sn-hdr-menu-lbl { flex: 1; white-space: nowrap; }
.sn-hdr-menu-chk {
  font-size: 11px;
  font-weight: 700;
  color: var(--accent);
  opacity: 0;
}
.sn-hdr-menu-item.checked .sn-hdr-menu-chk { opacity: 1; }
.sn-main {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  padding: 8px 10px 10px 10px;
  gap: 7px;
  position: relative;
}
.app.collapsed .sn-main { display: none; }
.app.collapsed .sn-header { border-bottom: none; }
.search-bar {
  display: none;
  align-items: center;
  gap: 6px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  padding: 4px 8px;
  flex-shrink: 0;
}
.search-bar.open { display: flex; }
.search-bar svg { width: 13px; height: 13px; color: var(--muted); flex-shrink: 0; }
.search-input {
  flex: 1;
  border: none;
  outline: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
}
.search-input::placeholder { color: var(--muted); opacity: 0.75; }
.search-clear {
  border: none;
  background: transparent;
  color: var(--muted);
  cursor: pointer;
  font-size: 13px;
  line-height: 1;
  padding: 2px 4px;
  border-radius: 4px;
}
.search-clear:hover { background: var(--hover); color: var(--text); }

.composer {
  display: none;
  flex-direction: column;
  gap: 6px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 7px 8px 6px 10px;
  flex-shrink: 0;
  transition: border-color 0.15s ease;
}
.composer.open { display: flex; }
.composer:focus-within { border-color: var(--accent); }
.composer-input {
  width: 100%;
  min-height: 22px;
  max-height: 150px;
  overflow-y: auto;
  border: none;
  outline: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.45;
  word-break: break-word;
}
.composer-input:empty::before {
  content: attr(data-placeholder);
  color: var(--muted);
  opacity: 0.72;
  pointer-events: none;
}
.composer-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 6px;
  border-top: 1px solid var(--border);
  padding-top: 5px;
}
.fmt-bar {
  display: flex;
  align-items: center;
  gap: 2px;
  flex-wrap: wrap;
}
.fmt-btn {
  min-width: 22px;
  height: 22px;
  padding: 0 5px;
  border: none;
  border-radius: 5px;
  background: transparent;
  color: var(--muted);
  font-family: inherit;
  font-size: 11.5px;
  line-height: 1;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: background-color 0.12s ease, color 0.12s ease;
}
.fmt-btn:hover { background: var(--hover); color: var(--text); }
.fmt-btn.active { background: var(--accent-bg); color: var(--accent); }
.fmt-btn svg { width: 13px; height: 13px; }
.trash-bar {
  display: none;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 6px 10px;
  flex-shrink: 0;
  font-size: 12px;
  font-weight: 600;
}
.trash-bar.open { display: flex; }
.trash-bar-actions { display: flex; align-items: center; gap: 6px; }
.trash-pill-btn {
  border: none;
  background: var(--hover);
  color: var(--text);
  font-family: inherit;
  font-size: 11px;
  font-weight: 600;
  padding: 4px 8px;
  border-radius: 6px;
  cursor: pointer;
}
.trash-pill-btn:hover { opacity: 0.85; }
.trash-pill-btn.danger { background: var(--danger-bg); color: var(--danger); }
.trash-card-actions {
  display: flex;
  gap: 6px;
  margin-top: 7px;
}
.trash-card-btn {
  border: none;
  background: var(--accent-bg);
  color: var(--accent);
  font-family: inherit;
  font-size: 11px;
  font-weight: 600;
  padding: 3px 8px;
  border-radius: 5px;
  cursor: pointer;
}
.trash-card-btn.danger { background: var(--danger-bg); color: var(--danger); }
.trash-card-btn:hover { opacity: 0.86; }
.composer-input::placeholder { color: var(--muted); opacity: 0.72; }
.composer-add-btn {
  width: 24px;
  height: 24px;
  border: none;
  border-radius: 6px;
  background: var(--accent-bg);
  color: var(--accent);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  flex-shrink: 0;
  transition: opacity 0.12s ease, transform 0.1s ease;
}
.composer-add-btn:hover { opacity: 0.9; }
.composer-add-btn:active { transform: scale(0.94); }
.composer-add-btn svg { width: 14px; height: 14px; }

.notes-scroll {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding-right: 2px;
}
.notes-scroll::-webkit-scrollbar { width: 5px; }
.notes-scroll::-webkit-scrollbar-track { background: transparent; }
.notes-scroll::-webkit-scrollbar-thumb { background: var(--scroll); border-radius: 999px; }

.notes-wrap.list {
  display: flex;
  flex-direction: column;
  gap: 7px;
}
.notes-wrap.card {
  display: flex;
  align-items: flex-start;
  gap: 8px;
}
.masonry-col {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.note-card {
  position: relative;
  border-radius: 9px;
  padding: 8px 28px 8px 10px;
  border: 1px solid var(--border);
  flex-shrink: 0;
  min-height: 36px;
  cursor: text;
}
.notes-wrap.card .note-card {
  min-height: 40px;
}
mark.search-hl {
  background: rgba(250, 204, 21, 0.48);
  color: inherit;
  border-radius: 3px;
  padding: 0 1px;
}
[data-theme="dark"] mark.search-hl {
  background: rgba(250, 204, 21, 0.30);
}
.sn-ctx-menu {
  position: fixed;
  min-width: 162px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  box-shadow: 0 8px 22px rgba(0, 0, 0, 0.22);
  padding: 5px;
  z-index: 95;
  display: none;
  flex-direction: column;
  gap: 2px;
}
.sn-ctx-menu.open { display: flex; }
.sn-ctx-fmt {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 3px;
  padding: 2px 2px 4px 2px;
}
.sn-ctx-fmt .fmt-btn {
  flex: 1;
  height: 26px;
}
.sn-ctx-sep {
  height: 1px;
  background: var(--border);
  margin: 2px 3px;
}
.sn-ctx-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  padding: 6px 8px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  cursor: pointer;
  text-align: left;
}
.sn-ctx-item:hover:not(:disabled) { background: var(--hover); }
.sn-ctx-item:disabled { opacity: 0.42; cursor: default; }
.sn-ctx-k { font-size: 10.5px; color: var(--muted); }
.note-card.c0 { background: rgba(59, 130, 246, 0.08); border-color: rgba(59, 130, 246, 0.20); }
.note-card.c1 { background: rgba(16, 185, 129, 0.08); border-color: rgba(16, 185, 129, 0.20); }
.note-card.c2 { background: rgba(245, 158, 11, 0.08); border-color: rgba(245, 158, 11, 0.20); }
.note-card.c3 { background: rgba(168, 85, 247, 0.08); border-color: rgba(168, 85, 247, 0.20); }
[data-theme="dark"] .note-card.c0 { background: rgba(56, 189, 248, 0.11); border-color: rgba(56, 189, 248, 0.22); }
[data-theme="dark"] .note-card.c1 { background: rgba(52, 211, 153, 0.11); border-color: rgba(52, 211, 153, 0.22); }
[data-theme="dark"] .note-card.c2 { background: rgba(251, 191, 36, 0.11); border-color: rgba(251, 191, 36, 0.22); }
[data-theme="dark"] .note-card.c3 { background: rgba(192, 132, 252, 0.11); border-color: rgba(192, 132, 252, 0.22); }

.note-view {
  font-size: 12px;
  line-height: 1.48;
  word-break: break-word;
  white-space: pre-wrap;
}
.note-line {
  min-height: 17px;
}
.note-check-row {
  display: flex;
  align-items: flex-start;
  gap: 6px;
}
.note-check {
  margin-top: 3px;
  width: 13px;
  height: 13px;
  accent-color: var(--accent);
  cursor: pointer;
  flex-shrink: 0;
}
.note-check-text.done {
  text-decoration: line-through;
  opacity: 0.55;
}
.note-link {
  color: var(--accent);
  text-decoration: underline;
  cursor: pointer;
}
.note-link:hover { opacity: 0.82; }

.note-view ul, .note-view ol,
.note-editor ul, .note-editor ol,
.composer-input ul, .composer-input ol {
  margin: 2px 0;
  padding-left: 18px;
}
.note-view li, .note-editor li, .composer-input li {
  margin: 1px 0;
}
.note-editor {
  width: 100%;
  min-height: 22px;
  border: none;
  outline: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.48;
  word-break: break-word;
}
.note-card-fmt {
  margin-top: 6px;
  padding-top: 5px;
  border-top: 1px solid var(--border);
}

.note-card.pinned {
  padding-right: 46px;
}
.note-pin-badge {
  position: absolute;
  top: 7px;
  right: 28px;
  width: 16px;
  height: 16px;
  color: var(--accent);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  opacity: 0.88;
  pointer-events: none;
}
.note-pin-badge svg { width: 12px; height: 12px; }
.card-more-btn {
  position: absolute;
  top: 5px;
  right: 5px;
  width: 22px;
  height: 22px;
  border: none;
  border-radius: 6px;
  background: transparent;
  color: var(--muted);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  opacity: 0.55;
  transition: opacity 0.12s ease, background-color 0.12s ease, color 0.12s ease;
}
.note-card:hover .card-more-btn,
.card-more-btn.open { opacity: 1; }
.card-more-btn:hover,
.card-more-btn.open { background: var(--hover); color: var(--text); }
.card-more-btn svg { width: 14px; height: 14px; }

.card-menu {
  position: absolute;
  top: 28px;
  right: 6px;
  min-width: 120px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  box-shadow: 0 8px 20px rgba(0, 0, 0, 0.18);
  padding: 4px;
  z-index: 50;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.card-menu-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  padding: 6px 8px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  gap: 7px;
  cursor: pointer;
  text-align: left;
}
.card-menu-item:hover { background: var(--hover); }
.card-menu-item.danger { color: var(--danger); }
.card-menu-item.danger:hover { background: var(--danger-bg); }
.card-menu-item svg { width: 13px; height: 13px; flex-shrink: 0; }

.empty-state {
  text-align: center;
  color: var(--muted);
  font-size: 12px;
  padding: 18px 8px;
  opacity: 0.75;
}

.undo-toast {
  position: absolute;
  left: 12px;
  right: 12px;
  bottom: 10px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  padding: 7px 10px;
  display: none;
  align-items: center;
  justify-content: space-between;
  font-size: 12px;
  box-shadow: 0 8px 20px rgba(0, 0, 0, 0.20);
  z-index: 60;
}
.undo-toast.show { display: flex; }
.undo-btn {
  border: none;
  background: var(--accent-bg);
  color: var(--accent);
  font-family: inherit;
  font-size: 11.5px;
  font-weight: 600;
  padding: 3px 9px;
  border-radius: 6px;
  cursor: pointer;
}
.undo-btn:hover { opacity: 0.88; }
.composer-thumbs, .note-thumbs {
  display: flex;
  flex-direction: column;
  gap: 2px;
  overflow: hidden;
}
.composer-thumbs {
  margin: -7px -8px 2px -10px;
  border-radius: 8px 8px 0 0;
}
.note-thumbs {
  margin: -8px -28px 8px -10px;
  border-radius: 8px 8px 0 0;
}
.note-card.is-trash .note-thumbs {
  margin-right: -10px;
}
.note-card.img-only .note-thumbs {
  margin-bottom: -8px;
  border-radius: 8px;
}
.note-view:empty { display: none; }
.composer-thumbs:empty, .note-thumbs:empty { display: none; }
.keep-row {
  display: grid;
  gap: 2px;
  width: 100%;
}
.keep-row.cols-1 { grid-template-columns: 1fr; }
.keep-row.cols-2 { grid-template-columns: repeat(2, 1fr); }
.keep-row.cols-3 { grid-template-columns: repeat(3, 1fr); }
.keep-row.cols-4 { grid-template-columns: repeat(4, 1fr); }
.keep-row.cols-5 { grid-template-columns: repeat(5, 1fr); }
.keep-row.cols-6 { grid-template-columns: repeat(6, 1fr); }
.thumb-item {
  position: relative;
  overflow: hidden;
  background: rgba(128,128,128,0.10);
  cursor: zoom-in;
  width: 100%;
}
.note-thumbs .keep-row.cols-1 .thumb-item {
  height: auto;
  max-height: 280px;
}
.note-thumbs .keep-row.cols-1 .thumb-item img {
  height: auto;
  max-height: 280px;
  object-fit: contain;
}
.note-thumbs .keep-row:not(.cols-1) .thumb-item {
  aspect-ratio: 4 / 3;
  max-height: 210px;
}
.note-thumbs .keep-row.cols-4 .thumb-item,
.note-thumbs .keep-row.cols-5 .thumb-item,
.note-thumbs .keep-row.cols-6 .thumb-item {
  aspect-ratio: 1 / 1;
  max-height: 170px;
}
.composer-thumbs .keep-row.cols-1 .thumb-item { height: 120px; }
.composer-thumbs .keep-row.cols-2 .thumb-item { height: 88px; }
.composer-thumbs .keep-row.cols-3 .thumb-item { height: 70px; }
.composer-thumbs .keep-row.cols-4 .thumb-item,
.composer-thumbs .keep-row.cols-5 .thumb-item,
.composer-thumbs .keep-row.cols-6 .thumb-item { height: 64px; }
.thumb-item img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: center 22%;
  transition: transform 0.16s ease;
}
.thumb-item:hover img { transform: scale(1.02); }
.note-card.has-images .card-more-btn {
  z-index: 3;
  background: rgba(0,0,0,0.34);
  color: #fff;
  backdrop-filter: blur(4px);
}
.note-card.has-images .card-more-btn:hover,
.note-card.has-images .card-more-btn.open {
  background: rgba(0,0,0,0.56);
  color: #fff;
}
.note-card.has-images .note-pin-badge {
  z-index: 3;
  background: rgba(0,0,0,0.34);
  color: #fff;
  border-radius: 50%;
}
.thumb-del {
  position: absolute;
  top: 4px;
  right: 4px;
  width: 20px;
  height: 20px;
  border-radius: 50%;
  border: none;
  background: rgba(0,0,0,0.68);
  color: #fff;
  font-size: 13px;
  line-height: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  padding: 0;
  z-index: 2;
}
.thumb-del:hover { background: #ef4444; }
.composer-tools {
  display: flex;
  align-items: center;
  gap: 4px;
}
.composer-img-btn {
  width: 24px;
  height: 24px;
  border: none;
  background: transparent;
  color: var(--muted);
  border-radius: 5px;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 0;
}
.composer-img-btn:hover {
  background: var(--hover);
  color: var(--text);
}
.composer-img-btn svg { width: 14px; height: 14px; }
.sn-lightbox {
  position: fixed;
  inset: 0;
  z-index: 200;
  background: rgba(0,0,0,0.82);
  display: none;
  align-items: center;
  justify-content: center;
  padding: 18px;
}
.sn-lightbox.open { display: flex; }
.sn-lightbox img {
  max-width: 100%;
  max-height: 100%;
  border-radius: 8px;
  box-shadow: 0 12px 36px rgba(0,0,0,0.45);
  object-fit: contain;
}
.sn-lightbox-actions {
  position: absolute;
  top: 10px;
  right: 12px;
  display: flex;
  align-items: center;
  gap: 6px;
}
.sn-lightbox-btn {
  width: 28px;
  height: 28px;
  border-radius: 50%;
  border: none;
  background: rgba(255,255,255,0.16);
  color: #fff;
  font-size: 18px;
  line-height: 1;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 0;
  transition: background 0.14s ease, color 0.14s ease;
}
.sn-lightbox-btn:hover { background: rgba(255,255,255,0.28); }
.sn-lightbox-btn svg { width: 14px; height: 14px; }
.sn-lightbox-btn.copied {
  background: rgba(34, 197, 94, 0.85);
  color: #fff;
}
</style>
</head>
<body>
<div class="app" id="appRoot">
  <div class="sn-header" id="snHeader">
    <span class="sn-title" id="snTitle">Notes</span>
    <div class="sn-hdr-actions">
      <button type="button" class="sn-hdr-btn" id="hdrAddBtn" title="New note">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrSearchBtn" title="Search">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrPinBtn" title="Pin">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 17v5"/><path d="M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrViewBtn" title="View">
        <svg id="hdrViewIcon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn" id="hdrMoreBtn" title="More">
        <svg viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="1.8"/><circle cx="12" cy="12" r="1.8"/><circle cx="19" cy="12" r="1.8"/></svg>
      </button>
      <button type="button" class="sn-hdr-btn close" id="hdrCloseBtn" title="Close">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>
      </button>
    </div>
  </div>
  <div class="sn-hdr-menu" id="hdrMoreMenu">
    <button type="button" class="sn-hdr-menu-item" id="menuTrashBtn">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6"/><path d="M14 11v6"/></svg>
      <span class="sn-hdr-menu-lbl" id="menuTrashLbl">Trash</span>
    </button>
    <button type="button" class="sn-hdr-menu-item" id="menuAutoHideBtn">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94"/><path d="M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19"/><line x1="1" y1="1" x2="23" y2="23"/></svg>
      <span class="sn-hdr-menu-lbl" id="menuAutoHideLbl">Auto-hide</span>
      <span class="sn-hdr-menu-chk">&#10003;</span>
    </button>
    <button type="button" class="sn-hdr-menu-item" id="menuCollapseBtn">
      <svg id="menuCollapseIcon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><polyline points="18 15 12 9 6 15"/></svg>
      <span class="sn-hdr-menu-lbl" id="menuCollapseLbl">Collapse / Expand</span>
    </button>
  </div>
  <div class="sn-main" id="snMain">
    <div class="trash-bar" id="trashBar">
      <span id="trashTitle">Trash</span>
      <div class="trash-bar-actions">
        <button type="button" class="trash-pill-btn danger" id="btnTrashClear">Empty</button>
        <button type="button" class="trash-pill-btn" id="btnTrashBack">Back</button>
      </div>
    </div>
    <div class="search-bar" id="searchBar">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>
      <input type="text" class="search-input" id="searchInput" />
      <button type="button" class="search-clear" id="searchClear">&times;</button>
    </div>
    <div class="composer" id="composerBox">
      <div class="composer-thumbs" id="composerThumbs"></div>
      <div class="composer-input" id="composerInput" contenteditable="true" spellcheck="false" data-placeholder=""></div>
      <div class="composer-footer">
        <div class="composer-tools">
          <div class="fmt-bar" id="composerFmtBar">
            <button type="button" class="fmt-btn" data-cmd="bold" title="Bold (Ctrl+B)"><b>B</b></button>
            <button type="button" class="fmt-btn" data-cmd="italic" title="Italic (Ctrl+I)"><i>I</i></button>
            <button type="button" class="fmt-btn" data-cmd="underline" title="Underline (Ctrl+U)"><u>U</u></button>
            <button type="button" class="fmt-btn" data-cmd="insertUnorderedList" title="List (Ctrl+Shift+L)"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="9" y1="6" x2="20" y2="6"/><line x1="9" y1="12" x2="20" y2="12"/><line x1="9" y1="18" x2="20" y2="18"/><circle cx="4" cy="6" r="1.2" fill="currentColor"/><circle cx="4" cy="12" r="1.2" fill="currentColor"/><circle cx="4" cy="18" r="1.2" fill="currentColor"/></svg></button>
            <button type="button" class="fmt-btn" data-cmd="insertCheckbox" title="Checkbox"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="3"/><polyline points="8 12 11 15 16 9"/></svg></button>
          </div>
          <button type="button" class="composer-img-btn" id="composerImgBtn" title="Add image">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/><polyline points="21 15 16 10 5 21"/></svg>
          </button>
          <input type="file" id="composerImgInput" accept="image/*" multiple hidden />
        </div>
        <button type="button" class="composer-add-btn" id="composerAddBtn" title="Enter">
          <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>
        </button>
      </div>
    </div>
    <div class="notes-scroll" id="notesScroll">
      <div class="notes-wrap list" id="notesWrap"></div>
    </div>
    <div class="undo-toast" id="undoToast">
      <span id="undoMsg">Note deleted</span>
      <button type="button" class="undo-btn" id="undoBtn">Undo</button>
    </div>
    <div class="sn-ctx-menu" id="snCtxMenu">
      <div class="sn-ctx-fmt" id="snCtxFmt">
        <button type="button" class="fmt-btn" data-cmd="bold" title="Bold (Ctrl+B)"><b>B</b></button>
        <button type="button" class="fmt-btn" data-cmd="italic" title="Italic (Ctrl+I)"><i>I</i></button>
        <button type="button" class="fmt-btn" data-cmd="underline" title="Underline (Ctrl+U)"><u>U</u></button>
        <button type="button" class="fmt-btn" data-cmd="insertUnorderedList" title="List (Ctrl+Shift+L)"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="9" y1="6" x2="20" y2="6"/><line x1="9" y1="12" x2="20" y2="12"/><line x1="9" y1="18" x2="20" y2="18"/><circle cx="4" cy="6" r="1.2" fill="currentColor"/><circle cx="4" cy="12" r="1.2" fill="currentColor"/><circle cx="4" cy="18" r="1.2" fill="currentColor"/></svg></button>
        <button type="button" class="fmt-btn" data-cmd="insertCheckbox" title="Checkbox"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="3"/><polyline points="8 12 11 15 16 9"/></svg></button>
        <button type="button" class="fmt-btn" id="ctxFmtImgBtn" title="Add image"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/><polyline points="21 15 16 10 5 21"/></svg></button>
      </div>
      <div class="sn-ctx-sep"></div>
      <button type="button" class="sn-ctx-item" id="ctxCutBtn"><span id="ctxCutLbl">Cut</span><span class="sn-ctx-k">Ctrl+X</span></button>
      <button type="button" class="sn-ctx-item" id="ctxCopyBtn"><span id="ctxCopyLbl">Copy</span><span class="sn-ctx-k">Ctrl+C</span></button>
      <button type="button" class="sn-ctx-item" id="ctxPasteBtn"><span id="ctxPasteLbl">Paste</span><span class="sn-ctx-k">Ctrl+V</span></button>
      <div class="sn-ctx-sep"></div>
      <button type="button" class="sn-ctx-item" id="ctxSelAllBtn"><span id="ctxSelAllLbl">Select all</span><span class="sn-ctx-k">Ctrl+A</span></button>
    </div>
    <div class="sn-lightbox" id="snLightbox">
      <div class="sn-lightbox-actions">
        <button type="button" class="sn-lightbox-btn" id="snLightboxCopyBtn" title="Copy image"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg></button>
        <button type="button" class="sn-lightbox-btn" id="snLightboxClose">&times;</button>
      </div>
      <img id="snLightboxImg" alt="" />
    </div>
  </div>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const appRoot = document.getElementById("appRoot");
const snHeader = document.getElementById("snHeader");
const snTitle = document.getElementById("snTitle");
const snMain = document.getElementById("snMain");
const hdrAddBtn = document.getElementById("hdrAddBtn");
const hdrSearchBtn = document.getElementById("hdrSearchBtn");
const hdrPinBtn = document.getElementById("hdrPinBtn");
const hdrViewBtn = document.getElementById("hdrViewBtn");
const hdrViewIcon = document.getElementById("hdrViewIcon");
const hdrMoreBtn = document.getElementById("hdrMoreBtn");
const hdrCloseBtn = document.getElementById("hdrCloseBtn");
const hdrMoreMenu = document.getElementById("hdrMoreMenu");
const menuTrashBtn = document.getElementById("menuTrashBtn");
const menuTrashLbl = document.getElementById("menuTrashLbl");
const menuAutoHideBtn = document.getElementById("menuAutoHideBtn");
const menuAutoHideLbl = document.getElementById("menuAutoHideLbl");
const menuCollapseBtn = document.getElementById("menuCollapseBtn");
const menuCollapseIcon = document.getElementById("menuCollapseIcon");
const menuCollapseLbl = document.getElementById("menuCollapseLbl");
const trashBar = document.getElementById("trashBar");
const trashTitle = document.getElementById("trashTitle");
const btnTrashClear = document.getElementById("btnTrashClear");
const btnTrashBack = document.getElementById("btnTrashBack");
const searchBar = document.getElementById("searchBar");
const searchInput = document.getElementById("searchInput");
const searchClear = document.getElementById("searchClear");
const composerBox = document.getElementById("composerBox");
const composerInput = document.getElementById("composerInput");
const composerThumbs = document.getElementById("composerThumbs");
const composerImgBtn = document.getElementById("composerImgBtn");
const composerImgInput = document.getElementById("composerImgInput");
const composerAddBtn = document.getElementById("composerAddBtn");
const snLightbox = document.getElementById("snLightbox");
const snLightboxImg = document.getElementById("snLightboxImg");
const snLightboxCopyBtn = document.getElementById("snLightboxCopyBtn");
const snLightboxClose = document.getElementById("snLightboxClose");

const pendingImgUrls = Object.create(null);
let composerImages = [];
let pickingImageForEdit = false;
let activeImageAddCb = null;
let activeImageEditor = null;
let pendingCtxImg = null;
let lightboxCopyTimer = 0;
const COPY_ICON_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>';
const CHECK_ICON_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>';

function getNoteImgSrc(fileName) {
  return pendingImgUrls[fileName] || ("https://sn-images.local/" + encodeURIComponent(fileName));
}
function hasNoteContent(n) {
  return !!n && (((n.text || "").trim() !== "") || (Array.isArray(n.images) && n.images.length > 0));
}
function copyImageElementToClipboard(imgEl) {
  if (!imgEl || !imgEl.naturalWidth) return false;
  try {
    const canvas = document.createElement("canvas");
    canvas.width = imgEl.naturalWidth;
    canvas.height = imgEl.naturalHeight;
    canvas.getContext("2d").drawImage(imgEl, 0, 0);
    const dataUrl = canvas.toDataURL("image/png");
    post({ action: "copyImage", dataUrl });
    return true;
  } catch {
    const fn = imgEl.dataset?.fn || "";
    if (fn) {
      post({ action: "readImageForCopy", fileName: fn });
      return true;
    }
    return false;
  }
}
function flashLightboxCopyOk() {
  snLightboxCopyBtn.classList.add("copied");
  snLightboxCopyBtn.innerHTML = CHECK_ICON_SVG;
  clearTimeout(lightboxCopyTimer);
  lightboxCopyTimer = setTimeout(() => {
    snLightboxCopyBtn.classList.remove("copied");
    snLightboxCopyBtn.innerHTML = COPY_ICON_SVG;
  }, 1200);
}
function copyLightboxImage() {
  copyImageElementToClipboard(snLightboxImg);
}
function openLightbox(src, fn) {
  if (!src) return;
  snLightboxCopyBtn.classList.remove("copied");
  snLightboxCopyBtn.innerHTML = COPY_ICON_SVG;
  snLightboxImg.dataset.fn = fn || "";
  snLightboxImg.src = src;
  snLightbox.classList.add("open");
}
function closeLightbox() {
  snLightbox.classList.remove("open");
  snLightboxImg.src = "";
}
snLightboxCopyBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  copyLightboxImage();
});
snLightboxClose.addEventListener("click", (e) => {
  e.stopPropagation();
  closeLightbox();
});
snLightbox.addEventListener("click", (e) => {
  if (e.target === snLightbox) closeLightbox();
});

async function compressAndSaveImage(fileOrBlob) {
  if (!fileOrBlob) return null;
  let bmp = null;
  try {
    bmp = await createImageBitmap(fileOrBlob);
  } catch {
    return null;
  }
  const maxDim = 1280;
  let w = bmp.width, h = bmp.height;
  if (w > maxDim || h > maxDim) {
    const scale = Math.min(maxDim / w, maxDim / h);
    w = Math.max(1, Math.round(w * scale));
    h = Math.max(1, Math.round(h * scale));
  }
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext("2d");
  ctx.drawImage(bmp, 0, 0, w, h);
  if (bmp.close) bmp.close();

  let dataUrl = "";
  let ext = "webp";
  try {
    dataUrl = canvas.toDataURL("image/webp", 0.82);
    if (!dataUrl.startsWith("data:image/webp")) {
      dataUrl = canvas.toDataURL("image/png");
      ext = "png";
    }
  } catch {
    return null;
  }
  const fileName = "img_" + Date.now() + "_" + Math.random().toString(36).slice(2, 6) + "." + ext;
  pendingImgUrls[fileName] = dataUrl;
  post({ action: "saveImage", fileName, dataUrl });
  return fileName;
}

function getEffectiveMaxCols() {
  if (!trashMode && viewMode === "card") return 3;
  const w = notesWrap.clientWidth || window.innerWidth || 420;
  return Math.max(3, Math.min(6, Math.floor(w / 145)));
}
function getKeepRowSizes(count, maxPerRow = 3) {
  if (count <= 0) return [];
  if (count <= maxPerRow) return [count];
  if (maxPerRow <= 3) {
    if (count === 4) return [2, 2];
    if (count === 5) return [2, 3];
  }
  const rows = [];
  let rem = count;
  while (rem > 0) {
    if (maxPerRow <= 3 && rem === 4) { rows.push(2, 2); break; }
    if (maxPerRow <= 3 && rem === 5) { rows.push(2, 3); break; }
    const take = Math.min(maxPerRow, rem);
    rows.push(take);
    rem -= take;
  }
  return rows;
}
function renderThumbs(container, images, editable, onRemove, maxPerRow) {
  container.innerHTML = "";
  if (!Array.isArray(images) || images.length === 0) return;
  const colsLimit = maxPerRow || getEffectiveMaxCols();
  const rowSizes = getKeepRowSizes(images.length, colsLimit);
  let cursor = 0;
  rowSizes.forEach(cols => {
    const row = document.createElement("div");
    row.className = "keep-row cols-" + cols;
    for (let c = 0; c < cols && cursor < images.length; c++, cursor++) {
      const idx = cursor;
      const fn = images[idx];
      const item = document.createElement("div");
      item.className = "thumb-item";
      const img = document.createElement("img");
      img.loading = "lazy";
      img.dataset.fn = fn;
      img.src = getNoteImgSrc(fn);
      img.alt = "";
      img.addEventListener("load", () => {
        requestAnimationFrame(layoutCardMasonry);
      });
      img.addEventListener("click", (e) => {
        e.stopPropagation();
        openLightbox(img.src, fn);
      });
      item.appendChild(img);
      if (editable) {
        const del = document.createElement("button");
        del.type = "button";
        del.className = "thumb-del";
        del.innerHTML = "&times;";
        del.addEventListener("mousedown", (e) => e.preventDefault());
        del.addEventListener("click", (e) => {
          e.stopPropagation();
          onRemove && onRemove(idx);
        });
        item.appendChild(del);
      }
      row.appendChild(item);
    }
    container.appendChild(row);
  });
}

function runImageGc() {
  const keep = new Set(composerImages);
  const collect = (arr) => {
    if (!Array.isArray(arr)) return;
    arr.forEach(n => {
      if (n && Array.isArray(n.images)) {
        n.images.forEach(fn => { if (fn) keep.add(fn); });
      }
    });
  };
  collect(notes);
  collect(trash);
  if (typeof undoStack !== "undefined" && Array.isArray(undoStack)) {
    undoStack.forEach(snap => {
      try {
        const parsed = JSON.parse(snap);
        collect(parsed.notes);
        collect(parsed.trash);
      } catch {}
    });
  }
  if (typeof redoStack !== "undefined" && Array.isArray(redoStack)) {
    redoStack.forEach(snap => {
      try {
        const parsed = JSON.parse(snap);
        collect(parsed.notes);
        collect(parsed.trash);
      } catch {}
    });
  }
  post({ action: "gcImages", keep: Array.from(keep).join("|") });
}
const notesScroll = document.getElementById("notesScroll");
const notesWrap = document.getElementById("notesWrap");
const undoToast = document.getElementById("undoToast");
const undoMsg = document.getElementById("undoMsg");
const undoBtn = document.getElementById("undoBtn");

snHeader.addEventListener("mousedown", (e) => {
  if (e.button === 0 && e.detail < 2 && !e.target.closest("button")) {
    post({ action: "dragWindow" });
  }
});
snHeader.addEventListener("dblclick", (e) => {
  if (!e.target.closest("button")) {
    post({ action: "toggleCollapse" });
  }
});
function openComposer() {
  if (trashMode) {
    trashMode = false;
    post({ action: "closeTrash" });
    syncModeVisibility();
    renderNotes();
  }
  composerBox.classList.add("open");
  hdrAddBtn.classList.add("active");
  composerInput.focus();
  updateFmtBarState(composerFmtBar, composerInput);
}
function closeComposer() {
  composerBox.classList.remove("open");
  hdrAddBtn.classList.remove("active");
}
hdrAddBtn.addEventListener("click", () => {
  if (composerBox.classList.contains("open")) closeComposer();
  else openComposer();
});
hdrSearchBtn.addEventListener("click", () => {
  if (trashMode) {
    trashMode = false;
    post({ action: "closeTrash" });
    syncModeVisibility();
    renderNotes();
  }
  if (searchBar.classList.contains("open")) {
    closeSearch();
  } else {
    searchBar.classList.add("open");
    hdrSearchBtn.classList.add("active");
    searchInput.focus();
    searchInput.select();
  }
});
hdrPinBtn.addEventListener("click", () => post({ action: "togglePin" }));
hdrViewBtn.addEventListener("click", () => post({ action: "toggleView" }));
hdrCloseBtn.addEventListener("click", () => post({ action: "closeWindow" }));
function closeHdrMoreMenu() {
  hdrMoreMenu.classList.remove("open");
  hdrMoreBtn.classList.remove("active");
}
hdrMoreBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  const willOpen = !hdrMoreMenu.classList.contains("open");
  closeCardMenu();
  closeEditorCtxMenu();
  hdrMoreMenu.classList.toggle("open", willOpen);
  hdrMoreBtn.classList.toggle("active", willOpen);
});
menuTrashBtn.addEventListener("click", () => {
  closeHdrMoreMenu();
  post({ action: "toggleTrash" });
});
menuAutoHideBtn.addEventListener("click", () => {
  closeHdrMoreMenu();
  post({ action: "toggleAutoHide" });
});
menuCollapseBtn.addEventListener("click", () => {
  closeHdrMoreMenu();
  post({ action: "toggleCollapse" });
});

const BATCH_SIZE = 40;
let notes = [];
let trash = [];
let viewMode = "list";
let trashMode = false;
let searchQuery = "";
let labelCopy = "Copy";
let labelDelete = "Delete";
let labelPin = "Pin to top";
let labelUnpin = "Unpin";
let labelDeletedToast = "Moved to Trash";
let labelUndo = "Undo";
let labelEmptySearch = "No matching notes";
let labelTrashEmpty = "Trash is empty";
let labelTrashRestore = "Restore";
let labelTrashDeletePerm = "Delete permanently";
let pendingCtxEl = null;
let pendingCtxCard = null;
let pendingCtxSel = "";
let openMenuEl = null;
let saveTimer = null;
let undoTimer = null;
const composerFmtBar = document.getElementById("composerFmtBar");
let undoStack = [];
let redoStack = [];
let lastDeleted = null;
let lastSerialized = "";
let currentFiltered = [];
let renderedCount = 0;

function snapshotState() {
  return JSON.stringify({ notes, trash });
}
function pushUndoSnapshot(snap) {
  const s = snap || snapshotState();
  if (undoStack.length === 0 || undoStack[undoStack.length - 1] !== s) {
    undoStack.push(s);
    if (undoStack.length > 40) undoStack.shift();
  }
  redoStack = [];
}
function applySnapshot(jsonStr) {
  try {
    const parsed = JSON.parse(jsonStr);
    notes = Array.isArray(parsed.notes) ? parsed.notes : [];
    trash = Array.isArray(parsed.trash) ? parsed.trash : [];
    clearTimeout(undoTimer);
    undoToast.classList.remove("show");
    lastDeleted = null;
    saveNow();
    renderNotes();
  } catch {}
}
function performAppUndo() {
  if (undoStack.length === 0) return false;
  redoStack.push(snapshotState());
  const prev = undoStack.pop();
  applySnapshot(prev);
  return true;
}
function performAppRedo() {
  if (redoStack.length === 0) return false;
  undoStack.push(snapshotState());
  const nxt = redoStack.pop();
  applySnapshot(nxt);
  return true;
}

const SAFE_TAGS = new Set(["B", "STRONG", "I", "EM", "U", "UL", "OL", "LI", "BR", "P", "DIV", "A"]);
function sanitizeNode(node) {
  if (node.nodeType === Node.TEXT_NODE) {
    return document.createTextNode(node.nodeValue || "");
  }
  if (node.nodeType !== Node.ELEMENT_NODE) return null;
  const tag = node.tagName.toUpperCase();
  if (tag === "SCRIPT" || tag === "STYLE" || tag === "IFRAME" || tag === "OBJECT") return null;
  if (!SAFE_TAGS.has(tag)) {
    const frag = document.createDocumentFragment();
    Array.from(node.childNodes).forEach(c => {
      const sc = sanitizeNode(c);
      if (sc) frag.appendChild(sc);
    });
    return frag;
  }
  const el = document.createElement(tag.toLowerCase());
  if (tag === "A") {
    const href = node.getAttribute("href") || "";
    if (/^https?:\/\//i.test(href)) {
      el.setAttribute("href", href);
    }
  }
  Array.from(node.childNodes).forEach(c => {
    const sc = sanitizeNode(c);
    if (sc) el.appendChild(sc);
  });
  return el;
}
function sanitizeRichHtml(rawHtml) {
  const tmp = document.createElement("div");
  tmp.innerHTML = rawHtml || "";
  const out = document.createElement("div");
  Array.from(tmp.childNodes).forEach(c => {
    const sc = sanitizeNode(c);
    if (sc) out.appendChild(sc);
  });
  return out.innerHTML;
}
function hasRichFormatting(html) {
  return /<(?:b|strong|i|em|u|ul|ol|li)\b/i.test(html || "");
}
function htmlToPlainText(html) {
  const tmp = document.createElement("div");
  tmp.innerHTML = sanitizeRichHtml(html);
  tmp.querySelectorAll("li").forEach(li => {
    li.insertBefore(document.createTextNode("• "), li.firstChild);
  });
  tmp.style.position = "fixed";
  tmp.style.left = "-99999px";
  tmp.style.whiteSpace = "pre-wrap";
  document.body.appendChild(tmp);
  const txt = (tmp.innerText || tmp.textContent || "").replace(/\r\n/g, "\n").replace(/\u00A0/g, " ").replace(/\n{3,}/g, "\n\n").trim();
  tmp.remove();
  return txt;
}
function plainTextToEditHtml(text) {
  const lines = (text || "").replace(/\r\n/g, "\n").split("\n");
  return lines.map(l => {
    const esc = l.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    return esc === "" ? "<br>" : esc;
  }).join("<br>");
}
function applyFormat(cmd, editorEl, barEl) {
  if (!editorEl) return;
  editorEl.focus();
  if (cmd === "insertCheckbox") {
    document.execCommand("insertText", false, "[ ] ");
  } else {
    document.execCommand(cmd, false, null);
  }
  editorEl.dispatchEvent(new Event("input", { bubbles: true }));
  updateFmtBarState(barEl, editorEl);
}
function updateFmtBarState(barEl, editorEl) {
  if (!barEl) return;
  barEl.querySelectorAll(".fmt-btn[data-cmd]").forEach(btn => {
    const cmd = btn.getAttribute("data-cmd");
    let active = false;
    try { active = !!document.queryCommandState(cmd); } catch {}
    btn.classList.toggle("active", active);
  });
}
function createFmtBar(editorEl) {
  const bar = document.createElement("div");
  bar.className = "fmt-bar note-card-fmt";
  bar.innerHTML =
    '<button type="button" class="fmt-btn" data-cmd="bold" title="Bold (Ctrl+B)"><b>B</b></button>' +
    '<button type="button" class="fmt-btn" data-cmd="italic" title="Italic (Ctrl+I)"><i>I</i></button>' +
    '<button type="button" class="fmt-btn" data-cmd="underline" title="Underline (Ctrl+U)"><u>U</u></button>' +
    '<button type="button" class="fmt-btn" data-cmd="insertUnorderedList" title="List (Ctrl+Shift+L)"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="9" y1="6" x2="20" y2="6"/><line x1="9" y1="12" x2="20" y2="12"/><line x1="9" y1="18" x2="20" y2="18"/><circle cx="4" cy="6" r="1.2" fill="currentColor"/><circle cx="4" cy="12" r="1.2" fill="currentColor"/><circle cx="4" cy="18" r="1.2" fill="currentColor"/></svg></button>';
  wireFmtBar(bar, editorEl);
  return bar;
}
function wireFmtBar(barEl, editorEl) {
  if (!barEl) return;
  barEl.addEventListener("mousedown", (e) => {
    if (e.target.closest(".fmt-btn")) e.preventDefault();
  });
  barEl.addEventListener("click", (e) => {
    const btn = e.target.closest(".fmt-btn[data-cmd]");
    if (!btn) return;
    e.stopPropagation();
    applyFormat(btn.getAttribute("data-cmd"), editorEl, barEl);
  });
}
function setupRichEditor(editorEl, barEl, onImagePaste) {
  editorEl.addEventListener("paste", (e) => {
    const items = e.clipboardData?.items;
    if (items && onImagePaste) {
      const imgFiles = [];
      for (let i = 0; i < items.length; i++) {
        if (items[i].type && items[i].type.startsWith("image/")) {
          const f = items[i].getAsFile();
          if (f) imgFiles.push(f);
        }
      }
      if (imgFiles.length > 0) {
        e.preventDefault();
        imgFiles.forEach(f => onImagePaste(f));
        return;
      }
    }
    e.preventDefault();
    const txt = e.clipboardData?.getData("text/plain") || "";
    document.execCommand("insertText", false, txt);
  });
  const syncBar = () => updateFmtBarState(barEl, editorEl);
  editorEl.addEventListener("keyup", syncBar);
  editorEl.addEventListener("mouseup", syncBar);
  editorEl.addEventListener("focus", syncBar);
  editorEl.addEventListener("keydown", (e) => {
    const mod = e.ctrlKey || e.metaKey;
    const k = e.key.toLowerCase();
    if (mod && !e.shiftKey && k === "b") {
      e.preventDefault(); applyFormat("bold", editorEl, barEl);
    } else if (mod && !e.shiftKey && k === "i") {
      e.preventDefault(); applyFormat("italic", editorEl, barEl);
    } else if (mod && !e.shiftKey && k === "u") {
      e.preventDefault(); applyFormat("underline", editorEl, barEl);
    } else if (mod && e.shiftKey && k === "l") {
      e.preventDefault(); applyFormat("insertUnorderedList", editorEl, barEl);
    }
  });
}
function refreshComposerThumbs() {
  renderThumbs(composerThumbs, composerImages, true, (idx) => {
    composerImages.splice(idx, 1);
    refreshComposerThumbs();
  });
}
async function addComposerImageFile(file) {
  if (composerImages.length >= 6) return;
  const fn = await compressAndSaveImage(file);
  if (fn) {
    composerImages.push(fn);
    refreshComposerThumbs();
  }
}
composerImgBtn.addEventListener("click", () => {
  activeImageAddCb = addComposerImageFile;
  activeImageEditor = composerInput;
  post({ action: "pickingFile", active: true });
  composerImgInput.click();
});
const finishImagePicker = () => {
  pickingImageForEdit = false;
  post({ action: "pickingFile", active: false });
  if (activeImageEditor && activeImageEditor.isConnected) {
    activeImageEditor.focus();
  }
  activeImageAddCb = null;
  activeImageEditor = null;
};
composerImgInput.addEventListener("change", async () => {
  const files = Array.from(composerImgInput.files || []);
  composerImgInput.value = "";
  const cb = activeImageAddCb || addComposerImageFile;
  for (const f of files) {
    await cb(f);
  }
  finishImagePicker();
});
composerImgInput.addEventListener("cancel", finishImagePicker);
window.addEventListener("focus", () => {
  if (pickingImageForEdit) {
    setTimeout(() => {
      if (pickingImageForEdit) finishImagePicker();
    }, 250);
  }
});
composerInput._onImageAdd = addComposerImageFile;
wireFmtBar(composerFmtBar, composerInput);
setupRichEditor(composerInput, composerFmtBar, addComposerImageFile);

const snCtxMenu = document.getElementById("snCtxMenu");
const snCtxFmt = document.getElementById("snCtxFmt");
const ctxCutBtn = document.getElementById("ctxCutBtn");
const ctxCopyBtn = document.getElementById("ctxCopyBtn");
const ctxPasteBtn = document.getElementById("ctxPasteBtn");
const ctxFmtImgBtn = document.getElementById("ctxFmtImgBtn");
const ctxSelAllBtn = document.getElementById("ctxSelAllBtn");
const ctxCutLbl = document.getElementById("ctxCutLbl");
const ctxCopyLbl = document.getElementById("ctxCopyLbl");
const ctxPasteLbl = document.getElementById("ctxPasteLbl");
const ctxSelAllLbl = document.getElementById("ctxSelAllLbl");

function closeEditorCtxMenu() {
  snCtxMenu.classList.remove("open");
}
function openEditorCtxMenu(x, y, editorEl, hasSel, hasVal) {
  pendingCtxEl = editorEl;
  const isComposer = (editorEl === composerInput);
  snCtxFmt.style.display = isComposer ? "none" : "";
  if (snCtxFmt.nextElementSibling) snCtxFmt.nextElementSibling.style.display = isComposer ? "none" : "";
  ctxCutLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.cut) || "Cut";
  ctxCopyLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.copy) || "Copy";
  ctxPasteLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.paste) || "Paste";
  ctxFmtImgBtn.title = (typeof ctxLabels !== "undefined" && ctxLabels.insertImg) || "Add image";
  ctxSelAllLbl.textContent = (typeof ctxLabels !== "undefined" && ctxLabels.selectAll) || "Select all";
  ctxCutBtn.disabled = !hasSel;
  ctxCopyBtn.disabled = (!hasSel && !hasVal);
  ctxSelAllBtn.disabled = !hasVal;
  if (!isComposer) updateFmtBarState(snCtxFmt, editorEl);
  snCtxMenu.style.left = "0px";
  snCtxMenu.style.top = "0px";
  snCtxMenu.classList.add("open");
  const mw = snCtxMenu.offsetWidth || 168;
  const mh = snCtxMenu.offsetHeight || 160;
  const px = Math.max(6, Math.min(x, window.innerWidth - mw - 6));
  const py = Math.max(6, Math.min(y, window.innerHeight - mh - 6));
  snCtxMenu.style.left = px + "px";
  snCtxMenu.style.top = py + "px";
}
snCtxMenu.addEventListener("mousedown", (e) => {
  e.preventDefault();
});
snCtxFmt.addEventListener("click", (e) => {
  const btn = e.target.closest(".fmt-btn[data-cmd]");
  if (!btn || !pendingCtxEl) return;
  e.stopPropagation();
  applyFormat(btn.getAttribute("data-cmd"), pendingCtxEl, snCtxFmt);
  closeEditorCtxMenu();
});
ctxCutBtn.addEventListener("click", () => {
  if (!pendingCtxEl) return;
  const selStr = window.getSelection()?.toString() || "";
  if (selStr) {
    post({ action: "copyItem", text: selStr });
    pendingCtxEl.focus();
    document.execCommand("delete");
  }
  closeEditorCtxMenu();
});
ctxCopyBtn.addEventListener("click", () => {
  if (!pendingCtxEl) return;
  const selStr = window.getSelection()?.toString() || "";
  post({ action: "copyItem", text: selStr || htmlToPlainText(pendingCtxEl.innerHTML) });
  closeEditorCtxMenu();
});
ctxPasteBtn.addEventListener("click", () => {
  closeEditorCtxMenu();
  post({ action: "requestPaste" });
});
ctxFmtImgBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  const targetEd = pendingCtxEl;
  activeImageEditor = targetEd;
  activeImageAddCb = (targetEd && targetEd._onImageAdd) ? targetEd._onImageAdd : addComposerImageFile;
  pickingImageForEdit = true;
  post({ action: "pickingFile", active: true });
  closeEditorCtxMenu();
  composerImgInput.click();
});
ctxSelAllBtn.addEventListener("click", () => {
  if (pendingCtxEl) {
    pendingCtxEl.focus();
    document.execCommand("selectAll");
  }
  closeEditorCtxMenu();
});

function closeCardMenu() {
  if (openMenuEl) {
    openMenuEl.remove();
    openMenuEl = null;
  }
  notesWrap.querySelectorAll(".card-more-btn.open").forEach(b => b.classList.remove("open"));
}

document.addEventListener("mousedown", (e) => {
  if (!e.target.closest("#snCtxMenu")) {
    closeEditorCtxMenu();
  }
});
document.addEventListener("click", (e) => {
  if (!e.target.closest(".card-menu") && !e.target.closest(".card-more-btn")) {
    closeCardMenu();
  }
  if (!e.target.closest("#hdrMoreMenu") && !e.target.closest("#hdrMoreBtn")) {
    closeHdrMoreMenu();
  }
});
window.addEventListener("blur", () => {
  closeEditorCtxMenu();
  closeHdrMoreMenu();
});

document.addEventListener("keydown", (e) => {
  const mod = e.ctrlKey || e.metaKey;
  const ae = document.activeElement;
  const isEditing = ae && (ae.tagName === "TEXTAREA" || ae.tagName === "INPUT" || ae.isContentEditable);
  const k = e.key.toLowerCase();

  if (e.key === "Escape" && hdrMoreMenu.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeHdrMoreMenu();
  } else if (e.key === "Escape" && snLightbox.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeLightbox();
  } else if (mod && !e.shiftKey && k === "c" && snLightbox.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    copyLightboxImage();
  } else if (e.key === "Escape" && snCtxMenu.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeEditorCtxMenu();
  } else if (mod && !e.shiftKey && k === "z" && !isEditing) {
    if (performAppUndo()) {
      e.preventDefault();
      return;
    }
  } else if (mod && (k === "y" || (e.shiftKey && k === "z")) && !isEditing) {
    if (performAppRedo()) {
      e.preventDefault();
      return;
    }
  } else if (mod && !e.shiftKey && k === "f") {
    e.preventDefault();
    if (trashMode) {
      trashMode = false;
      post({ action: "closeTrash" });
      syncModeVisibility();
      renderNotes();
    }
    searchBar.classList.add("open");
    hdrSearchBtn.classList.add("active");
    searchInput.focus();
    searchInput.select();
  } else if (mod && !e.shiftKey && k === "n") {
    e.preventDefault();
    openComposer();
  } else if (e.key === "Escape" && searchBar.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeSearch();
  } else if (e.key === "Escape" && composerBox.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    closeComposer();
  }
});

function syncModeVisibility() {
  trashBar.classList.toggle("open", trashMode);
  menuTrashBtn.classList.toggle("danger-active", trashMode);
  if (trashMode) {
    composerBox.classList.remove("open");
    hdrAddBtn.classList.remove("active");
    searchBar.classList.remove("open");
    hdrSearchBtn.classList.remove("active");
  }
}

btnTrashBack.addEventListener("click", () => {
  trashMode = false;
  post({ action: "closeTrash" });
  syncModeVisibility();
  renderNotes();
});

btnTrashClear.addEventListener("click", () => {
  if (trash.length === 0) return;
  pushUndoSnapshot();
  trash = [];
  saveNow();
  runImageGc();
  renderNotes();
});

function closeSearch() {
  searchBar.classList.remove("open");
  hdrSearchBtn.classList.remove("active");
  searchInput.value = "";
  if (searchQuery !== "") {
    searchQuery = "";
    renderNotes();
  }
}

searchInput.addEventListener("input", () => {
  searchQuery = searchInput.value.trim().toLowerCase();
  renderNotes();
});
searchClear.addEventListener("click", closeSearch);

function resizeTextarea(ta) {
  if (!ta || ta.tagName !== "TEXTAREA") return;
  ta.style.height = "1px";
  ta.style.height = ta.scrollHeight + "px";
}

composerInput.addEventListener("keydown", (e) => {
  const inList = document.queryCommandState("insertUnorderedList") || document.queryCommandState("insertOrderedList");
  if ((e.ctrlKey || e.metaKey) && e.key === "Enter") {
    e.preventDefault();
    submitComposer();
  } else if (e.key === "Enter" && !e.shiftKey && !inList) {
    e.preventDefault();
    submitComposer();
  }
});
composerAddBtn.addEventListener("click", submitComposer);

function submitComposer() {
  const cleanHtml = sanitizeRichHtml(composerInput.innerHTML);
  const val = htmlToPlainText(cleanHtml);
  if (!val && composerImages.length === 0) return;
  pushUndoSnapshot();
  const nextColor = notes.length > 0 ? ((Number(notes[0].color || 0) + 1) % 4) : 0;
  const noteObj = { id: "n" + Date.now(), text: val, color: nextColor };
  if (hasRichFormatting(cleanHtml)) noteObj.html = cleanHtml;
  if (composerImages.length > 0) noteObj.images = [...composerImages];
  notes.unshift(noteObj);
  composerInput.innerHTML = "";
  composerImages = [];
  refreshComposerThumbs();
  closeComposer();
  saveNow();
  renderNotes();
  notesScroll.scrollTop = 0;
}

function saveNow() {
  clearTimeout(saveTimer);
  const cleanNotes = notes.filter(hasNoteContent);
  const cleanTrash = trash.filter(hasNoteContent).slice(0, 50);
  notes = cleanNotes;
  trash = cleanTrash;
  const jsonStr = JSON.stringify({ notes: cleanNotes, trash: cleanTrash });
  lastSerialized = jsonStr;
  post({ action: "saveData", dataEnc: encodeURIComponent(jsonStr) });
}

function scheduleSave() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(saveNow, 220);
}

function showUndoToast(noteObj, origIdx) {
  lastDeleted = { note: noteObj, index: origIdx };
  undoMsg.textContent = labelDeletedToast;
  undoBtn.textContent = labelUndo;
  undoToast.classList.add("show");
  clearTimeout(undoTimer);
  undoTimer = setTimeout(() => {
    undoToast.classList.remove("show");
    lastDeleted = null;
  }, 4200);
}

undoBtn.addEventListener("click", () => {
  if (!lastDeleted) return;
  const tIdx = trash.findIndex(t => t.id === lastDeleted.note.id);
  if (tIdx !== -1) trash.splice(tIdx, 1);
  const idx = Math.min(lastDeleted.index, notes.length);
  notes.splice(idx, 0, lastDeleted.note);
  lastDeleted = null;
  clearTimeout(undoTimer);
  undoToast.classList.remove("show");
  saveNow();
  renderNotes();
});

function appendHighlightedText(parent, text) {
  if (!searchQuery) {
    parent.appendChild(document.createTextNode(text));
    return;
  }
  const lower = text.toLowerCase();
  const qLen = searchQuery.length;
  let pos = 0;
  let idx;
  while ((idx = lower.indexOf(searchQuery, pos)) !== -1) {
    if (idx > pos) {
      parent.appendChild(document.createTextNode(text.slice(pos, idx)));
    }
    const mark = document.createElement("mark");
    mark.className = "search-hl";
    mark.textContent = text.slice(idx, idx + qLen);
    parent.appendChild(mark);
    pos = idx + qLen;
  }
  if (pos < text.length) {
    parent.appendChild(document.createTextNode(text.slice(pos)));
  }
}

function appendTextWithLinks(parent, text) {
  const urlRe = /(https?:\/\/[^\s<>"'\)]+)/gi;
  let lastIdx = 0;
  let m;
  while ((m = urlRe.exec(text)) !== null) {
    if (m.index > lastIdx) {
      appendHighlightedText(parent, text.slice(lastIdx, m.index));
    }
    const a = document.createElement("a");
    a.className = "note-link";
    appendHighlightedText(a, m[1]);
    a.href = "#";
    a.addEventListener("click", (e) => {
      e.preventDefault();
      e.stopPropagation();
      post({ action: "openUrl", url: m[1] });
    });
    parent.appendChild(a);
    lastIdx = urlRe.lastIndex;
  }
  if (lastIdx < text.length) {
    appendHighlightedText(parent, text.slice(lastIdx));
  }
}

function linkifyAndHighlightElement(rootEl) {
  const walker = document.createTreeWalker(rootEl, NodeFilter.SHOW_TEXT, null);
  const textNodes = [];
  let n;
  while ((n = walker.nextNode())) {
    if (!n.parentElement || n.parentElement.closest("a")) continue;
    textNodes.push(n);
  }
  textNodes.forEach(tn => {
    const val = tn.nodeValue || "";
    if (!val) return;
    if (/(https?:\/\/[^\s<>"'\)]+)/i.test(val) || (searchQuery && val.toLowerCase().includes(searchQuery))) {
      const frag = document.createDocumentFragment();
      appendTextWithLinks(frag, val);
      tn.parentNode.replaceChild(frag, tn);
    }
  });
}

function buildViewContent(note, viewEl, readOnly) {
  viewEl.innerHTML = "";
  if (note.html && hasRichFormatting(note.html)) {
    viewEl.innerHTML = sanitizeRichHtml(note.html);
    viewEl.querySelectorAll("a").forEach(a => {
      a.className = "note-link";
      const href = a.getAttribute("href") || a.textContent || "";
      a.href = "#";
      a.addEventListener("click", (e) => {
        e.preventDefault();
        e.stopPropagation();
        if (href) post({ action: "openUrl", url: href });
      });
    });
    linkifyAndHighlightElement(viewEl);
    return;
  }
  const lines = (note.text || "").replace(/\r\n/g, "\n").split("\n");
  lines.forEach((line, lineIdx) => {
    const chkMatch = line.match(/^(\s*(?:-\s*)?)\[([ xX])\](.*)$/);
    if (chkMatch) {
      const row = document.createElement("div");
      row.className = "note-check-row";
      const cb = document.createElement("input");
      cb.type = "checkbox";
      cb.className = "note-check";
      cb.checked = chkMatch[2].toLowerCase() === "x";
      cb.disabled = !!readOnly;
      if (!readOnly) {
        cb.addEventListener("click", (e) => e.stopPropagation());
        cb.addEventListener("change", () => {
          lines[lineIdx] = chkMatch[1] + "[" + (cb.checked ? "x" : " ") + "]" + chkMatch[3];
          note.text = lines.join("\n");
          txtSpan.classList.toggle("done", cb.checked);
          saveNow();
        });
      }
      const txtSpan = document.createElement("span");
      txtSpan.className = "note-check-text" + (cb.checked ? " done" : "");
      appendTextWithLinks(txtSpan, chkMatch[3].replace(/^\s+/, ""));
      row.appendChild(cb);
      row.appendChild(txtSpan);
      viewEl.appendChild(row);
    } else {
      const div = document.createElement("div");
      div.className = "note-line";
      if (line === "") {
        div.innerHTML = "&nbsp;";
      } else {
        appendTextWithLinks(div, line);
      }
      viewEl.appendChild(div);
    }
  });
}

function createNoteCardElement(note, origIdx) {
  const card = document.createElement("div");
  card.className = "note-card c" + (Number(note.color ?? (origIdx % 4)) % 4) + (!trashMode && note.pinned ? " pinned" : "");
  card._isPinned = !!note.pinned;

  const viewEl = document.createElement("div");
  viewEl.className = "note-view";
  buildViewContent(note, viewEl, trashMode);

  const thumbsEl = document.createElement("div");
  thumbsEl.className = "note-thumbs";
  const syncCardImgClasses = () => {
    const hasImgs = Array.isArray(note.images) && note.images.length > 0;
    const hasTxt = (note.text || "").trim() !== "";
    const isEditing = !!card.querySelector(".note-editor");
    card.classList.toggle("has-images", hasImgs);
    card.classList.toggle("img-only", hasImgs && !hasTxt && !isEditing);
  };
  const refreshCardThumbs = (editable) => {
    renderThumbs(thumbsEl, note.images || [], editable, (idx) => {
      if (!Array.isArray(note.images)) return;
      note.images.splice(idx, 1);
      if (note.images.length === 0) delete note.images;
      syncCardImgClasses();
      refreshCardThumbs(true);
      scheduleSave();
      layoutCardMasonry();
    });
    syncCardImgClasses();
  };
  refreshCardThumbs(false);

  if (trashMode) {
    card.classList.add("is-trash");
    card.style.cursor = "default";
    card.style.paddingRight = "10px";
    const acts = document.createElement("div");
    acts.className = "trash-card-actions";

    const btnRes = document.createElement("button");
    btnRes.type = "button";
    btnRes.className = "trash-card-btn";
    btnRes.textContent = labelTrashRestore;
    btnRes.addEventListener("click", () => {
      pushUndoSnapshot();
      const item = trash.splice(origIdx, 1)[0];
      notes.unshift(item);
      saveNow();
      renderNotes();
    });

    const btnPerm = document.createElement("button");
    btnPerm.type = "button";
    btnPerm.className = "trash-card-btn danger";
    btnPerm.textContent = labelTrashDeletePerm;
    btnPerm.addEventListener("click", () => {
      pushUndoSnapshot();
      trash.splice(origIdx, 1);
      saveNow();
      runImageGc();
      renderNotes();
    });

    acts.appendChild(btnRes);
    acts.appendChild(btnPerm);
    card.appendChild(thumbsEl);
    card.appendChild(viewEl);
    card.appendChild(acts);
    return card;
  }

  const enterEdit = () => {
    if (card.querySelector(".note-editor")) return;
    const beforeSnap = snapshotState();
    card.classList.remove("img-only");
    viewEl.style.display = "none";
    refreshCardThumbs(true);
    const editor = document.createElement("div");
    editor.className = "note-editor";
    editor.contentEditable = "true";
    editor.spellcheck = false;
    editor.innerHTML = (note.html && hasRichFormatting(note.html))
      ? sanitizeRichHtml(note.html)
      : plainTextToEditHtml(note.text || "");
    card.insertBefore(editor, viewEl);
    const onCardImageAdd = async (file) => {
      if (Array.isArray(note.images) && note.images.length >= 6) return;
      const fn = await compressAndSaveImage(file);
      if (fn) {
        if (!Array.isArray(note.images)) note.images = [];
        note.images.push(fn);
        refreshCardThumbs(true);
        scheduleSave();
        layoutCardMasonry();
      }
    };
    editor._onImageAdd = onCardImageAdd;
    setupRichEditor(editor, null, onCardImageAdd);
    editor.focus();
    const sel = window.getSelection();
    if (sel) {
      const range = document.createRange();
      range.selectNodeContents(editor);
      range.collapse(false);
      sel.removeAllRanges();
      sel.addRange(range);
    }

    editor.addEventListener("input", () => {
      const cleanHtml = sanitizeRichHtml(editor.innerHTML);
      note.text = htmlToPlainText(cleanHtml);
      if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
      else delete note.html;
      scheduleSave();
      layoutCardMasonry();
    });
    const finishEdit = () => {
      if (!editor.parentNode) return;
      const cleanHtml = sanitizeRichHtml(editor.innerHTML);
      note.text = htmlToPlainText(cleanHtml);
      if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
      else delete note.html;
      editor.remove();
      if (!hasNoteContent(note)) {
        pushUndoSnapshot(beforeSnap);
        const curIdx = notes.indexOf(note);
        if (curIdx !== -1) notes.splice(curIdx, 1);
        saveNow();
        renderNotes();
        return;
      }
      if (snapshotState() !== beforeSnap) {
        pushUndoSnapshot(beforeSnap);
      }
      buildViewContent(note, viewEl, false);
      viewEl.style.display = "";
      refreshCardThumbs(false);
      saveNow();
      layoutCardMasonry();
    };
    editor.addEventListener("blur", () => {
      if (snCtxMenu.classList.contains("open") || pickingImageForEdit) return;
      finishEdit();
    });
    editor.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        e.stopPropagation();
        editor.blur();
      }
    });
  };

  const deleteNoteObj = () => {
    const curIdx = notes.indexOf(note);
    if (curIdx === -1) return;
    pushUndoSnapshot();
    const removed = notes.splice(curIdx, 1)[0];
    trash.unshift(removed);
    if (trash.length > 50) trash.length = 50;
    saveNow();
    renderNotes();
    showUndoToast(removed, curIdx);
  };

  const togglePinNoteObj = () => {
    pushUndoSnapshot();
    note.pinned = !note.pinned;
    if (!note.pinned) delete note.pinned;
    saveNow();
    renderNotes();
  };

  card._enterEdit = enterEdit;
  card._togglePin = togglePinNoteObj;
  card._copyNote = () => post({ action: "copyItem", text: note.text || "" });
  card._deleteNote = deleteNoteObj;

  if (note.pinned) {
    const pinBadge = document.createElement("span");
    pinBadge.className = "note-pin-badge";
    pinBadge.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2.2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 17v5\"/><path d=\"M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z\"/></svg>";
    card.appendChild(pinBadge);
  }

  card.addEventListener("click", (e) => {
    if (e.target.closest(".card-more-btn") || e.target.closest(".card-menu") || e.target.closest(".note-check") || e.target.closest(".note-link"))
      return;
    enterEdit();
  });

  const moreBtn = document.createElement("button");
  moreBtn.type = "button";
  moreBtn.className = "card-more-btn";
  moreBtn.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"currentColor\"><circle cx=\"5\" cy=\"12\" r=\"2\"/><circle cx=\"12\" cy=\"12\" r=\"2\"/><circle cx=\"19\" cy=\"12\" r=\"2\"/></svg>";
  moreBtn.addEventListener("click", (e) => {
    e.stopPropagation();
    const wasOpen = moreBtn.classList.contains("open");
    closeCardMenu();
    if (wasOpen) return;
    moreBtn.classList.add("open");

    const menu = document.createElement("div");
    menu.className = "card-menu";

    const itemPin = document.createElement("button");
    itemPin.type = "button";
    itemPin.className = "card-menu-item";
    itemPin.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M12 17v5\"/><path d=\"M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z\"/></svg><span></span>";
    itemPin.querySelector("span").textContent = note.pinned ? labelUnpin : labelPin;
    itemPin.addEventListener("click", () => {
      closeCardMenu();
      togglePinNoteObj();
    });

    const itemCopy = document.createElement("button");
    itemCopy.type = "button";
    itemCopy.className = "card-menu-item";
    itemCopy.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><rect x=\"9\" y=\"9\" width=\"13\" height=\"13\" rx=\"2\"/><path d=\"M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1\"/></svg><span></span>";
    itemCopy.querySelector("span").textContent = labelCopy;
    itemCopy.addEventListener("click", () => {
      post({ action: "copyItem", text: note.text || "" });
      closeCardMenu();
    });

    const itemDel = document.createElement("button");
    itemDel.type = "button";
    itemDel.className = "card-menu-item danger";
    itemDel.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\"><polyline points=\"3 6 5 6 21 6\"/><path d=\"M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6\"/><path d=\"M10 11v6\"/><path d=\"M14 11v6\"/></svg><span></span>";
    itemDel.querySelector("span").textContent = labelDelete;
    itemDel.addEventListener("click", () => {
      closeCardMenu();
      deleteNoteObj();
    });

    menu.appendChild(itemPin);
    menu.appendChild(itemCopy);
    menu.appendChild(itemDel);
    card.appendChild(menu);
    openMenuEl = menu;
  });

  card.appendChild(thumbsEl);
  card.appendChild(viewEl);
  card.appendChild(moreBtn);
  return card;
}

let masonryCols = [];
let masonryColCount = 0;
function getCardMasonryColCount() {
  const w = notesWrap.clientWidth || window.innerWidth || 420;
  return Math.max(2, Math.floor((w + 8) / (165 + 8)));
}
function layoutCardMasonry() {
  if (trashMode || viewMode !== "card") return;
  const targetCols = getCardMasonryColCount();
  if (targetCols !== masonryColCount) {
    renderNotes();
  }
}

let lastLayoutCols = 0;
let resizeRenderTimer = 0;
window.addEventListener("resize", () => {
  clearTimeout(resizeRenderTimer);
  resizeRenderTimer = setTimeout(() => {
    if (!trashMode && viewMode === "card") {
      if (getCardMasonryColCount() !== masonryColCount) {
        renderNotes();
      }
    } else {
      const colsNow = getEffectiveMaxCols();
      if (colsNow !== lastLayoutCols) {
        lastLayoutCols = colsNow;
        renderNotes();
      }
    }
  }, 80);
});

document.addEventListener("contextmenu", (e) => {
  e.preventDefault();
  closeCardMenu();
  closeEditorCtxMenu();

  const ceEl = e.target.closest("[contenteditable='true']");
  const targetInput = (e.target.tagName === "TEXTAREA" || e.target.tagName === "INPUT") ? e.target : ceEl;
  const targetCard = e.target.closest(".note-card");
  const targetImg = e.target.closest(".sn-lightbox img, .note-thumbs img");

  if (targetInput) {
    pendingCtxEl = targetInput;
    pendingCtxCard = null;
    pendingCtxSel = "";
    pendingCtxImg = null;
    if (targetInput.isContentEditable) {
      const selStr = window.getSelection()?.toString() || "";
      const hasVal = (targetInput.innerText || "").trim().length > 0;
      openEditorCtxMenu(e.clientX, e.clientY, targetInput, selStr.length > 0, hasVal);
    } else {
      const s = targetInput.selectionStart ?? 0, end = targetInput.selectionEnd ?? 0;
      post({ action: "showCtxMenu", kind: "input", hasSel: end > s, hasVal: targetInput.value.length > 0 });
    }
  } else if (targetImg && (snLightbox.classList.contains("open") || trashMode)) {
    pendingCtxEl = null;
    pendingCtxCard = null;
    pendingCtxSel = "";
    pendingCtxImg = targetImg;
    post({ action: "showCtxMenu", kind: "image" });
  } else if (targetCard && !trashMode) {
    pendingCtxEl = null;
    pendingCtxCard = targetCard;
    pendingCtxSel = window.getSelection()?.toString() || "";
    pendingCtxImg = targetImg || null;
    post({ action: "showCtxMenu", kind: "card", hasSel: pendingCtxSel.length > 0, hasVal: true, isPinned: !!targetCard._isPinned, hasImg: !!targetImg });
  } else {
    const selTxt = window.getSelection()?.toString() || "";
    if (!selTxt) return;
    pendingCtxEl = null;
    pendingCtxCard = null;
    pendingCtxSel = selTxt;
    pendingCtxImg = null;
    post({ action: "showCtxMenu", kind: "text", hasSel: true, hasVal: true });
  }
});

function renderNextBatch() {
  if (renderedCount >= currentFiltered.length) return;
  const end = Math.min(renderedCount + BATCH_SIZE, currentFiltered.length);
  if (!trashMode && viewMode === "card" && masonryCols.length > 0) {
    for (let i = renderedCount; i < end; i++) {
      const { note, origIdx } = currentFiltered[i];
      const card = createNoteCardElement(note, origIdx);
      let bestCol = masonryCols[0];
      let minH = bestCol.offsetHeight;
      for (let c = 1; c < masonryCols.length; c++) {
        const ch = masonryCols[c].offsetHeight;
        if (ch < minH) {
          minH = ch;
          bestCol = masonryCols[c];
        }
      }
      bestCol.appendChild(card);
    }
    renderedCount = end;
    return;
  }
  const frag = document.createDocumentFragment();
  for (let i = renderedCount; i < end; i++) {
    const { note, origIdx } = currentFiltered[i];
    frag.appendChild(createNoteCardElement(note, origIdx));
  }
  notesWrap.appendChild(frag);
  renderedCount = end;
}

notesScroll.addEventListener("scroll", () => {
  if (renderedCount >= currentFiltered.length) return;
  if (notesScroll.scrollTop + notesScroll.clientHeight >= notesScroll.scrollHeight - 120) {
    renderNextBatch();
  }
});

function renderNotes() {
  closeCardMenu();
  lastLayoutCols = getEffectiveMaxCols();
  const isCard = !trashMode && viewMode === "card";
  notesWrap.className = "notes-wrap " + (isCard ? "card" : "list");
  notesWrap.innerHTML = "";
  masonryCols = [];
  masonryColCount = 0;
  renderedCount = 0;

  if (trashMode) {
    currentFiltered = trash.map((n, i) => ({ note: n, origIdx: i }));
    if (currentFiltered.length === 0) {
      const empty = document.createElement("div");
      empty.className = "empty-state";
      empty.textContent = labelTrashEmpty;
      notesWrap.appendChild(empty);
      return;
    }
    renderNextBatch();
    return;
  }

  currentFiltered = notes
    .map((n, i) => ({ note: n, origIdx: i }))
    .filter(({ note }) => !searchQuery || (note.text || "").toLowerCase().includes(searchQuery))
    .sort((a, b) => (b.note.pinned ? 1 : 0) - (a.note.pinned ? 1 : 0));

  if (currentFiltered.length === 0 && searchQuery) {
    const empty = document.createElement("div");
    empty.className = "empty-state";
    empty.textContent = labelEmptySearch;
    notesWrap.appendChild(empty);
    return;
  }
  if (isCard) {
    masonryColCount = getCardMasonryColCount();
    for (let c = 0; c < masonryColCount; c++) {
      const col = document.createElement("div");
      col.className = "masonry-col";
      masonryCols.push(col);
      notesWrap.appendChild(col);
    }
  }
  renderNextBatch();
}

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg) return;
  if (msg.type === "decodeWebpForCopy" && msg.dataUrl) {
    const tmpImg = new Image();
    tmpImg.onload = () => {
      try {
        const c = document.createElement("canvas");
        c.width = tmpImg.naturalWidth;
        c.height = tmpImg.naturalHeight;
        c.getContext("2d").drawImage(tmpImg, 0, 0);
        post({ action: "copyImage", dataUrl: c.toDataURL("image/png") });
      } catch {}
    };
    tmpImg.src = msg.dataUrl;
    return;
  }
  if (msg.type === "copyImageDone") {
    if (msg.ok && snLightbox.classList.contains("open")) {
      flashLightboxCopyOk();
    }
    return;
  }
  if (msg.type === "copyImageData" && msg.dataUrl) {
    const tmpImg = new Image();
    tmpImg.onload = () => {
      try {
        const canvas = document.createElement("canvas");
        canvas.width = tmpImg.naturalWidth;
        canvas.height = tmpImg.naturalHeight;
        canvas.getContext("2d").drawImage(tmpImg, 0, 0);
        const pngUrl = canvas.toDataURL("image/png");
        post({ action: "copyImage", dataUrl: pngUrl });
      } catch {}
    };
    tmpImg.src = msg.dataUrl;
    return;
  }
  if (msg.type === "pasteText" && pendingCtxEl) {
    const el = pendingCtxEl;
    el.focus();
    if (el.isContentEditable) {
      document.execCommand("insertText", false, msg.text || "");
    } else {
      const s = el.selectionStart ?? el.value.length, end = el.selectionEnd ?? el.value.length;
      el.setSelectionRange(s, end);
      if (!document.execCommand("insertText", false, msg.text || "")) {
        el.setRangeText(msg.text || "", s, end, "end");
        el.dispatchEvent(new Event("input", { bubbles: true }));
      }
    }
    return;
  }
  if (msg.type === "ctxCmd") {
    if (msg.cmd === "cut" && pendingCtxEl) {
      if (pendingCtxEl.isContentEditable) {
        const selStr = window.getSelection()?.toString() || "";
        if (selStr) {
          post({ action: "copyItem", text: selStr });
          pendingCtxEl.focus();
          document.execCommand("delete");
        }
      } else {
        const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
        if (end > s) {
          post({ action: "copyItem", text: pendingCtxEl.value.slice(s, end) });
          pendingCtxEl.focus();
          pendingCtxEl.setSelectionRange(s, end);
          if (!document.execCommand("delete")) {
            pendingCtxEl.setRangeText("", s, end, "start");
            pendingCtxEl.dispatchEvent(new Event("input", { bubbles: true }));
          }
        }
      }
    } else if (msg.cmd === "copy" && pendingCtxEl) {
      if (pendingCtxEl.isContentEditable) {
        const selStr = window.getSelection()?.toString() || "";
        post({ action: "copyItem", text: selStr || htmlToPlainText(pendingCtxEl.innerHTML) });
      } else {
        const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
        post({ action: "copyItem", text: (end > s) ? pendingCtxEl.value.slice(s, end) : pendingCtxEl.value });
      }
    } else if (msg.cmd === "selectAll" && pendingCtxEl) {
      pendingCtxEl.focus();
      if (pendingCtxEl.isContentEditable) {
        document.execCommand("selectAll");
      } else {
        pendingCtxEl.select();
      }
    } else if (msg.cmd === "copySel" && pendingCtxSel) {
      post({ action: "copyItem", text: pendingCtxSel });
    } else if (msg.cmd === "copyImg" && pendingCtxImg) {
      copyImageElementToClipboard(pendingCtxImg);
    } else if (msg.cmd === "cardEdit" && pendingCtxCard) {
      pendingCtxCard._enterEdit && pendingCtxCard._enterEdit();
    } else if (msg.cmd === "cardPin" && pendingCtxCard) {
      pendingCtxCard._togglePin && pendingCtxCard._togglePin();
    } else if (msg.cmd === "cardCopy" && pendingCtxCard) {
      pendingCtxCard._copyNote && pendingCtxCard._copyNote();
    } else if (msg.cmd === "cardDelete" && pendingCtxCard) {
      pendingCtxCard._deleteNote && pendingCtxCard._deleteNote();
    }
    return;
  }
  if (msg.type !== "state") return;
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  snTitle.textContent = msg.title || "Notes";
  appRoot.classList.toggle("collapsed", !!msg.collapsed);
  menuCollapseIcon.innerHTML = msg.collapsed
    ? "<polyline points='6 9 12 15 18 9'/>"
    : "<polyline points='18 15 12 9 6 15'/>";
  hdrPinBtn.classList.toggle("active", !!msg.pinned);
  menuAutoHideBtn.classList.toggle("checked", !!msg.autoHide);
  menuAutoHideBtn.classList.toggle("active", !!msg.autoHide);
  viewMode = (msg.viewMode === "card") ? "card" : "list";
  hdrViewBtn.classList.toggle("active", viewMode === "card");
  hdrViewIcon.innerHTML = (viewMode === "card")
    ? "<line x1='8' y1='6' x2='21' y2='6'/><line x1='8' y1='12' x2='21' y2='12'/><line x1='8' y1='18' x2='21' y2='18'/><line x1='3' y1='6' x2='3.01' y2='6'/><line x1='3' y1='12' x2='3.01' y2='12'/><line x1='3' y1='18' x2='3.01' y2='18'/>"
    : "<rect x='3' y='3' width='7' height='7' rx='1'/><rect x='14' y='3' width='7' height='7' rx='1'/><rect x='3' y='14' width='7' height='7' rx='1'/><rect x='14' y='14' width='7' height='7' rx='1'/>";
  hdrAddBtn.title = msg.addTip || "New note (Ctrl+N)";
  hdrSearchBtn.title = msg.searchTip || "Search (Ctrl+F)";
  hdrPinBtn.title = msg.pinTip || "Pin on top";
  menuAutoHideLbl.textContent = msg.autoHideTip || "Auto-hide when clicking outside";
  hdrViewBtn.title = msg.viewTip || "Switch view";
  menuTrashLbl.textContent = msg.trashTip || "Trash";
  menuCollapseLbl.textContent = msg.collapseTip || "Collapse / Expand";
  hdrCloseBtn.title = msg.closeTip || "Close";
  composerInput.setAttribute("data-placeholder", msg.placeholder || "");
  searchInput.placeholder = msg.searchPlaceholder || "Search...";
  labelCopy = msg.cardCopy || "Copy";
  labelDelete = msg.cardDelete || "Delete";
  labelPin = msg.cardPin || "Pin to top";
  labelUnpin = msg.cardUnpin || "Unpin";
  ctxLabels = {
    cut: msg.ctxCut || "Cut",
    copy: msg.ctxCopy || "Copy",
    paste: msg.ctxPaste || "Paste",
    insertImg: msg.ctxInsertImg || "Insert image...",
    selectAll: msg.ctxSelectAll || "Select all",
    edit: msg.ctxEdit || "Edit note"
  };
  labelDeletedToast = msg.deletedToast || "Moved to Trash";
  labelUndo = msg.undoLabel || "Undo";
  labelEmptySearch = msg.emptySearch || "No matching notes";
  trashTitle.textContent = msg.trashTitle || "Trash";
  labelTrashEmpty = msg.trashEmpty || "Trash is empty";
  labelTrashRestore = msg.trashRestore || "Restore";
  labelTrashDeletePerm = msg.trashDeletePerm || "Delete permanently";
  btnTrashClear.textContent = msg.trashClearAll || "Empty trash";
  btnTrashBack.textContent = msg.trashBack || "Back";
  composerImgBtn.title = msg.addImageTip || "Add image (or paste Ctrl+V)";
  snLightboxCopyBtn.title = msg.copyImgTip || "Copy image";
  trashMode = !!msg.trashMode;
  syncModeVisibility();

  const incomingData = msg.data || { notes: [], trash: [] };
  const incomingNotes = Array.isArray(incomingData.notes) ? incomingData.notes : [];
  const incomingTrash = Array.isArray(incomingData.trash) ? incomingData.trash : [];
  const incomingJson = JSON.stringify({ notes: incomingNotes, trash: incomingTrash });
  if (incomingJson !== lastSerialized) {
    lastSerialized = incomingJson;
    notes = incomingNotes;
    trash = incomingTrash;
  }
  renderNotes();
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}
