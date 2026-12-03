; ========================================================
; QuickNote.ahk - Ghi chú nổi (WebView2 Sticky Note)
; ========================================================
global SN_PickingFile := false
global SN_PopoutMap := Map()
global SN_ShuttingDown := false
global SN_IconBig := 0
global SN_IconSmall := 0

SN_SetPropStoreStr(pStore, pid, val) {
    if (val = "")
        return
    pkey := Buffer(20, 0)
    DllCall("Ole32\CLSIDFromString", "WStr", "{9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3}", "Ptr", pkey.Ptr, "Int")
    NumPut("UInt", pid, pkey, 16)
    propVar := Buffer(24, 0)
    NumPut("UShort", 31, propVar, 0) ; VT_LPWSTR
    NumPut("Ptr", StrPtr(val), propVar, 8)
    try ComCall(6, pStore, "Ptr", pkey.Ptr, "Ptr", propVar.Ptr, "Int") ; SetValue
}

SN_SetWindowAppId(hwnd, appId, icoPath := "", displayName := "", relaunchCmd := "") {
    if (!hwnd || appId = "")
        return false
    iidStore := Buffer(16, 0)
    if (DllCall("Ole32\CLSIDFromString", "WStr", "{886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99}", "Ptr", iidStore.Ptr, "Int") < 0)
        return false
    pStore := 0
    hr := DllCall("Shell32\SHGetPropertyStoreForWindow", "Ptr", hwnd, "Ptr", iidStore.Ptr, "Ptr*", &pStore, "Int")
    if (hr < 0 || !pStore)
        return false
    SN_SetPropStoreStr(pStore, 5, appId)       ; PKEY_AppUserModel_ID
    SN_SetPropStoreStr(pStore, 2, relaunchCmd) ; PKEY_AppUserModel_RelaunchCommand
    SN_SetPropStoreStr(pStore, 3, icoPath)     ; PKEY_AppUserModel_RelaunchIconResource
    SN_SetPropStoreStr(pStore, 4, displayName) ; PKEY_AppUserModel_RelaunchDisplayNameResource
    ok := false
    try {
        ComCall(7, pStore, "Int") ; Commit
        ok := true
    }
    ObjRelease(pStore)
    return ok
}

SN_EnsureGdiplus() {
    static gdipToken := 0
    if (!gdipToken) {
        si := Buffer(24, 0)
        NumPut("UInt", 1, si, 0)
        if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &gdipToken, "Ptr", si.Ptr, "Ptr", 0) != 0)
            return false
    }
    return true
}

SN_DrawStickyNoteBitmap(size) {
    if (!SN_EnsureGdiplus())
        return 0
    pBitmap := 0
    if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", size, "Int", size, "Int", 0, "UInt", 0x26200A, "Ptr", 0, "Ptr*", &pBitmap) != 0 || !pBitmap)
        return 0
    pGraphics := 0
    if (DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics) != 0 || !pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return 0
    }
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4) ; HighQuality
    scale := size / 21.0
    cx := (size / 2.0) - (1.5 * scale)
    cy := size / 2.0
    DrawQTNotePlusVectorIcon(pGraphics, cx, cy, scale, 0xFFFBBF24)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    return pBitmap
}

SN_CreateStickyNoteIcon(size := 32) {
    pBitmap := SN_DrawStickyNoteBitmap(size)
    if (!pBitmap)
        return 0
    hIcon := 0
    DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", pBitmap, "Ptr*", &hIcon)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    return hIcon
}

SN_EnsureStickyNoteIcoFile() {
    icoPath := GetStickyNoteDataDir() . "\quicknote.ico"
    pBitmap := SN_DrawStickyNoteBitmap(48)
    if (!pBitmap)
        return FileExist(icoPath) ? icoPath : ""
    pStream := 0
    if (DllCall("Ole32\CreateStreamOnHGlobal", "Ptr", 0, "Int", 1, "Ptr*", &pStream, "Int") < 0 || !pStream) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return ""
    }
    clsidPng := Buffer(16, 0)
    DllCall("Ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsidPng.Ptr, "Int")
    hr := DllCall("gdiplus\GdipSaveImageToStream", "Ptr", pBitmap, "Ptr", pStream, "Ptr", clsidPng.Ptr, "Ptr", 0, "Int")
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    if (hr != 0) {
        ObjRelease(pStream)
        return ""
    }
    hMem := 0
    DllCall("Ole32\GetHGlobalFromStream", "Ptr", pStream, "Ptr*", &hMem)
    pngSize := DllCall("GlobalSize", "Ptr", hMem, "UPtr")
    pPng := DllCall("GlobalLock", "Ptr", hMem, "Ptr")
    if (pPng && pngSize > 0) {
        hdr := Buffer(22, 0)
        NumPut("UShort", 0, "UShort", 1, "UShort", 1, hdr, 0) ; ICONDIR
        NumPut("UChar", 48, "UChar", 48, "UChar", 0, "UChar", 0, "UShort", 1, "UShort", 32, hdr, 6)
        NumPut("UInt", pngSize, "UInt", 22, hdr, 14)
        tmpPath := icoPath . ".tmp"
        try {
            if (FileExist(tmpPath))
                FileDelete(tmpPath)
            f := FileOpen(tmpPath, "w")
            f.RawWrite(hdr, 22)
            f.RawWrite(pPng, pngSize)
            f.Close()
            FileMove(tmpPath, icoPath, 1)
        }
    }
    if (pPng)
        DllCall("GlobalUnlock", "Ptr", hMem)
    ObjRelease(pStream)
    return FileExist(icoPath) ? icoPath : ""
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
    if (!SN_DecodeDataUrlBase64(dataUrl, &buf, &byteLen))
        return false
    if (!SN_EnsureGdiplus())
        return false
    isPngData := !!RegExMatch(dataUrl, "i)^data:image/png;")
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
    if (!pDib) {
        DllCall("GlobalFree", "Ptr", hDib)
        DllCall("DeleteObject", "Ptr", hBitmap)
        return false
    }
    NumPut("UInt", 40, "Int", w, "Int", h, "UShort", 1, "UShort", 32, "UInt", 0, "UInt", imgSize, pDib, 0)
    hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    DllCall("GetDIBits", "Ptr", hdc, "Ptr", hBitmap, "UInt", 0, "UInt", h, "Ptr", pDib + 40, "Ptr", pDib, "UInt", 0)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
    DllCall("GlobalUnlock", "Ptr", hDib)
    DllCall("DeleteObject", "Ptr", hBitmap)

    cfPng := 0
    hPng := 0
    if (isPngData) {
        cfPng := DllCall("RegisterClipboardFormatW", "WStr", "PNG", "UInt")
        hPng := DllCall("GlobalAlloc", "UInt", 0x0042, "UPtr", byteLen, "Ptr")
        if (hPng) {
            pPng := DllCall("GlobalLock", "Ptr", hPng, "Ptr")
            if (pPng) {
                DllCall("RtlMoveMemory", "Ptr", pPng, "Ptr", buf.Ptr, "UPtr", byteLen)
                DllCall("GlobalUnlock", "Ptr", hPng)
            } else {
                DllCall("GlobalFree", "Ptr", hPng)
                hPng := 0
            }
        }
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
    if (raw = "" || !RegExMatch(raw, '[\x00-\x1F]|\\[^"\\/bfnrtu]|\\u(?![0-9a-fA-F]{4})'))
        return raw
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

SaveStickyNoteDataJson(jsonObjStr, markDirty := true) {
    fp := GetStickyNoteJsonPath()
    tmpFp := fp . ".tmp"
    try {
        if (FileExist(tmpFp))
            FileDelete(tmpFp)
        FileAppend(jsonObjStr, tmpFp, "UTF-8")
        FileMove(tmpFp, fp, 1)
        if (markDirty)
            SN_MarkBackupDirty()
    }
}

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

SN_RunZipCreate(srcDir, zipOutPath) {
    if (!DirExist(srcDir))
        return false
    items := []
    if (FileExist(srcDir . "\notes.json"))
        items.Push("notes.json")
    if (DirExist(srcDir . "\images"))
        items.Push("images")
    if (items.Length = 0)
        return false

    tmpZip := A_Temp . "\gm_sn_bk_" . A_TickCount . ".zip"
    if (FileExist(tmpZip))
        try FileDelete(tmpZip)

    ok := false
    tarExe := SN_GetTarExePath()
    if (tarExe != "") {
        itemArgs := ""
        for _, it in items
            itemArgs .= ' "' . it . '"'
        cmd := '"' . tarExe . '" -a -c -f "' . tmpZip . '" -C "' . srcDir . '"' . itemArgs
        try {
            code := RunWait(cmd, srcDir, "Hide")
            if (code = 0 && FileExist(tmpZip) && FileGetSize(tmpZip) > 0)
                ok := true
        }
    }

    if (!ok) {
        if (FileExist(tmpZip))
            try FileDelete(tmpZip)
        psItems := ""
        for idx, it in items
            psItems .= (idx > 1 ? "," : "") . "'" . StrReplace(srcDir . "\" . it, "'", "''") . "'"
        psZip := StrReplace(tmpZip, "'", "''")
        q := Chr(39)
        psCmd := 'powershell -NoProfile -ExecutionPolicy Bypass -Command "Compress-Archive -Path ' . psItems . ' -DestinationPath ' . q . psZip . q . ' -Force"'
        try {
            code := RunWait(psCmd, srcDir, "Hide")
            if (code = 0 && FileExist(tmpZip) && FileGetSize(tmpZip) > 0)
                ok := true
        }
    }

    if (!ok)
        return false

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
    if (SN_RunZipCreate(GetStickyNoteDataDir(), destZip)) {
        SN_BackupDirty := false
        SN_RecordBackupMetadata(destZip)
        if (SN_WebReady && IsObject(SN_WV))
            PushStickyNoteState()
    }
}

SN_FlushPendingBackup() {
    global SN_BackupDirty, SN_BackupAuto, SN_BackupDir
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
    if (SN_RunZipCreate(GetStickyNoteDataDir(), out)) {
        SN_BackupDirty := false
        SN_RecordBackupMetadata(out)
        PushStickyNoteState()
        SN_PostBackupToast(L("SN_BackupOkToast"), false)
    } else {
        SN_PostBackupToast(L("SN_BackupErrToast"), true)
    }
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
    if (SN_RunZipCreate(GetStickyNoteDataDir(), destZip)) {
        SN_BackupDirty := false
        SN_RecordBackupMetadata(destZip)
        PushStickyNoteState()
        SN_PostBackupToast(L("SN_BackupOkToast"), false)
    } else {
        PushStickyNoteState()
        SN_PostBackupToast(L("SN_BackupErrToast"), true)
    }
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

SN_FindJsonArrayBounds(jsonStr, keyName, &arrStart, &arrEnd) {
    arrStart := 0, arrEnd := 0
    if (!RegExMatch(jsonStr, '"' . keyName . '"\s*:\s*\[', &m))
        return false
    arrStart := m.Pos + m.Len - 1
    len := StrLen(jsonStr)
    inStr := false, esc := false, depth := 0
    pos := arrStart
    while (pos <= len) {
        ch := SubStr(jsonStr, pos, 1)
        if (inStr) {
            if (esc)
                esc := false
            else if (ch = "\")
                esc := true
            else if (ch = '"')
                inStr := false
        } else {
            if (ch = '"')
                inStr := true
            else if (ch = "[" || ch = "{")
                depth += 1
            else if (ch = "]" || ch = "}") {
                depth -= 1
                if (depth = 0 && ch = "]") {
                    arrEnd := pos
                    return true
                }
            }
        }
        pos += 1
    }
    return false
}

SN_ExtractNotesArrayFromData(dataJson) {
    if (SN_FindJsonArrayBounds(dataJson, "notes", &s, &e))
        return SubStr(dataJson, s, e - s + 1)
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
    nowMs := DateDiff(A_NowUTC, "19700101000000", "Seconds") * 1000 + Mod(A_TickCount, 1000)
    colorIdx := 0
    if (SN_FindJsonArrayBounds(dataJson, "notes", &arrStart, &arrEnd)) {
        inner := Trim(SubStr(dataJson, arrStart + 1, arrEnd - arrStart - 1), " `t`r`n")
        if (inner != "" && RegExMatch(inner, '^\{\s*.*?"color"\s*:\s*(\d+)', &cm))
            colorIdx := Mod(Integer(cm[1]) + 1, 4)
        newItem := '{"id":"n' . nowMs . '","updatedAt":' . nowMs . ',"text":"' . EscapeJsonStr(trimmed) . '","color":' . colorIdx . '}'
        updatedJson := SubStr(dataJson, 1, arrStart) . newItem . (inner != "" ? "," : "") . SubStr(dataJson, arrStart + 1)
    } else {
        newItem := '{"id":"n' . nowMs . '","updatedAt":' . nowMs . ',"text":"' . EscapeJsonStr(trimmed) . '","color":0}'
        updatedJson := '{"notes":[' . newItem . '],"trash":[]}'
    }

    SaveStickyNoteDataJson(updatedJson)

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
    if (!SN_EnsureGdiplus())
        return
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
    if (!SN_EnsureGdiplus())
        return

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
        SaveStickyNoteWinState()
        if (SN_WebReady)
            PushStickyNoteState()
        if (SN_AutoHide)
            SetTimer(CheckStickyNoteFocus, 90)
        return
    }

    SN_WebReady := false
    SN_Collapsed := false
    SN_TrashOpen := false
    SN_SettingsOpen := false
    toolOpt := SN_AutoHide ? "+ToolWindow " : ""
    g := Gui((SN_Pinned ? "+AlwaysOnTop " : "") . "-Caption +Resize " . toolOpt . "+MinSize420x42", L("SN_Title"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    SN_Gui := g
    SN_Hwnd := g.Hwnd
    icoFile := SN_EnsureStickyNoteIcoFile()
    relaunchCmd := A_IsCompiled
        ? ('"' . A_ScriptFullPath . '" /quicknote')
        : ('"' . A_AhkPath . '" "' . A_ScriptFullPath . '" /quicknote')
    SN_SetWindowAppId(SN_Hwnd, "GestureMouse.QuickNote", icoFile, "Quick Note", relaunchCmd)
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
    SaveStickyNoteWinState()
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
    PushStickyNoteState("flags")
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
    PushStickyNoteState("flags")
}

ToggleStickyNoteView(*) {
    global SN_ViewMode, SN_TrashOpen, SN_SettingsOpen
    SN_TrashOpen := false
    SN_SettingsOpen := false
    SN_ViewMode := (SN_ViewMode = "card") ? "list" : "card"
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    PushStickyNoteState("flags")
}

ToggleStickyNoteTrash(*) {
    global SN_TrashOpen, SN_SettingsOpen
    SN_TrashOpen := !SN_TrashOpen
    if (SN_TrashOpen)
        SN_SettingsOpen := false
    PushStickyNoteState("flags")
}

ToggleStickyNoteSettings(*) {
    global SN_SettingsOpen, SN_TrashOpen
    SN_SettingsOpen := !SN_SettingsOpen
    if (SN_SettingsOpen)
        SN_TrashOpen := false
    PushStickyNoteState(SN_SettingsOpen ? "settings" : "flags")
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
    PushStickyNoteState("flags")
}

OnStickyNoteWebReady(wv) {
    wv.SetVirtualHostNameToFolderMapping("sn-images.local", GetStickyNoteImagesDir(), 1)
    wv.NavigateToString(GetStickyNoteHtml())
}

OnStickyNoteWebMessage(jsonStr) {
    global SN_Hwnd, SN_WV, SN_Collapsed, SN_LastExpandedH, SN_WebReady, SN_TrashOpen, SN_SettingsOpen, SN_UserResized, SN_AutoSizing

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
        case "toggleSettings":
            ToggleStickyNoteSettings()
        case "closeSettings":
            SN_SettingsOpen := false
        case "backupNow":
            SN_BackupNow()
        case "restoreBackup":
            SN_RestoreBackup()
        case "chooseBackupDir":
            SN_SelectBackupDir()
        case "quickSetupCloud":
            SN_QuickSetupCloudBackup(SN_ExtractRawJsonStr(jsonStr, "kind"), SN_ExtractRawJsonStr(jsonStr, "root"))
        case "openLastBackupFolder":
            SN_OpenLastBackupFolder()
        case "toggleAutoBackup":
            SN_ToggleAutoBackup(JsonGetBool(jsonStr, "enabled"))
        case "toggleAutoColor":
            global SN_AutoColor
            SN_AutoColor := JsonGetBool(jsonStr, "enabled")
            SaveStickyNoteWinState()
            PushStickyNoteState("flags")
            SyncAllStickyNotePopouts()
        case "openPopout":
            nid := SN_ExtractRawJsonStr(jsonStr, "noteId")
            if (nid != "")
                OpenStickyNotePopout(nid)
        case "toggleCollapse":
            ToggleStickyNoteCollapse()
        case "closeWindow":
            HideStickyNote()
        case "saveData":
            enc := SN_ExtractRawJsonStr(jsonStr, "dataEnc")
            dj := (enc != "") ? QT_UrlDecode(enc) : SN_ExtractRawJsonStr(jsonStr, "dataJson")
            dj := Trim(dj, " `t`r`n")
            if (SubStr(dj, 1, 1) = "{") {
                SaveStickyNoteDataJson(SN_SanitizeJsonRaw(dj))
                SyncAllStickyNotePopouts()
            }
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
            if (RegExMatch(u, "i)^https?://"))
                try Run(u)
        case "saveImage":
            fn := SN_ExtractRawJsonStr(jsonStr, "fileName")
            du := SN_ExtractRawJsonStr(jsonStr, "dataUrl")
            if (fn != "" && du != "" && SN_SaveImageFromDataUrl(fn, du) && IsObject(SN_WV))
                try SN_WV.PostWebMessageAsJson('{"type":"saveImageDone","fileName":"' . EscapeJsonStr(fn) . '"}')
        case "gcImages":
            keep := SN_ExtractRawJsonStr(jsonStr, "keep")
            SN_GcStickyNoteImages(keep)
    }
}

PushStickyNoteState(mode := "full") {
    global SN_WV, SN_WebReady, SN_ViewMode, SN_TrashOpen, SN_SettingsOpen, SN_Pinned, SN_AutoHide, SN_AutoColor, SN_Collapsed
    global SN_BackupAuto, SN_BackupDir, SN_BackupLastTime, SN_BackupLastFile, SN_BackupLastSize, SN_BackupLastNotes, SN_BackupLastImages
    global CurrentLang
    static cachedGdList := "", cachedOdList := "", cloudScanned := false, lastSentLang := ""
    if (!SN_WebReady || !IsObject(SN_WV))
        return
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    if (mode = "flags") {
        patch := '{"type":"statePatch"'
            . ',"dark":' . (isDark ? "true" : "false")
            . ',"pinned":' . (SN_Pinned ? "true" : "false")
            . ',"autoHide":' . (SN_AutoHide ? "true" : "false")
            . ',"autoColor":' . (SN_AutoColor ? "true" : "false")
            . ',"collapsed":' . (SN_Collapsed ? "true" : "false")
            . ',"viewMode":"' . EscapeJsonStr(SN_ViewMode) . '"'
            . ',"trashMode":' . (SN_TrashOpen ? "true" : "false")
            . ',"settingsMode":' . (SN_SettingsOpen ? "true" : "false")
            . '}'
        try SN_WV.PostWebMessageAsJson(patch)
        return
    }
    SN_BackfillLastBackupMetadata()
    dataJson := LoadStickyNoteDataJson()
    if (!cloudScanned || mode = "settings" || mode = "full") {
        cachedGdList := SN_GetAllGoogleDriveAccounts()
        cachedOdList := SN_GetAllOneDriveAccounts()
        cloudScanned := true
    }
    gdList := cachedGdList
    odList := cachedOdList
    bkInfo := SN_GetBackupAccountInfo(SN_BackupDir, gdList, odList)
    cloudArrJson := "["
    firstCloud := true
    for _, acc in gdList {
        cloudArrJson .= (firstCloud ? "" : ",") . '{"kind":"gdrive","root":"' . EscapeJsonStr(acc.root) . '","drive":"' . EscapeJsonStr(acc.drive) . '","email":"' . EscapeJsonStr(acc.email) . '"}'
        firstCloud := false
    }
    for _, acc in odList {
        cloudArrJson .= (firstCloud ? "" : ",") . '{"kind":"onedrive","root":"' . EscapeJsonStr(acc.root) . '","drive":"","email":"' . EscapeJsonStr(acc.email) . '"}'
        firstCloud := false
    }
    cloudArrJson .= "]"
    includeI18n := (mode = "full" || CurrentLang != lastSentLang)
    if (includeI18n)
        lastSentLang := CurrentLang
    payload := '{"type":"state"'
        . ',"lang":"' . EscapeJsonStr(CurrentLang) . '"'
        . ',"dark":' . (isDark ? "true" : "false")
        . ',"pinned":' . (SN_Pinned ? "true" : "false")
        . ',"autoHide":' . (SN_AutoHide ? "true" : "false")
        . ',"autoColor":' . (SN_AutoColor ? "true" : "false")
        . ',"collapsed":' . (SN_Collapsed ? "true" : "false")
        . ',"viewMode":"' . EscapeJsonStr(SN_ViewMode) . '"'
        . ',"trashMode":' . (SN_TrashOpen ? "true" : "false")
        . ',"settingsMode":' . (SN_SettingsOpen ? "true" : "false")
        . ',"backupAuto":' . (SN_BackupAuto ? "true" : "false")
        . ',"backupDir":"' . EscapeJsonStr(SN_BackupDir) . '"'
        . ',"backupLastTime":"' . EscapeJsonStr(SN_BackupLastTime) . '"'
        . ',"backupLastFile":"' . EscapeJsonStr(SN_BackupLastFile) . '"'
        . ',"backupLastSize":"' . EscapeJsonStr(SN_BackupLastSize) . '"'
        . ',"backupLastNotes":' . SN_BackupLastNotes
        . ',"backupLastImages":' . SN_BackupLastImages
        . ',"hasGDrive":' . (gdList.Length > 0 ? "true" : "false")
        . ',"hasOneDrive":' . (odList.Length > 0 ? "true" : "false")
        . ',"cloudAccounts":' . cloudArrJson
        . ',"backupKind":"' . EscapeJsonStr(bkInfo.kind) . '"'
        . ',"backupProvider":"' . EscapeJsonStr(bkInfo.provider) . '"'
        . ',"backupEmail":"' . EscapeJsonStr(bkInfo.email) . '"'
        . ',"backupSub":"' . EscapeJsonStr(bkInfo.sub) . '"'
    if (includeI18n) {
        payload .= ',"title":"' . EscapeJsonStr(L("SN_ShortTitle")) . '"'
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
        . ',"cardPopout":"' . EscapeJsonStr(L("SN_CardPopout")) . '"'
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
        . ',"settingsMenu":"' . EscapeJsonStr(L("SN_SettingsMenu")) . '"'
        . ',"settingsTitle":"' . EscapeJsonStr(L("SN_SettingsTitle")) . '"'
        . ',"settingsBack":"' . EscapeJsonStr(L("SN_SettingsBack")) . '"'
        . ',"backupManualTitle":"' . EscapeJsonStr(L("SN_BackupManualTitle")) . '"'
        . ',"backupManualDesc":"' . EscapeJsonStr(L("SN_BackupManualDesc")) . '"'
        . ',"backupNowBtn":"' . EscapeJsonStr(L("SN_BackupNowBtn")) . '"'
        . ',"restoreBtn":"' . EscapeJsonStr(L("SN_RestoreBtn")) . '"'
        . ',"backupAutoTitle":"' . EscapeJsonStr(L("SN_BackupAutoTitle")) . '"'
        . ',"backupAutoDesc":"' . EscapeJsonStr(L("SN_BackupAutoDesc")) . '"'
        . ',"backupAutoToggle":"' . EscapeJsonStr(L("SN_BackupAutoToggle")) . '"'
        . ',"appearanceTitle":"' . EscapeJsonStr(L("SN_AppearanceTitle")) . '"'
        . ',"autoColorToggle":"' . EscapeJsonStr(L("SN_AutoColorToggle")) . '"'
        . ',"autoColorDesc":"' . EscapeJsonStr(L("SN_AutoColorDesc")) . '"'
        . ',"backupFolderLbl":"' . EscapeJsonStr(L("SN_BackupFolderLbl")) . '"'
        . ',"backupFolderEmpty":"' . EscapeJsonStr(L("SN_BackupFolderEmpty")) . '"'
        . ',"backupChooseBtn":"' . EscapeJsonStr(L("SN_BackupChooseBtn")) . '"'
        . ',"backupLastLbl":"' . EscapeJsonStr(L("SN_BackupLastLbl")) . '"'
        . ',"backupNever":"' . EscapeJsonStr(L("SN_BackupNever")) . '"'
        . ',"backupQuickGDrive":"' . EscapeJsonStr(L("SN_BackupQuickGDrive")) . '"'
        . ',"backupQuickOneDrive":"' . EscapeJsonStr(L("SN_BackupQuickOneDrive")) . '"'
        . ',"backupChangeBtn":"' . EscapeJsonStr(L("SN_BackupChangeBtn")) . '"'
        . ',"driveGuideTitle":"' . EscapeJsonStr(L("SN_DriveGuideTitle")) . '"'
        . ',"driveGuideStep1":"' . EscapeJsonStr(L("SN_DriveGuideStep1")) . '"'
        . ',"driveGuideLink":"' . EscapeJsonStr(L("SN_DriveGuideLink")) . '"'
        . ',"driveGuideStep2":"' . EscapeJsonStr(L("SN_DriveGuideStep2")) . '"'
        . ',"driveGuideStep3":"' . EscapeJsonStr(L("SN_DriveGuideStep3")) . '"'
        . ',"backupAccountLbl":"' . EscapeJsonStr(L("SN_BackupAccountLbl")) . '"'
        . ',"backupOtherFolder":"' . EscapeJsonStr(L("SN_BackupOtherFolder")) . '"'
        . ',"backupOpenFolder":"' . EscapeJsonStr(L("SN_BackupOpenFolder")) . '"'
        . ',"backupNotesUnit":"' . EscapeJsonStr(L("SN_BackupNotesUnit")) . '"'
        . ',"backupImagesUnit":"' . EscapeJsonStr(L("SN_BackupImagesUnit")) . '"'
    }
    payload .= ',"data":' . dataJson . '}'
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
    SN_IsVisible := false
    CaptureStickyNoteGeometry()
    SaveStickyNoteWinState()
    if (IsObject(SN_WV))
        SN_WV.SetVisible(false)
    if (IsObject(SN_Gui))
        SN_Gui.Hide()
}

SN_GetSharedCtxMenuCss() {
    return '
(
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
)'
}

SN_GetSharedRichTextJs() {
    return '
(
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
  const lines = (text || "").replace(/\r\n?/g, "\n").split("\n");
  return lines.map(l => l.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")).join("<br>");
}
function insertPlainTextAtCaret(editorEl, rawText) {
  if (!editorEl) return;
  editorEl.focus({ preventScroll: true });
  const norm = (rawText || "").replace(/\r\n?/g, "\n");
  const html = norm.split("\n").map(l => l.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")).join("<br>");
  const sel = window.getSelection();
  if (sel && sel.rangeCount > 0) {
    const markerId = "_sn_paste_m_" + Date.now();
    const ok = document.execCommand("insertHTML", false, html + '<span id="' + markerId + '"></span>');
    const marker = document.getElementById(markerId);
    if (marker) {
      marker.scrollIntoView({ block: "nearest", inline: "nearest" });
      const r = document.createRange();
      r.setStartBefore(marker);
      r.collapse(true);
      sel.removeAllRanges();
      sel.addRange(r);
      marker.remove();
    } else if (!ok) {
      document.execCommand("insertText", false, norm);
    }
  } else {
    document.execCommand("insertText", false, norm);
  }
  editorEl.dispatchEvent(new Event("input", { bubbles: true }));
}
function placeCaretAtPoint(containerEl, x, y) {
  if (!containerEl) return;
  const sel = window.getSelection();
  if (!sel) return;
  let range = null;
  if (typeof document.caretRangeFromPoint === "function" && Number.isFinite(x) && Number.isFinite(y)) {
    try {
      const r = document.caretRangeFromPoint(x, y);
      if (r && containerEl.contains(r.startContainer)) range = r;
    } catch {}
  }
  if (!range) {
    range = document.createRange();
    range.selectNodeContents(containerEl);
    range.collapse(false);
  }
  sel.removeAllRanges();
  sel.addRange(range);
}
function getCaretOffsets(containerEl) {
  if (!containerEl) return null;
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0) return null;
  const range = sel.getRangeAt(0);
  if (!containerEl.contains(range.startContainer) || !containerEl.contains(range.endContainer)) return null;
  const measurePoint = (targetNode, targetOffset) => {
    let total = 0;
    let done = false;
    const walk = (node) => {
      if (done) return;
      if (node === targetNode) {
        if (node.nodeType === Node.TEXT_NODE) {
          total += targetOffset;
          done = true;
          return;
        }
        const kids = node.childNodes;
        for (let i = 0; i < targetOffset && i < kids.length; i++) {
          walk(kids[i]);
          if (done) return;
        }
        done = true;
        return;
      }
      if (node.nodeType === Node.TEXT_NODE) {
        total += node.nodeValue ? node.nodeValue.length : 0;
        return;
      }
      if (node.nodeType === Node.ELEMENT_NODE) {
        const tag = node.tagName;
        if (tag === "BR") {
          total += 1;
          return;
        }
        const isBlock = (tag === "DIV" || tag === "P" || tag === "LI");
        if (isBlock && node !== containerEl && node.previousSibling) {
          total += 1;
        }
        const kids = node.childNodes;
        for (let i = 0; i < kids.length; i++) {
          walk(kids[i]);
          if (done) return;
        }
      }
    };
    walk(containerEl);
    return total;
  };
  return {
    start: measurePoint(range.startContainer, range.startOffset),
    end: measurePoint(range.endContainer, range.endOffset)
  };
}
function restoreCaretOffsets(containerEl, offsets) {
  if (!containerEl || !offsets) return;
  const sel = window.getSelection();
  if (!sel) return;
  const targetStart = Math.max(0, Number(offsets.start) || 0);
  const targetEnd = Math.max(targetStart, Number(offsets.end) || targetStart);
  let pos = 0;
  let startPt = null;
  let endPt = null;
  const resolvePoint = (node) => {
    if (startPt && endPt) return;
    if (node.nodeType === Node.TEXT_NODE) {
      const len = node.nodeValue ? node.nodeValue.length : 0;
      if (!startPt && pos + len >= targetStart) startPt = { node, offset: targetStart - pos };
      if (!endPt && pos + len >= targetEnd) endPt = { node, offset: targetEnd - pos };
      pos += len;
      return;
    }
    if (node.nodeType === Node.ELEMENT_NODE) {
      const tag = node.tagName;
      if (tag === "BR") {
        const parent = node.parentNode;
        const idx = Array.prototype.indexOf.call(parent.childNodes, node);
        if (!startPt && pos === targetStart) startPt = { node: parent, offset: idx };
        if (!endPt && pos === targetEnd) endPt = { node: parent, offset: idx };
        pos += 1;
        if (!startPt && pos === targetStart) startPt = { node: parent, offset: idx + 1 };
        if (!endPt && pos === targetEnd) endPt = { node: parent, offset: idx + 1 };
        return;
      }
      const isBlock = (tag === "DIV" || tag === "P" || tag === "LI");
      if (isBlock && node !== containerEl && node.previousSibling) {
        if (!startPt && pos === targetStart) startPt = { node, offset: 0 };
        if (!endPt && pos === targetEnd) endPt = { node, offset: 0 };
        pos += 1;
      }
      const kids = node.childNodes;
      for (let i = 0; i < kids.length; i++) {
        resolvePoint(kids[i]);
        if (startPt && endPt) return;
      }
    }
  };
  resolvePoint(containerEl);
  const range = document.createRange();
  if (startPt) {
    range.setStart(startPt.node, startPt.offset);
    if (endPt) range.setEnd(endPt.node, endPt.offset);
    else range.collapse(true);
  } else {
    range.selectNodeContents(containerEl);
    range.collapse(false);
  }
  sel.removeAllRanges();
  sel.addRange(range);
}
)'
}

SN_GetSharedKeepThumbsCss() {
    return '
(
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
.thumb-item img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: center 22%;
  transition: transform 0.16s ease;
}
.thumb-item:hover img { transform: scale(1.02); }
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
)'
}

SN_GetSharedImageJs() {
    return '
(
const pendingImgUrls = Object.create(null);
function getNoteImgSrc(fileName) {
  return pendingImgUrls[fileName] || ("https://sn-images.local/" + encodeURIComponent(fileName));
}
function hasNoteContent(n) {
  return !!n && (((n.text || "").trim() !== "") || (Array.isArray(n.images) && n.images.length > 0));
}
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
function buildKeepThumbsDom(container, images, editable, onRemove, maxPerRow, onImgClick, onImgLoad) {
  container.innerHTML = "";
  if (!Array.isArray(images) || images.length === 0) return;
  const rowSizes = getKeepRowSizes(images.length, maxPerRow || 3);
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
      if (onImgLoad) img.addEventListener("load", onImgLoad);
      if (onImgClick) {
        img.addEventListener("click", (e) => {
          e.stopPropagation();
          onImgClick(images, idx);
        });
      }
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
)'
}

SN_GetSharedLightboxCss() {
    return '
(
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
.sn-lightbox-counter {
  position: absolute;
  top: 12px;
  left: 12px;
  z-index: 2;
  padding: 4px 10px;
  border-radius: 999px;
  background: rgba(0, 0, 0, 0.45);
  color: rgba(255, 255, 255, 0.92);
  font-size: 11px;
  font-weight: 600;
  letter-spacing: 0.2px;
  user-select: none;
  display: none;
}
.sn-lightbox.has-multi .sn-lightbox-counter { display: block; }
.sn-lightbox-nav {
  position: absolute;
  top: 50%;
  transform: translateY(-50%);
  z-index: 2;
  width: 32px;
  height: 32px;
  border-radius: 50%;
  border: none;
  background: rgba(255,255,255,0.16);
  color: #fff;
  cursor: pointer;
  display: none;
  align-items: center;
  justify-content: center;
  padding: 0;
  transition: background 0.14s ease, transform 0.14s ease;
}
.sn-lightbox.has-multi .sn-lightbox-nav { display: flex; }
.sn-lightbox-nav:hover { background: rgba(255,255,255,0.3); }
.sn-lightbox-nav.prev { left: 10px; }
.sn-lightbox-nav.next { right: 10px; }
.sn-lightbox-nav svg { width: 16px; height: 16px; }
)'
}

SN_GetSharedLightboxHtml() {
    return '
(
<div class="sn-lightbox" id="snLightbox">
  <div class="sn-lightbox-counter" id="snLightboxCounter"></div>
  <div class="sn-lightbox-actions">
    <button type="button" class="sn-lightbox-btn" id="snLightboxCopyBtn" title="Copy image"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg></button>
    <button type="button" class="sn-lightbox-btn" id="snLightboxClose">&times;</button>
  </div>
  <button type="button" class="sn-lightbox-nav prev" id="snLightboxPrev"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><polyline points="15 18 9 12 15 6"/></svg></button>
  <img id="snLightboxImg" alt="" />
  <button type="button" class="sn-lightbox-nav next" id="snLightboxNext"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><polyline points="9 18 15 12 9 6"/></svg></button>
</div>
)'
}

SN_GetSharedLightboxJs() {
    return '
(
const snLightbox = document.getElementById("snLightbox");
const snLightboxImg = document.getElementById("snLightboxImg");
const snLightboxCounter = document.getElementById("snLightboxCounter");
const snLightboxPrev = document.getElementById("snLightboxPrev");
const snLightboxNext = document.getElementById("snLightboxNext");
const snLightboxCopyBtn = document.getElementById("snLightboxCopyBtn");
const snLightboxClose = document.getElementById("snLightboxClose");
let lightboxCopyTimer = 0;
let lightboxImages = [];
let lightboxIndex = 0;
const COPY_ICON_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>';
const CHECK_ICON_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>';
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
function renderLightboxImage() {
  if (!lightboxImages.length) return;
  const fn = lightboxImages[lightboxIndex] || "";
  const src = getNoteImgSrc(fn);
  if (!src) return;
  clearTimeout(lightboxCopyTimer);
  snLightboxCopyBtn.classList.remove("copied");
  snLightboxCopyBtn.innerHTML = COPY_ICON_SVG;
  snLightboxImg.dataset.fn = fn;
  snLightboxImg.src = src;
  const multi = lightboxImages.length > 1;
  snLightbox.classList.toggle("has-multi", multi);
  snLightboxCounter.textContent = multi ? ((lightboxIndex + 1) + " / " + lightboxImages.length) : "";
}
function openLightbox(imagesOrSrc, indexOrFn) {
  if (Array.isArray(imagesOrSrc)) {
    lightboxImages = imagesOrSrc.slice();
    const len = lightboxImages.length;
    if (!len) return;
    lightboxIndex = Math.max(0, Math.min(len - 1, Number(indexOrFn) || 0));
    renderLightboxImage();
    snLightbox.classList.add("open");
    return;
  }
  if (!imagesOrSrc) return;
  lightboxImages = [];
  lightboxIndex = 0;
  snLightbox.classList.remove("has-multi");
  snLightboxCounter.textContent = "";
  snLightboxCopyBtn.classList.remove("copied");
  snLightboxCopyBtn.innerHTML = COPY_ICON_SVG;
  snLightboxImg.dataset.fn = indexOrFn || "";
  snLightboxImg.src = imagesOrSrc;
  snLightbox.classList.add("open");
}
function stepLightbox(delta) {
  const len = lightboxImages.length;
  if (len <= 1) return;
  lightboxIndex = (lightboxIndex + delta + len) % len;
  renderLightboxImage();
}
function closeLightbox() {
  snLightbox.classList.remove("open", "has-multi");
  snLightboxImg.src = "";
  lightboxImages = [];
  lightboxIndex = 0;
  snLightboxCounter.textContent = "";
}
snLightboxPrev.addEventListener("click", (e) => {
  e.stopPropagation();
  stepLightbox(-1);
});
snLightboxNext.addEventListener("click", (e) => {
  e.stopPropagation();
  stepLightbox(1);
});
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
)'
}

SN_GetSharedNoteEditorJs() {
    return '
(
function createNoteEditorSession(opts) {
  const note = opts.note;
  const hostEl = opts.hostEl;
  const viewEl = opts.viewEl;
  const scrollEl = opts.scrollEl || null;
  if (!note || !hostEl || !viewEl) return null;

  const snapOf = (n) => (n.text || "") + "\0" + (n.html || "") + "\0" + JSON.stringify(n.images || []);
  let beforeSnap = snapOf(note);
  const prevScroll = scrollEl ? (scrollEl.scrollTop || opts.fallbackScrollTop || 0) : 0;

  viewEl.style.display = "none";
  const editor = document.createElement("div");
  editor.className = opts.editorClass || "note-editor";
  editor.contentEditable = "true";
  editor.spellcheck = false;
  editor.innerHTML = (note.html && hasRichFormatting(note.html))
    ? sanitizeRichHtml(note.html)
    : plainTextToEditHtml(note.text || "");

  if (opts.beforeEl && opts.beforeEl.parentNode === hostEl) {
    hostEl.insertBefore(editor, opts.beforeEl);
  } else {
    hostEl.appendChild(editor);
  }

  const syncCaret = () => {
    const off = getCaretOffsets(editor);
    if (off) {
      editor._savedCaret = off;
      if (opts.onCaretChange) opts.onCaretChange(off);
    }
  };

  const applyInitialCaret = () => {
    if (!editor.isConnected) return;
    if (scrollEl && prevScroll > 0) scrollEl.scrollTop = prevScroll;
    editor.focus({ preventScroll: true });
    if (opts.savedOffsets) {
      restoreCaretOffsets(editor, opts.savedOffsets);
    } else if (opts.point && Number.isFinite(opts.point.x) && Number.isFinite(opts.point.y)) {
      placeCaretAtPoint(editor, opts.point.x, opts.point.y);
    } else {
      const sel = window.getSelection();
      if (sel) {
        const range = document.createRange();
        range.selectNodeContents(editor);
        range.collapse(false);
        sel.removeAllRanges();
        sel.addRange(range);
      }
      if (!scrollEl && opts.editorScrollTop) editor.scrollTop = opts.editorScrollTop;
    }
    syncCaret();
  };

  applyInitialCaret();
  requestAnimationFrame(() => {
    if (!editor.isConnected || session.finished) return;
    const selNow = window.getSelection();
    if (document.activeElement !== editor || !selNow || selNow.rangeCount === 0 || !editor.contains(selNow.anchorNode)) {
      applyInitialCaret();
    }
  });

  editor.addEventListener("paste", (e) => {
    const items = e.clipboardData?.items;
    if (items && opts.onImagePaste) {
      const imgFiles = [];
      for (let i = 0; i < items.length; i++) {
        if (items[i].type && items[i].type.startsWith("image/")) {
          const f = items[i].getAsFile();
          if (f) imgFiles.push(f);
        }
      }
      if (imgFiles.length > 0) {
        e.preventDefault();
        imgFiles.forEach(f => opts.onImagePaste(f));
        return;
      }
    }
    e.preventDefault();
    const txt = e.clipboardData?.getData("text/plain") || "";
    insertPlainTextAtCaret(editor, txt);
  });

  editor.addEventListener("input", () => {
    const cleanHtml = sanitizeRichHtml(editor.innerHTML);
    note.text = htmlToPlainText(cleanHtml);
    if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
    else delete note.html;
    note.updatedAt = Date.now();
    syncCaret();
    if (opts.onChange) opts.onChange(note, editor);
    if (opts.onSaveSchedule) opts.onSaveSchedule();
  });

  editor.addEventListener("keyup", syncCaret);
  editor.addEventListener("mouseup", syncCaret);
  editor.addEventListener("blur", syncCaret);
  editor.addEventListener("focus", () => {
    if (opts.onFocus) opts.onFocus(editor);
  });

  editor.addEventListener("keydown", (e) => {
    const mod = e.ctrlKey || e.metaKey;
    const k = e.key.toLowerCase();
    if (mod && !e.shiftKey && k === "b") {
      e.preventDefault();
      if (opts.onFormat) opts.onFormat("bold", editor);
    } else if (mod && !e.shiftKey && k === "i") {
      e.preventDefault();
      if (opts.onFormat) opts.onFormat("italic", editor);
    } else if (mod && !e.shiftKey && k === "u") {
      e.preventDefault();
      if (opts.onFormat) opts.onFormat("underline", editor);
    } else if (mod && e.shiftKey && k === "l") {
      e.preventDefault();
      if (opts.onFormat) opts.onFormat("insertUnorderedList", editor);
    } else if (e.key === "Escape") {
      if (opts.onEscapeBeforeClose && opts.onEscapeBeforeClose()) {
        e.preventDefault();
        e.stopPropagation();
        return;
      }
      e.stopPropagation();
      session.finish({ fromEscape: true });
    }
  });

  const session = {
    editor,
    note,
    finished: false,
    isDirty: () => (snapOf(note) !== beforeSnap),
    syncFromNote: (newNote) => {
      if (session.finished || !newNote) return;
      note.text = newNote.text || "";
      if (newNote.html) note.html = newNote.html;
      else delete note.html;
      if (Array.isArray(newNote.images)) note.images = [...newNote.images];
      else delete note.images;
      if (newNote.updatedAt) note.updatedAt = newNote.updatedAt;
      beforeSnap = snapOf(note);
      const saved = getCaretOffsets(editor);
      editor.innerHTML = (note.html && hasRichFormatting(note.html))
        ? sanitizeRichHtml(note.html)
        : plainTextToEditHtml(note.text || "");
      if (saved) restoreCaretOffsets(editor, saved);
    },
    finish: (finishOpts) => {
      if (session.finished) return;
      session.finished = true;
      const curScroll = scrollEl ? scrollEl.scrollTop : (editor.scrollTop || 0);
      if (opts.onBeforeFinish) opts.onBeforeFinish(editor);
      const isAbort = !!(finishOpts && finishOpts.abort);
      if (editor.parentNode) {
        if (!isAbort) {
          const cleanHtml = sanitizeRichHtml(editor.innerHTML);
          note.text = htmlToPlainText(cleanHtml);
          if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
          else delete note.html;
        }
        editor.remove();
      }
      const changed = !isAbort && (snapOf(note) !== beforeSnap);
      if (changed) note.updatedAt = Date.now();
      viewEl.style.display = "";
      if (opts.onFinish) opts.onFinish({ changed, empty: !hasNoteContent(note), scrollTop: curScroll, finishOpts });
      if (scrollEl && curScroll > 0) scrollEl.scrollTop = curScroll;
    }
  };
  return session;
}
)'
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
  display: flex;
  flex-direction: column;
  gap: 5px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 5px 6px 5px 10px;
  flex-shrink: 0;
  transition: border-color 0.15s ease;
}
.composer.hidden { display: none; }
.composer:focus-within { border-color: var(--accent); }
.composer-row {
  display: flex;
  align-items: flex-end;
  gap: 6px;
  width: 100%;
}
.composer-input {
  flex: 1;
  min-width: 0;
  min-height: 22px;
  max-height: 120px;
  padding: 2px 0;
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
  gap: 4px;
  flex-shrink: 0;
}
.composer.has-content {
  padding: 7px 8px 6px 10px;
  gap: 6px;
}
.composer.has-content .composer-row {
  flex-direction: column;
  align-items: stretch;
  gap: 6px;
}
.composer.has-content .composer-input {
  width: 100%;
  padding: 0;
}
.composer.has-content .composer-footer {
  width: 100%;
  justify-content: space-between;
  border-top: 1px solid var(--border);
  padding-top: 5px;
}
.composer-clear-btn {
  display: none;
  width: 22px;
  height: 22px;
  border: none;
  border-radius: 5px;
  background: transparent;
  color: var(--muted);
  font-size: 16px;
  line-height: 1;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  padding: 0;
  flex-shrink: 0;
  transition: background-color 0.12s ease, color 0.12s ease;
}
.composer.has-content .composer-clear-btn { display: inline-flex; }
.composer-clear-btn:hover { background: var(--danger-bg); color: var(--danger); }
.fmt-bar {
  display: flex;
  align-items: center;
  gap: 2px;
  flex-wrap: nowrap;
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
)' . SN_GetSharedCtxMenuCss() . '
(
.sn-ctx-fmt .fmt-btn {
  flex: 1;
  height: 26px;
}
.note-card.c0 { background: rgba(59, 130, 246, 0.08); border-color: rgba(59, 130, 246, 0.20); }
.note-card.c1 { background: rgba(16, 185, 129, 0.08); border-color: rgba(16, 185, 129, 0.20); }
.note-card.c2 { background: rgba(245, 158, 11, 0.08); border-color: rgba(245, 158, 11, 0.20); }
.note-card.c3 { background: rgba(168, 85, 247, 0.08); border-color: rgba(168, 85, 247, 0.20); }
[data-theme="dark"] .note-card.c0 { background: rgba(56, 189, 248, 0.11); border-color: rgba(56, 189, 248, 0.22); }
[data-theme="dark"] .note-card.c1 { background: rgba(52, 211, 153, 0.11); border-color: rgba(52, 211, 153, 0.22); }
[data-theme="dark"] .note-card.c2 { background: rgba(251, 191, 36, 0.11); border-color: rgba(251, 191, 36, 0.22); }
[data-theme="dark"] .note-card.c3 { background: rgba(192, 132, 252, 0.11); border-color: rgba(192, 132, 252, 0.22); }
.app.no-color .note-card { background: var(--composer-bg); border-color: var(--border); }

.note-view {
  font-size: 12px;
  line-height: 1.48;
  word-break: break-word;
  white-space: pre-wrap;
  max-height: 145px;
  overflow: hidden;
}
.note-view.is-truncated {
  -webkit-mask-image: linear-gradient(to bottom, #000 74%, transparent 100%);
  mask-image: linear-gradient(to bottom, #000 74%, transparent 100%);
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
  max-height: 220px;
  overflow-y: auto;
  padding-right: 3px;
  border: none;
  outline: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  line-height: 1.48;
  word-break: break-word;
  white-space: pre-wrap;
}
.note-editor::-webkit-scrollbar { width: 4px; }
.note-editor::-webkit-scrollbar-track { background: transparent; }
.note-editor::-webkit-scrollbar-thumb { background: var(--scroll); border-radius: 999px; }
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
.card-time {
  position: absolute;
  top: 7px;
  right: 29px;
  font-size: 10.5px;
  line-height: 18px;
  padding: 0 5px;
  border-radius: 5px;
  background: rgba(248, 250, 252, 0.86);
  backdrop-filter: blur(6px);
  color: var(--muted);
  opacity: 0;
  pointer-events: none;
  white-space: nowrap;
  z-index: 2;
  transition: opacity 0.14s ease;
}
[data-theme="dark"] .card-time {
  background: rgba(30, 32, 40, 0.86);
}
.note-card.pinned .card-time { right: 48px; }
.note-card:not(.editing):hover .card-time { opacity: 0.95; }
.note-card.has-images .card-time {
  z-index: 3;
  background: rgba(0, 0, 0, 0.42);
  color: #fff;
  padding: 0 5px;
  border-radius: 5px;
  backdrop-filter: blur(4px);
}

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
.settings-panel {
  display: none;
  flex-direction: column;
  gap: 10px;
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding-right: 2px;
}
.settings-panel.open { display: flex; }
.settings-card {
  background: var(--composer-bg);
  border: 1px solid var(--border);
  border-radius: 10px;
  padding: 12px;
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.settings-card-title {
  font-size: 12.5px;
  font-weight: 700;
  color: var(--text);
}
.settings-card-desc {
  font-size: 11.5px;
  line-height: 1.45;
  color: var(--muted);
}
.settings-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-top: 2px;
}
.settings-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  border: 1px solid var(--border);
  background: var(--hover);
  color: var(--text);
  font-family: inherit;
  font-size: 11.5px;
  font-weight: 600;
  padding: 6px 11px;
  border-radius: 7px;
  cursor: pointer;
}
.settings-btn:hover { opacity: 0.88; }
.settings-btn.primary {
  background: var(--accent);
  color: #ffffff;
  border-color: transparent;
}
.settings-btn svg { width: 13px; height: 13px; flex-shrink: 0; }
.settings-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
}
.settings-toggle {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  font-size: 12px;
  font-weight: 600;
  color: var(--text);
  cursor: pointer;
  user-select: none;
}
.settings-toggle input {
  accent-color: var(--accent);
  width: 15px;
  height: 15px;
  cursor: pointer;
}
.settings-folder-box {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  background: var(--bg);
  border: 1px solid var(--border);
  border-radius: 7px;
  padding: 6px 8px;
}
.settings-folder-text {
  font-size: 11px;
  color: var(--muted);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  flex: 1;
}
.settings-account-card {
  display: flex;
  align-items: center;
  gap: 11px;
  background: var(--bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 10px 11px;
}
.settings-service-icon {
  width: 36px;
  height: 36px;
  border-radius: 9px;
  background: var(--composer-bg);
  border: 1px solid var(--border);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}
.settings-service-icon svg { width: 22px; height: 22px; }
.settings-account-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.settings-account-name {
  font-size: 13px;
  font-weight: 700;
  color: var(--text);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.settings-account-sub {
  font-size: 11px;
  color: var(--muted);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.settings-account-wrap {
  position: relative;
}
.settings-switch-menu {
  position: absolute;
  top: calc(100% + 4px);
  right: 0;
  min-width: 220px;
  max-width: 100%;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  padding: 5px;
  box-shadow: 0 10px 24px rgba(0, 0, 0, 0.24);
  display: none;
  flex-direction: column;
  gap: 2px;
  z-index: 55;
}
.settings-switch-menu.open { display: flex; }
.settings-switch-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 11.5px;
  font-weight: 500;
  padding: 6px 8px;
  border-radius: 6px;
  cursor: pointer;
  display: flex;
  align-items: center;
  gap: 7px;
  text-align: left;
}
.settings-switch-item:hover { background: var(--hover); }
.settings-switch-item svg { width: 13px; height: 13px; flex-shrink: 0; opacity: 0.85; }
.settings-switch-lbl { flex: 1; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.settings-switch-chk { color: var(--accent); font-weight: 700; font-size: 12px; }
.settings-switch-sep { height: 1px; background: var(--border); margin: 3px 4px; }
.settings-meta {
  font-size: 11px;
  color: var(--muted);
  display: flex;
  align-items: center;
  gap: 6px;
}
.settings-last-box {
  background: var(--bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  padding: 9px 10px;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.settings-last-hdr {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  font-size: 11px;
  color: var(--muted);
}
.settings-last-file {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 12.5px;
  font-weight: 700;
  color: var(--text);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.settings-last-file svg { width: 14px; height: 14px; flex-shrink: 0; color: var(--accent); }
.settings-last-path {
  font-size: 10.5px;
  color: var(--muted);
  word-break: break-all;
  line-height: 1.35;
}
.settings-last-stats {
  font-size: 11px;
  color: var(--text);
  opacity: 0.88;
  margin-top: 1px;
}
.settings-btn.mini {
  font-size: 10.5px;
  padding: 3px 8px;
  border-radius: 6px;
}
.settings-guide {
  background: var(--bg);
  border: 1px dashed var(--border);
  border-radius: 8px;
  padding: 9px 10px;
  display: flex;
  flex-direction: column;
  gap: 5px;
  font-size: 11px;
  color: var(--muted);
  line-height: 1.45;
}
.settings-guide-title {
  font-weight: 700;
  color: var(--text);
  font-size: 11.5px;
}
.settings-guide ol {
  margin: 0;
  padding-left: 16px;
  display: flex;
  flex-direction: column;
  gap: 3px;
}
.settings-link {
  color: var(--accent);
  font-weight: 600;
  text-decoration: underline;
  cursor: pointer;
  background: none;
  border: none;
  padding: 0;
  font-family: inherit;
  font-size: inherit;
}
.backup-toast {
  position: absolute;
  left: 12px;
  right: 12px;
  bottom: 10px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-left: 3px solid var(--accent);
  border-radius: 8px;
  padding: 8px 11px;
  display: none;
  align-items: center;
  font-size: 12px;
  font-weight: 600;
  color: var(--text);
  box-shadow: 0 8px 20px rgba(0, 0, 0, 0.20);
  z-index: 65;
}
.backup-toast.show { display: flex; }
.backup-toast.error { border-left-color: var(--danger); color: var(--danger); }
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
)' . SN_GetSharedKeepThumbsCss() . '
(
.composer-thumbs .keep-row.cols-1 .thumb-item { height: 120px; }
.composer-thumbs .keep-row.cols-2 .thumb-item { height: 88px; }
.composer-thumbs .keep-row.cols-3 .thumb-item { height: 70px; }
.composer-thumbs .keep-row.cols-4 .thumb-item,
.composer-thumbs .keep-row.cols-5 .thumb-item,
.composer-thumbs .keep-row.cols-6 .thumb-item { height: 64px; }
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
.note-card:not(.editing) .thumb-del { display: none; }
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
)' . SN_GetSharedLightboxCss() . '
(
</style>
</head>
<body>
<div class="app" id="appRoot">
  <div class="sn-header" id="snHeader">
    <span class="sn-title" id="snTitle">Notes</span>
    <div class="sn-hdr-actions">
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
    <button type="button" class="sn-hdr-menu-item" id="menuSettingsBtn">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 0 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z"/></svg>
      <span class="sn-hdr-menu-lbl" id="menuSettingsLbl">Settings & Backup</span>
    </button>
  </div>
  <div class="sn-main" id="snMain">
    <div class="trash-bar" id="settingsBar">
      <span id="settingsTitle">Backup & Restore</span>
      <div class="trash-bar-actions">
        <button type="button" class="trash-pill-btn" id="btnSettingsBack">Back</button>
      </div>
    </div>
    <div class="settings-panel" id="settingsPanel">
      <div class="settings-card">
        <div class="settings-card-title" id="appearanceTitle">Note Appearance</div>
        <div class="settings-card-desc" id="autoColorDesc">Automatically assign pastel colors to notes. When off, notes use a neutral background.</div>
        <div class="settings-row">
          <label class="settings-toggle">
            <input type="checkbox" id="chkAutoColor" />
            <span id="chkAutoColorLbl">Auto-assign colors to notes</span>
          </label>
        </div>
      </div>
      <div class="settings-card">
        <div class="settings-card-title" id="backupAutoTitle">Auto-Backup (Google Drive / Cloud)</div>
        <div class="settings-card-desc" id="backupAutoDesc">Automatically compress notes to your sync folder 2 minutes after edits and on exit.</div>
        <div class="settings-actions" id="quickCloudBox" style="display:none;"></div>
        <div class="settings-row" id="autoBackupToggleRow">
          <label class="settings-toggle">
            <input type="checkbox" id="chkAutoBackup" />
            <span id="chkAutoBackupLbl">Enable auto-backup</span>
          </label>
        </div>
        <div class="settings-account-wrap">
          <div class="settings-account-card" id="backupAccountCard" style="display:none;">
            <div class="settings-service-icon" id="backupServiceIcon"></div>
            <div class="settings-account-info">
              <div class="settings-account-name" id="backupAccountName">Google Drive</div>
              <div class="settings-account-sub" id="backupAccountSub">D:\My Drive</div>
            </div>
            <button type="button" class="settings-btn" id="btnChangeBackupDir">Change...</button>
          </div>
          <div class="settings-switch-menu" id="accountSwitchMenu"></div>
        </div>
        <div class="settings-folder-box" id="backupFolderBox">
          <span class="settings-folder-text" id="backupFolderPath">No folder selected</span>
          <button type="button" class="settings-btn" id="btnChooseBackupDir">Choose folder...</button>
        </div>
        <div class="settings-guide" id="driveGuideBox" style="display:none;">
          <div class="settings-guide-title" id="driveGuideTitle">Google Drive not installed?</div>
          <ol>
            <li><span id="driveGuideStep1">Download & install Google Drive for Desktop:</span> <button type="button" class="settings-link" id="btnDriveDownload">Download</button></li>
            <li id="driveGuideStep2">Sign in with Google (Drive will appear as a new drive).</li>
            <li id="driveGuideStep3">Click Choose folder... above and select that Google Drive.</li>
          </ol>
        </div>
        <div class="settings-last-box" id="backupLastBox" style="display:none;">
          <div class="settings-last-hdr">
            <span id="backupLastLbl">Last backup:</span>
            <button type="button" class="settings-btn mini" id="btnOpenBackupFolder">Open folder</button>
          </div>
          <div class="settings-last-file">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/></svg>
            <span id="backupLastFileName">GestureMouse_Notes_Backup.zip</span>
          </div>
          <div class="settings-last-path" id="backupLastFilePath"></div>
          <div class="settings-last-stats" id="backupLastStats"></div>
        </div>
        <div class="settings-meta" id="backupLastEmptyRow">
          <span id="backupLastEmptyLbl">Last backup:</span>
          <strong id="backupLastEmptyVal">Never</strong>
        </div>
      </div>
      <div class="settings-card">
        <div class="settings-card-title" id="backupManualTitle">Manual Backup & Restore</div>
        <div class="settings-card-desc" id="backupManualDesc">Package notes.json and images folder into a single .zip file.</div>
        <div class="settings-actions">
          <button type="button" class="settings-btn" id="btnBackupNow">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>
            <span id="btnBackupNowLbl">Backup Now (.zip)</span>
          </button>
          <button type="button" class="settings-btn" id="btnRestoreBackup">
            <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/></svg>
            <span id="btnRestoreBackupLbl">Restore from .zip</span>
          </button>
        </div>
      </div>
    </div>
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
      <div class="composer-row">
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
          <button type="button" class="composer-clear-btn" id="composerClearBtn" title="Clear">&times;</button>
        </div>
      </div>
    </div>
    <div class="notes-scroll" id="notesScroll">
      <div class="notes-wrap list" id="notesWrap"></div>
    </div>
    <div class="undo-toast" id="undoToast">
      <span id="undoMsg">Note deleted</span>
      <button type="button" class="undo-btn" id="undoBtn">Undo</button>
    </div>
    <div class="backup-toast" id="backupToast"></div>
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
)' . SN_GetSharedLightboxHtml() . '
(
  </div>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const appRoot = document.getElementById("appRoot");
const snHeader = document.getElementById("snHeader");
const snTitle = document.getElementById("snTitle");
const snMain = document.getElementById("snMain");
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
const menuSettingsBtn = document.getElementById("menuSettingsBtn");
const menuSettingsLbl = document.getElementById("menuSettingsLbl");
const settingsBar = document.getElementById("settingsBar");
const settingsTitle = document.getElementById("settingsTitle");
const btnSettingsBack = document.getElementById("btnSettingsBack");
const settingsPanel = document.getElementById("settingsPanel");
const backupManualTitle = document.getElementById("backupManualTitle");
const backupManualDesc = document.getElementById("backupManualDesc");
const btnBackupNow = document.getElementById("btnBackupNow");
const btnBackupNowLbl = document.getElementById("btnBackupNowLbl");
const btnRestoreBackup = document.getElementById("btnRestoreBackup");
const btnRestoreBackupLbl = document.getElementById("btnRestoreBackupLbl");
const backupAutoTitle = document.getElementById("backupAutoTitle");
const appearanceTitle = document.getElementById("appearanceTitle");
const autoColorDesc = document.getElementById("autoColorDesc");
const chkAutoColor = document.getElementById("chkAutoColor");
const chkAutoColorLbl = document.getElementById("chkAutoColorLbl");
const backupAutoDesc = document.getElementById("backupAutoDesc");
const chkAutoBackup = document.getElementById("chkAutoBackup");
const chkAutoBackupLbl = document.getElementById("chkAutoBackupLbl");
const quickCloudBox = document.getElementById("quickCloudBox");
const autoBackupToggleRow = document.getElementById("autoBackupToggleRow");
const backupAccountCard = document.getElementById("backupAccountCard");
const backupServiceIcon = document.getElementById("backupServiceIcon");
const backupAccountName = document.getElementById("backupAccountName");
const backupAccountSub = document.getElementById("backupAccountSub");
const btnChangeBackupDir = document.getElementById("btnChangeBackupDir");
const accountSwitchMenu = document.getElementById("accountSwitchMenu");
const backupFolderBox = document.getElementById("backupFolderBox");
const backupFolderPath = document.getElementById("backupFolderPath");
const btnChooseBackupDir = document.getElementById("btnChooseBackupDir");
const driveGuideBox = document.getElementById("driveGuideBox");
const driveGuideTitle = document.getElementById("driveGuideTitle");
const driveGuideStep1 = document.getElementById("driveGuideStep1");
const btnDriveDownload = document.getElementById("btnDriveDownload");
const driveGuideStep2 = document.getElementById("driveGuideStep2");
const driveGuideStep3 = document.getElementById("driveGuideStep3");
const backupLastBox = document.getElementById("backupLastBox");
const backupLastLbl = document.getElementById("backupLastLbl");
const btnOpenBackupFolder = document.getElementById("btnOpenBackupFolder");
const backupLastFileName = document.getElementById("backupLastFileName");
const backupLastFilePath = document.getElementById("backupLastFilePath");
const backupLastStats = document.getElementById("backupLastStats");
const backupLastEmptyRow = document.getElementById("backupLastEmptyRow");
const backupLastEmptyLbl = document.getElementById("backupLastEmptyLbl");
const backupLastEmptyVal = document.getElementById("backupLastEmptyVal");
const backupToast = document.getElementById("backupToast");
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
const composerClearBtn = document.getElementById("composerClearBtn");

)' . SN_GetSharedImageJs() . SN_GetSharedLightboxJs() . SN_GetSharedNoteEditorJs() . '
(
let composerImages = [];
let pickingImageForEdit = false;
let activeCardFinishEdit = null;
let activeImageAddCb = null;
let activeImageEditor = null;
let pendingCtxImg = null;

function getEffectiveMaxCols() {
  if (!trashMode && viewMode === "card") return 3;
  const w = notesWrap.clientWidth || window.innerWidth || 420;
  return Math.max(3, Math.min(6, Math.floor(w / 145)));
}
let masonryRafId = 0;
function scheduleMasonryLayout() {
  if (masonryRafId) return;
  masonryRafId = requestAnimationFrame(() => {
    masonryRafId = 0;
    layoutCardMasonry();
  });
}
function renderThumbs(container, images, editable, onRemove, maxPerRow) {
  buildKeepThumbsDom(container, images, editable, onRemove, maxPerRow || getEffectiveMaxCols(), openLightbox, scheduleMasonryLayout);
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
  if (settingsMode) {
    settingsMode = false;
    post({ action: "closeSettings" });
    syncModeVisibility();
    renderNotes();
  }
  composerInput.focus();
  updateFmtBarState(composerFmtBar, composerInput);
}
hdrSearchBtn.addEventListener("click", () => {
  if (trashMode) {
    trashMode = false;
    post({ action: "closeTrash" });
    syncModeVisibility();
    renderNotes();
  }
  if (settingsMode) {
    settingsMode = false;
    post({ action: "closeSettings" });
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
menuSettingsBtn.addEventListener("click", () => {
  closeHdrMoreMenu();
  post({ action: "toggleSettings" });
});
btnSettingsBack.addEventListener("click", () => {
  settingsMode = false;
  post({ action: "closeSettings" });
  syncModeVisibility();
  renderNotes();
});
btnBackupNow.addEventListener("click", () => post({ action: "backupNow" }));
btnRestoreBackup.addEventListener("click", () => post({ action: "restoreBackup" }));
btnChooseBackupDir.addEventListener("click", () => post({ action: "chooseBackupDir" }));
const ICON_GDRIVE_SVG = '<svg viewBox="0 0 24 24" fill="none"><path d="M8.5 3.5L2.2 14.3l3.6 6.2L12.1 9.7 8.5 3.5z" fill="#0F9D58"/><path d="M15.5 3.5H8.5l6.3 10.8h7L15.5 3.5z" fill="#F4B400"/><path d="M5.8 20.5h12.4l3.6-6.2H9.4l-3.6 6.2z" fill="#4285F4"/></svg>';
const ICON_ONEDRIVE_SVG = '<svg viewBox="0 0 24 24" fill="none"><path d="M9.8 7.5a5.5 5.5 0 0 1 10.1 2.1A4.2 4.2 0 0 1 19 18H6.2a4.2 4.2 0 0 1-.8-8.3A5.5 5.5 0 0 1 9.8 7.5z" fill="#0364B8"/><path d="M14.5 11.2a4.3 4.3 0 0 1 7.3 2.5A3.5 3.5 0 0 1 19.2 18H10.5a3.5 3.5 0 0 1-.4-6.9 4.3 4.3 0 0 1 4.4.1z" fill="#28A8EA"/></svg>';
const ICON_FOLDER_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/></svg>';
function getCloudServiceIcon(kind) {
  if (kind === "gdrive") return ICON_GDRIVE_SVG;
  if (kind === "onedrive") return ICON_ONEDRIVE_SVG;
  return ICON_FOLDER_SVG;
}

let lastCloudAccounts = [];
let currentBackupDir = "";
let labelBackupOtherFolder = "Choose another folder...";
let labelBackupQuickGDrive = "Auto-backup to Google Drive";
let labelBackupQuickOneDrive = "Use existing OneDrive folder";
let labelBackupNotesUnit = "notes";
let labelBackupImagesUnit = "images";
function closeAccountSwitchMenu() {
  accountSwitchMenu.classList.remove("open");
}
btnChangeBackupDir.addEventListener("click", (e) => {
  e.stopPropagation();
  if (lastCloudAccounts.length === 0) {
    post({ action: "chooseBackupDir" });
    return;
  }
  if (accountSwitchMenu.classList.contains("open")) {
    closeAccountSwitchMenu();
    return;
  }
  accountSwitchMenu.innerHTML = "";
  const normCur = currentBackupDir.replace(/[\\/]+$/, "").toLowerCase();
  lastCloudAccounts.forEach((acc) => {
    const item = document.createElement("button");
    item.type = "button";
    item.className = "settings-switch-item";
    const normRoot = (acc.root || "").replace(/[\\/]+$/, "").toLowerCase();
    const isActive = normCur && normRoot && (normCur === normRoot || normCur.startsWith(normRoot + "\\"));
    const prefix = acc.kind === "gdrive" ? "Google Drive" : "OneDrive";
    const text = acc.email ? (prefix + " · " + acc.email) : (prefix + (acc.drive ? (" (" + acc.drive + ")") : ""));
    item.innerHTML = getCloudServiceIcon(acc.kind) + '<span class="settings-switch-lbl"></span>' + (isActive ? '<span class="settings-switch-chk">&#10003;</span>' : '');
    item.querySelector(".settings-switch-lbl").textContent = text;
    item.title = acc.root || "";
    item.addEventListener("click", () => {
      closeAccountSwitchMenu();
      post({ action: "quickSetupCloud", kind: acc.kind, root: acc.root });
    });
    accountSwitchMenu.appendChild(item);
  });
  const sep = document.createElement("div");
  sep.className = "settings-switch-sep";
  accountSwitchMenu.appendChild(sep);
  const otherBtn = document.createElement("button");
  otherBtn.type = "button";
  otherBtn.className = "settings-switch-item";
  otherBtn.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/></svg><span class="settings-switch-lbl"></span>';
  otherBtn.querySelector(".settings-switch-lbl").textContent = labelBackupOtherFolder;
  otherBtn.addEventListener("click", () => {
    closeAccountSwitchMenu();
    post({ action: "chooseBackupDir" });
  });
  accountSwitchMenu.appendChild(otherBtn);
  accountSwitchMenu.classList.add("open");
});
document.addEventListener("click", (e) => {
  if (!e.target.closest("#accountSwitchMenu") && !e.target.closest("#btnChangeBackupDir")) {
    closeAccountSwitchMenu();
  }
});
btnDriveDownload.addEventListener("click", () => post({ action: "openUrl", url: "https://www.google.com/drive/download/" }));
btnOpenBackupFolder.addEventListener("click", () => post({ action: "openLastBackupFolder" }));
chkAutoBackup.addEventListener("change", () => {
  post({ action: "toggleAutoBackup", enabled: chkAutoBackup.checked });
});
chkAutoColor.addEventListener("change", () => {
  post({ action: "toggleAutoColor", enabled: chkAutoColor.checked });
});

let backupToastTimer = 0;
function showBackupToast(text, isError) {
  clearTimeout(backupToastTimer);
  backupToast.textContent = text;
  backupToast.classList.toggle("error", !!isError);
  backupToast.classList.add("show");
  backupToastTimer = setTimeout(() => {
    backupToast.classList.remove("show");
  }, 3400);
}

const BATCH_SIZE = 40;
let notes = [];
let trash = [];
let viewMode = "list";
let trashMode = false;
let settingsMode = false;
let searchQuery = "";
let labelCopy = "Copy";
let labelDelete = "Delete";
let labelPin = "Pin to top";
let labelUnpin = "Unpin";
let labelPopout = "Open in new window";
let currentLang = "en";
function getNoteUpdatedTs(note) {
  if (!note) return 0;
  if (note.updatedAt && Number(note.updatedAt) > 0) return Number(note.updatedAt);
  const m = String(note.id || "").match(/^n(\d{10,})$/);
  return m ? Number(m[1]) : 0;
}
function formatNoteTime(ts) {
  if (!ts || ts <= 0) return "";
  const d = new Date(ts);
  if (isNaN(d.getTime())) return "";
  const diffSec = Math.max(0, Math.floor((Date.now() - ts) / 1000));
  const isVi = (currentLang === "vi");
  if (diffSec < 60) return isVi ? "Vừa xong" : "Just now";
  if (diffSec < 3600) {
    const mins = Math.floor(diffSec / 60);
    return isVi ? (mins + "p trước") : (mins + "m ago");
  }
  const now = new Date();
  const sameDay = d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate();
  const hh = String(d.getHours()).padStart(2, "0");
  const mm = String(d.getMinutes()).padStart(2, "0");
  if (sameDay) return hh + ":" + mm;
  const dd = String(d.getDate()).padStart(2, "0");
  const mo = String(d.getMonth() + 1).padStart(2, "0");
  return dd + "/" + mo + " " + hh + ":" + mm;
}
let labelDeletedToast = "Moved to Trash";
let labelUndo = "Undo";
let labelEmptySearch = "No matching notes";
let labelTrashEmpty = "Trash is empty";
let labelTrashRestore = "Restore";
let labelTrashDeletePerm = "Delete permanently";
let pendingCtxEl = null;
let pendingCtxCard = null;
let pendingCtxSel = "";
let pendingCtxPoint = null;
let lastFocusedEditor = null;
let wasEditingNoteId = "";
let wasEditingCaret = null;
let pointerDownInWindow = false;
let pointerDownOnCard = false;
let pointerDownTimer = 0;
let pendingRenderOnIdle = false;
document.addEventListener("mousedown", (e) => {
  pointerDownInWindow = true;
  pointerDownOnCard = !!e.target.closest(".note-card");
  clearTimeout(pointerDownTimer);
  pointerDownTimer = setTimeout(() => {
    pointerDownInWindow = false;
    pointerDownOnCard = false;
    if (pendingRenderOnIdle && !activeCardFinishEdit && !openMenuEl) {
      pendingRenderOnIdle = false;
      renderNotes();
    }
  }, 250);
}, true);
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

)' . SN_GetSharedRichTextJs() . '
(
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
    insertPlainTextAtCaret(editorEl, txt);
  });
  const saveCaret = () => {
    const off = getCaretOffsets(editorEl);
    if (off) editorEl._savedCaret = off;
  };
  const syncBar = () => {
    saveCaret();
    updateFmtBarState(barEl, editorEl);
  };
  editorEl.addEventListener("keyup", syncBar);
  editorEl.addEventListener("mouseup", syncBar);
  editorEl.addEventListener("input", saveCaret);
  editorEl.addEventListener("blur", saveCaret);
  editorEl.addEventListener("focus", () => {
    lastFocusedEditor = editorEl;
    updateFmtBarState(barEl, editorEl);
  });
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
    const removedFn = composerImages.splice(idx, 1)[0];
    if (removedFn) delete pendingImgUrls[removedFn];
    refreshComposerThumbs();
  });
  syncComposerLayout();
}
async function addComposerImageFile(file) {
  if (composerImages.length >= 6) return;
  const fn = await compressAndSaveImage(file);
  if (fn) {
    composerImages.push(fn);
    refreshComposerThumbs();
  }
}
composerImgBtn.addEventListener("mousedown", (e) => e.preventDefault());
composerImgBtn.addEventListener("click", () => {
  activeImageAddCb = addComposerImageFile;
  activeImageEditor = composerInput;
  pickingImageForEdit = true;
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
window.addEventListener("blur", () => {
  if (saveTimer) saveNow();
  if (activeCardFinishEdit && !pickingImageForEdit && !snCtxMenu.classList.contains("open") && !snLightbox.classList.contains("open")) {
    const ed = document.activeElement;
    if (ed && ed.classList && ed.classList.contains("note-editor")) {
      const cardEl = ed.closest(".note-card");
      wasEditingNoteId = cardEl?.dataset?.noteId || "";
      wasEditingCaret = getCaretOffsets(ed) || ed._savedCaret || null;
    } else {
      wasEditingNoteId = "";
      wasEditingCaret = null;
    }
    lastFocusedEditor = null;
    activeCardFinishEdit(false);
    return;
  }
  const ae = document.activeElement;
  if (ae && ae.isContentEditable && ae.isConnected) {
    lastFocusedEditor = ae;
    const off = getCaretOffsets(ae);
    if (off) ae._savedCaret = off;
  } else {
    lastFocusedEditor = null;
  }
});
window.addEventListener("focus", () => {
  if (pickingImageForEdit) {
    setTimeout(() => {
      if (pickingImageForEdit) finishImagePicker();
    }, 250);
    return;
  }
  if (!pointerDownInWindow && wasEditingNoteId) {
    const nid = wasEditingNoteId;
    const saved = wasEditingCaret;
    wasEditingNoteId = "";
    wasEditingCaret = null;
    setTimeout(() => {
      if (pointerDownInWindow) return;
      const targetCard = Array.from(notesWrap.querySelectorAll(".note-card")).find(c => c.dataset.noteId === nid);
      if (targetCard && targetCard._enterEdit) targetCard._enterEdit(null, saved);
    }, 0);
    return;
  }
  wasEditingNoteId = "";
  wasEditingCaret = null;
  if (!pointerDownInWindow && lastFocusedEditor && lastFocusedEditor.isConnected && lastFocusedEditor._savedCaret) {
    const ed = lastFocusedEditor;
    const saved = ed._savedCaret;
    setTimeout(() => {
      if (pointerDownInWindow || !ed.isConnected) return;
      ed.focus({ preventScroll: true });
      restoreCaretOffsets(ed, saved);
    }, 0);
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
  if (pendingRenderOnIdle && !activeCardFinishEdit && !pointerDownInWindow) {
    pendingRenderOnIdle = false;
    renderNotes();
  }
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
  } else if (e.key === "ArrowLeft" && snLightbox.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    stepLightbox(-1);
  } else if (e.key === "ArrowRight" && snLightbox.classList.contains("open")) {
    e.preventDefault();
    e.stopPropagation();
    stepLightbox(1);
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
  } else if (e.key === "Escape" && document.activeElement === composerInput) {
    e.preventDefault();
    e.stopPropagation();
    composerInput.blur();
  }
});

function syncModeVisibility() {
  trashBar.classList.toggle("open", trashMode);
  menuTrashBtn.classList.toggle("danger-active", trashMode);
  settingsBar.classList.toggle("open", settingsMode);
  settingsPanel.classList.toggle("open", settingsMode);
  menuSettingsBtn.classList.toggle("active", settingsMode);
  notesScroll.style.display = settingsMode ? "none" : "";
  composerBox.classList.toggle("hidden", trashMode || settingsMode);
  if (trashMode || settingsMode) {
    if (activeCardFinishEdit) activeCardFinishEdit();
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

function syncComposerLayout() {
  const txt = (composerInput.textContent || "").replace(/\u200B/g, "").trim();
  const hasRich = !!composerInput.querySelector("ul, ol, li, input, img, br");
  composerBox.classList.toggle("has-content", txt.length > 0 || hasRich || composerImages.length > 0);
}
composerBox.addEventListener("mousedown", (e) => {
  if (!e.target.closest("button, input") && e.target !== composerInput && !composerInput.contains(e.target)) {
    e.preventDefault();
  }
});
composerInput.addEventListener("focus", () => {
  if (activeCardFinishEdit) activeCardFinishEdit();
});
searchInput.addEventListener("focus", () => {
  if (activeCardFinishEdit) activeCardFinishEdit();
});
composerClearBtn.addEventListener("mousedown", (e) => e.preventDefault());
composerClearBtn.addEventListener("click", () => {
  composerInput.innerHTML = "";
  composerImages.forEach(fn => { delete pendingImgUrls[fn]; });
  composerImages = [];
  refreshComposerThumbs();
  syncComposerLayout();
  composerInput.focus();
});
composerInput.addEventListener("input", syncComposerLayout);
composerInput.addEventListener("blur", (e) => {
  if (snCtxMenu.classList.contains("open") || pickingImageForEdit) return;
  const nextTarget = e.relatedTarget;
  if (nextTarget && composerBox.contains(nextTarget)) return;
  setTimeout(() => {
    if (!document.hasFocus() || pointerDownOnCard || snCtxMenu.classList.contains("open") || pickingImageForEdit) return;
    const ae = document.activeElement;
    if (ae && composerBox.contains(ae)) return;
    submitComposer();
  }, 0);
});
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

function submitComposer() {
  const cleanHtml = sanitizeRichHtml(composerInput.innerHTML);
  const val = htmlToPlainText(cleanHtml);
  if (!val && composerImages.length === 0) return;
  pushUndoSnapshot();
  const now = Date.now();
  const nextColor = notes.length > 0 ? ((Number(notes[0].color || 0) + 1) % 4) : 0;
  const noteObj = { id: "n" + now, updatedAt: now, text: val, color: nextColor };
  if (hasRichFormatting(cleanHtml)) noteObj.html = cleanHtml;
  if (composerImages.length > 0) noteObj.images = [...composerImages];
  notes.unshift(noteObj);
  composerInput.innerHTML = "";
  composerImages = [];
  refreshComposerThumbs();
  syncComposerLayout();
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
          note.updatedAt = Date.now();
          txtSpan.classList.toggle("done", cb.checked);
          saveNow();
          if (viewEl._onTimeUpdate) viewEl._onTimeUpdate();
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
  card.dataset.noteId = note.id || "";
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
      const removedFn = note.images.splice(idx, 1)[0];
      if (removedFn) delete pendingImgUrls[removedFn];
      if (note.images.length === 0) delete note.images;
      note.updatedAt = Date.now();
      syncCardImgClasses();
      refreshCardThumbs(true);
      scheduleSave();
      layoutCardMasonry();
    });
    syncCardImgClasses();
  };
  refreshCardThumbs(!trashMode);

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

  const enterEdit = (pt, savedOffsets) => {
    if (card.querySelector(".note-editor")) return;
    const beforeTop = card.getBoundingClientRect().top;
    if (activeCardFinishEdit) activeCardFinishEdit(true);
    const afterTop = card.getBoundingClientRect().top;
    const adjPt = (pt && Number.isFinite(pt.x) && Number.isFinite(pt.y))
      ? { x: pt.x, y: pt.y + (afterTop - beforeTop) }
      : pt;
    const beforeSnap = snapshotState();
    card.classList.add("editing");
    card.classList.remove("img-only");
    const onCardImageAdd = async (file) => {
      if (Array.isArray(note.images) && note.images.length >= 6) return;
      const fn = await compressAndSaveImage(file);
      if (fn) {
        if (!Array.isArray(note.images)) note.images = [];
        note.images.push(fn);
        note.updatedAt = Date.now();
        refreshCardThumbs(true);
        scheduleSave();
        layoutCardMasonry();
      }
    };
    let finishEdit = null;
    const session = createNoteEditorSession({
      note,
      hostEl: card,
      beforeEl: viewEl,
      viewEl,
      editorClass: "note-editor",
      point: adjPt,
      savedOffsets,
      editorScrollTop: note._editorScrollTop || 0,
      onImagePaste: onCardImageAdd,
      onSaveSchedule: scheduleSave,
      onChange: () => layoutCardMasonry(),
      onFocus: (ed) => { lastFocusedEditor = ed; },
      onFormat: (cmd, ed) => applyFormat(cmd, ed, null),
      onBeforeFinish: (ed) => {
        if (activeCardFinishEdit === finishEdit) activeCardFinishEdit = null;
        if (lastFocusedEditor === ed) lastFocusedEditor = null;
        card.classList.remove("editing");
      },
      onFinish: ({ empty, scrollTop, finishOpts }) => {
        const skipRender = !!(finishOpts && finishOpts.skipRender);
        const isAbort = !!(finishOpts && finishOpts.abort);
        note._editorScrollTop = scrollTop || 0;
        if (isAbort) return;
        if (empty) {
          pushUndoSnapshot(beforeSnap);
          const curIdx = notes.indexOf(note);
          if (curIdx !== -1) notes.splice(curIdx, 1);
          saveNow();
          if (!skipRender) renderNotes();
          else card.remove();
          return;
        }
        const changed = snapshotState() !== beforeSnap;
        if (changed) {
          note.updatedAt = Date.now();
          pushUndoSnapshot(beforeSnap);
        }
        buildViewContent(note, viewEl, false);
        syncNoteViewTruncation(viewEl);
        syncCardImgClasses();
        saveNow();
        if ((changed || pendingRenderOnIdle) && !skipRender) {
          pendingRenderOnIdle = false;
          renderNotes();
        } else {
          layoutCardMasonry();
        }
      }
    });
    if (!session) return;
    session.editor._onImageAdd = onCardImageAdd;
    finishEdit = (skipRender, abort) => session.finish({ skipRender: !!skipRender, abort: !!abort });
    activeCardFinishEdit = finishEdit;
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
    const selStr = window.getSelection()?.toString() || "";
    if (selStr.length > 0) {
      const off = getCaretOffsets(viewEl);
      enterEdit(null, off);
      return;
    }
    enterEdit({ x: e.clientX, y: e.clientY });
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

    const itemPopout = document.createElement("button");
    itemPopout.type = "button";
    itemPopout.className = "card-menu-item";
    itemPopout.innerHTML = "<svg viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6\"/><polyline points=\"15 3 21 3 21 9\"/><line x1=\"10\" y1=\"14\" x2=\"21\" y2=\"3\"/></svg><span></span>";
    itemPopout.querySelector("span").textContent = labelPopout;
    itemPopout.addEventListener("click", () => {
      closeCardMenu();
      post({ action: "openPopout", noteId: note.id });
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
    menu.appendChild(itemPopout);
    menu.appendChild(itemCopy);
    menu.appendChild(itemDel);
    card.appendChild(menu);
    openMenuEl = menu;
  });

  const timeEl = document.createElement("span");
  timeEl.className = "card-time";
  const refreshCardTime = () => {
    timeEl.textContent = formatNoteTime(getNoteUpdatedTs(note));
  };
  refreshCardTime();
  viewEl._onTimeUpdate = refreshCardTime;
  card.addEventListener("mouseenter", refreshCardTime);

  card.appendChild(thumbsEl);
  card.appendChild(viewEl);
  card.appendChild(timeEl);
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
    pendingCtxPoint = { x: e.clientX, y: e.clientY };
    if (targetInput.isContentEditable) {
      let selStr = window.getSelection()?.toString() || "";
      if (selStr.length === 0) {
        targetInput.focus();
        placeCaretAtPoint(targetInput, e.clientX, e.clientY);
        const off = getCaretOffsets(targetInput);
        if (off) targetInput._savedCaret = off;
      }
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
    pendingCtxPoint = null;
    post({ action: "showCtxMenu", kind: "image" });
  } else if (targetCard && !trashMode) {
    pendingCtxEl = null;
    pendingCtxCard = targetCard;
    pendingCtxSel = window.getSelection()?.toString() || "";
    pendingCtxImg = targetImg || null;
    pendingCtxPoint = { x: e.clientX, y: e.clientY };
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

function syncNoteViewTruncation(viewEl) {
  if (!viewEl) return;
  viewEl.classList.toggle("is-truncated", viewEl.scrollHeight > viewEl.clientHeight + 2);
}
function syncAllNoteViewTruncations() {
  notesWrap.querySelectorAll(".note-view").forEach(syncNoteViewTruncation);
}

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
    syncAllNoteViewTruncations();
    return;
  }
  const frag = document.createDocumentFragment();
  for (let i = renderedCount; i < end; i++) {
    const { note, origIdx } = currentFiltered[i];
    frag.appendChild(createNoteCardElement(note, origIdx));
  }
  notesWrap.appendChild(frag);
  renderedCount = end;
  syncAllNoteViewTruncations();
}

notesScroll.addEventListener("scroll", () => {
  if (renderedCount >= currentFiltered.length) return;
  if (notesScroll.scrollTop + notesScroll.clientHeight >= notesScroll.scrollHeight - 120) {
    renderNextBatch();
  }
});

function renderNotes() {
  const prevScrollTop = notesScroll.scrollTop;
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
    .sort((a, b) => {
      const pinDiff = (b.note.pinned ? 1 : 0) - (a.note.pinned ? 1 : 0);
      if (pinDiff !== 0) return pinDiff;
      return getNoteUpdatedTs(b.note) - getNoteUpdatedTs(a.note);
    });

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
  if (prevScrollTop > 0) {
    notesScroll.scrollTop = Math.min(prevScrollTop, Math.max(0, notesScroll.scrollHeight - notesScroll.clientHeight));
  }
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
    el.focus({ preventScroll: true });
    if (el.isContentEditable) {
      insertPlainTextAtCaret(el, msg.text || "");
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
      pendingCtxCard._enterEdit && pendingCtxCard._enterEdit(pendingCtxPoint);
    } else if (msg.cmd === "cardPin" && pendingCtxCard) {
      pendingCtxCard._togglePin && pendingCtxCard._togglePin();
    } else if (msg.cmd === "cardCopy" && pendingCtxCard) {
      pendingCtxCard._copyNote && pendingCtxCard._copyNote();
    } else if (msg.cmd === "cardDelete" && pendingCtxCard) {
      pendingCtxCard._deleteNote && pendingCtxCard._deleteNote();
    }
    return;
  }
  if (msg.type === "saveImageDone") {
    if (msg.fileName) delete pendingImgUrls[msg.fileName];
    return;
  }
  if (msg.type === "backupToast") {
    showBackupToast(msg.msg || "", !!msg.error);
    return;
  }
  const applyFlagState = (m) => {
    document.documentElement.setAttribute("data-theme", m.dark ? "dark" : "light");
    appRoot.classList.toggle("collapsed", !!m.collapsed);
    menuCollapseIcon.innerHTML = m.collapsed
      ? "<polyline points='6 9 12 15 18 9'/>"
      : "<polyline points='18 15 12 9 6 15'/>";
    hdrPinBtn.classList.toggle("active", !!m.pinned);
    menuAutoHideBtn.classList.toggle("checked", !!m.autoHide);
    menuAutoHideBtn.classList.toggle("active", !!m.autoHide);
    viewMode = (m.viewMode === "card") ? "card" : "list";
    hdrViewBtn.classList.toggle("active", viewMode === "card");
    hdrViewIcon.innerHTML = (viewMode === "card")
      ? "<line x1='8' y1='6' x2='21' y2='6'/><line x1='8' y1='12' x2='21' y2='12'/><line x1='8' y1='18' x2='21' y2='18'/><line x1='3' y1='6' x2='3.01' y2='6'/><line x1='3' y1='12' x2='3.01' y2='12'/><line x1='3' y1='18' x2='3.01' y2='18'/>"
      : "<rect x='3' y='3' width='7' height='7' rx='1'/><rect x='14' y='3' width='7' height='7' rx='1'/><rect x='3' y='14' width='7' height='7' rx='1'/><rect x='14' y='14' width='7' height='7' rx='1'/>";
    const isAutoColor = (m.autoColor !== false);
    appRoot.classList.toggle("no-color", !isAutoColor);
    chkAutoColor.checked = isAutoColor;
    trashMode = !!m.trashMode;
    settingsMode = !!m.settingsMode;
    syncModeVisibility();
  };
  if (msg.type === "statePatch") {
    const prevView = viewMode;
    const prevTrash = trashMode;
    applyFlagState(msg);
    if (viewMode !== prevView || trashMode !== prevTrash) renderNotes();
    return;
  }
  if (msg.type !== "state") return;
  const prevTrash = trashMode;
  const prevView = viewMode;
  currentLang = msg.lang || "en";
  applyFlagState(msg);
  if (msg.title !== undefined) {
    snTitle.textContent = msg.title || "Notes";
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
    labelPopout = msg.cardPopout || "Open in new window";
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
    menuSettingsLbl.textContent = msg.settingsMenu || "Settings & Backup";
    settingsTitle.textContent = msg.settingsTitle || "Backup & Restore";
    btnSettingsBack.textContent = msg.settingsBack || "Back";
    backupManualTitle.textContent = msg.backupManualTitle || "Manual Backup & Restore";
    backupManualDesc.textContent = msg.backupManualDesc || "";
    btnBackupNowLbl.textContent = msg.backupNowBtn || "Backup Now (.zip)";
    btnRestoreBackupLbl.textContent = msg.restoreBtn || "Restore from .zip";
    backupAutoTitle.textContent = msg.backupAutoTitle || "Auto-Backup (Google Drive / Cloud)";
    backupAutoDesc.textContent = msg.backupAutoDesc || "";
    chkAutoBackupLbl.textContent = msg.backupAutoToggle || "Enable auto-backup";
    driveGuideTitle.textContent = msg.driveGuideTitle || "Google Drive not installed?";
    driveGuideStep1.textContent = msg.driveGuideStep1 || "Download & install Google Drive for Desktop:";
    btnDriveDownload.textContent = msg.driveGuideLink || "Download";
    driveGuideStep2.textContent = msg.driveGuideStep2 || "Sign in with Google (Drive will appear as a new drive).";
    driveGuideStep3.textContent = msg.driveGuideStep3 || "Click Choose folder... above and select that Google Drive.";
    backupLastLbl.textContent = msg.backupLastLbl || "Last backup:";
    appearanceTitle.textContent = msg.appearanceTitle || "Note Appearance";
    autoColorDesc.textContent = msg.autoColorDesc || "";
    chkAutoColorLbl.textContent = msg.autoColorToggle || "Auto-assign colors to notes";
    btnChooseBackupDir.textContent = msg.backupChooseBtn || "Choose folder...";
    btnChangeBackupDir.textContent = msg.backupChangeBtn || "Change...";
    backupFolderPath.textContent = msg.backupFolderEmpty || "No folder selected";
    labelBackupOtherFolder = msg.backupOtherFolder || "Choose another folder...";
    labelBackupQuickGDrive = msg.backupQuickGDrive || "Auto-backup to Google Drive";
    labelBackupQuickOneDrive = msg.backupQuickOneDrive || "Use existing OneDrive folder";
    labelBackupNotesUnit = msg.backupNotesUnit || "notes";
    labelBackupImagesUnit = msg.backupImagesUnit || "images";
    btnOpenBackupFolder.textContent = msg.backupOpenFolder || "Open folder";
    backupLastEmptyLbl.textContent = msg.backupLastLbl || "Last backup:";
    backupLastEmptyVal.textContent = msg.backupNever || "Never";
  }
  chkAutoBackup.checked = !!msg.backupAuto;

  const hasDir = !!(msg.backupDir && msg.backupDir.length > 0);
  autoBackupToggleRow.style.display = hasDir ? "flex" : "none";
  backupAccountCard.style.display = hasDir ? "flex" : "none";
  backupFolderBox.style.display = hasDir ? "none" : "flex";

  if (hasDir) {
    const kind = msg.backupKind || "local";
    const email = msg.backupEmail || "";
    const provider = msg.backupProvider || "Local folder";
    const sub = msg.backupSub || "";
    const displayTitle = email || provider;
    backupServiceIcon.innerHTML = getCloudServiceIcon(kind);
    backupAccountName.textContent = displayTitle;
    backupAccountName.title = displayTitle;
    backupAccountSub.textContent = (sub && sub !== msg.backupDir) ? (sub + " · " + msg.backupDir) : msg.backupDir;
    backupAccountSub.title = msg.backupDir;
  }

  const clouds = Array.isArray(msg.cloudAccounts) ? msg.cloudAccounts : [];
  lastCloudAccounts = clouds;
  currentBackupDir = msg.backupDir || "";
  closeAccountSwitchMenu();
  quickCloudBox.innerHTML = "";
  if (!hasDir && clouds.length > 0) {
    quickCloudBox.style.display = "flex";
    clouds.forEach((acc, idx) => {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "settings-btn" + (idx === 0 && acc.kind === "gdrive" ? " primary" : "");
      let label = acc.kind === "gdrive" ? labelBackupQuickGDrive : labelBackupQuickOneDrive;
      if (acc.email) label = (acc.kind === "gdrive" ? "Google Drive: " : "OneDrive: ") + acc.email;
      else if (acc.drive) label += " (" + acc.drive + ")";
      btn.innerHTML = getCloudServiceIcon(acc.kind) + "<span></span>";
      btn.querySelector("span").textContent = label;
      btn.addEventListener("click", () => post({ action: "quickSetupCloud", kind: acc.kind, root: acc.root }));
      quickCloudBox.appendChild(btn);
    });
  } else {
    quickCloudBox.style.display = "none";
  }
  driveGuideBox.style.display = (!hasDir && !msg.hasGDrive) ? "flex" : "none";
  const lastFile = msg.backupLastFile || "";
  const lastTime = msg.backupLastTime || "";
  if (lastTime || lastFile) {
    backupLastBox.style.display = "flex";
    backupLastEmptyRow.style.display = "none";
    const baseName = lastFile ? lastFile.split(/[\\/]/).pop() : "GestureMouse_Notes_Backup.zip";
    backupLastFileName.textContent = baseName;
    backupLastFileName.title = baseName;
    backupLastFilePath.textContent = lastFile || "";
    backupLastFilePath.style.display = lastFile ? "block" : "none";
    const parts = [];
    if (lastTime) parts.push(lastTime);
    if (msg.backupLastSize) parts.push(msg.backupLastSize);
    const nNotes = Number(msg.backupLastNotes || 0);
    const nImgs = Number(msg.backupLastImages || 0);
    parts.push(nNotes + " " + labelBackupNotesUnit);
    parts.push(nImgs + " " + labelBackupImagesUnit);
    backupLastStats.textContent = parts.join(" · ");
    btnOpenBackupFolder.style.display = lastFile ? "inline-flex" : "none";
  } else {
    backupLastBox.style.display = "none";
    backupLastEmptyRow.style.display = "flex";
  }
  trashMode = !!msg.trashMode;
  settingsMode = !!msg.settingsMode;
  syncModeVisibility();

  const incomingData = msg.data || { notes: [], trash: [] };
  const incomingNotes = Array.isArray(incomingData.notes) ? incomingData.notes : [];
  const incomingTrash = Array.isArray(incomingData.trash) ? incomingData.trash : [];
  const incomingJson = JSON.stringify({ notes: incomingNotes, trash: incomingTrash });
  const dataChanged = (incomingJson !== lastSerialized);
  if (dataChanged) {
    lastSerialized = incomingJson;
    notes = incomingNotes;
    trash = incomingTrash;
  }
  if (dataChanged || trashMode !== prevTrash || viewMode !== prevView || !notesWrap.hasChildNodes()) {
    if (!document.hasFocus() && activeCardFinishEdit) {
      activeCardFinishEdit(true, true);
    }
    if (trashMode === prevTrash && viewMode === prevView && (activeCardFinishEdit || openMenuEl || pointerDownInWindow)) {
      pendingRenderOnIdle = true;
    } else {
      pendingRenderOnIdle = false;
      renderNotes();
    }
  }
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}


; ========================================================
; QuickNote Pop-out Window (Cửa sổ riêng cho từng ghi chú)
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
    static restored := false
    if (restored)
        return
    restored := true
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
    global SN_PopoutMap, SN_ShuttingDown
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
                }
            }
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
                            nextColor := Mod(Integer(cm[1]) + 1, 4)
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
    return '
(
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="UTF-8" />
<style>
:root {
  --bg: #ffffff;
  --menu-bg: #ffffff;
  --text: #1e293b;
  --muted: #64748b;
  --border: rgba(15, 23, 42, 0.12);
  --hover: rgba(15, 23, 42, 0.06);
  --accent: #3b82f6;
  --accent-bg: rgba(59, 130, 246, 0.14);
  --scroll: rgba(100, 116, 139, 0.35);
}
[data-theme="dark"] {
  --bg: #1e2028;
  --menu-bg: #262936;
  --text: #e2e8f0;
  --muted: #94a3b8;
  --border: rgba(255, 255, 255, 0.12);
  --hover: rgba(255, 255, 255, 0.08);
  --accent: #38bdf8;
  --accent-bg: rgba(56, 189, 248, 0.18);
  --scroll: rgba(148, 163, 184, 0.35);
}
* { box-sizing: border-box; }
html, body {
  margin: 0; padding: 0; width: 100%; height: 100%; overflow: hidden;
  background: var(--bg); color: var(--text);
  font-family: "Segoe UI", system-ui, -apple-system, sans-serif;
  font-size: 12.5px;
}
.pop-app {
  width: 100%; height: 100%;
  display: flex; flex-direction: column;
  transition: background-color 0.15s ease;
}
.pop-app.c0 { background: rgba(59, 130, 246, 0.08); }
.pop-app.c1 { background: rgba(16, 185, 129, 0.08); }
.pop-app.c2 { background: rgba(245, 158, 11, 0.08); }
.pop-app.c3 { background: rgba(168, 85, 247, 0.08); }
[data-theme="dark"] .pop-app.c0 { background: rgba(56, 189, 248, 0.11); }
[data-theme="dark"] .pop-app.c1 { background: rgba(52, 211, 153, 0.11); }
[data-theme="dark"] .pop-app.c2 { background: rgba(251, 191, 36, 0.11); }
[data-theme="dark"] .pop-app.c3 { background: rgba(192, 132, 252, 0.11); }
.pop-app.no-color { background: var(--bg); }
.pop-hdr {
  position: absolute;
  top: 0; left: 0; right: 0;
  height: 28px;
  display: flex; align-items: center; justify-content: space-between;
  padding: 0 6px;
  cursor: move; user-select: none; z-index: 10;
  opacity: 0; pointer-events: none;
  transition: opacity 0.15s ease;
}
.pop-app.focused .pop-hdr,
.pop-app:focus-within .pop-hdr {
  opacity: 1;
  pointer-events: auto;
}
.pop-actions { display: flex; align-items: center; gap: 2px; }
.pop-btn {
  width: 24px; height: 22px; border: none; border-radius: 5px;
  background: transparent; color: var(--muted);
  display: inline-flex; align-items: center; justify-content: center;
  cursor: pointer; padding: 0;
}
.pop-btn:hover { background: var(--hover); color: var(--text); }
.pop-btn.active { background: var(--accent-bg); color: var(--accent); }
.pop-btn.close:hover { background: rgba(239, 68, 68, 0.16); color: #ef4444; }
.pop-btn svg { width: 13px; height: 13px; }
.pop-body {
  flex: 1; min-height: 0; overflow-y: auto;
  margin: 26px 5px 4px 0;
  padding: 2px 7px 10px 12px;
  cursor: default;
}
.pop-body::-webkit-scrollbar { width: 7px; }
.pop-body::-webkit-scrollbar-track { background: transparent; }
.pop-body::-webkit-scrollbar-thumb {
  background: var(--scroll);
  border-radius: 999px;
  border: 1px solid transparent;
  background-clip: padding-box;
}
.pop-view {
  font-size: 12.5px; line-height: 1.5; word-break: break-word; white-space: pre-wrap;
  min-height: 100%;
  cursor: text;
}
.pop-line { min-height: 18px; }
.pop-check-row { display: flex; align-items: flex-start; gap: 6px; }
.pop-check { margin-top: 3px; width: 13px; height: 13px; accent-color: var(--accent); cursor: pointer; flex-shrink: 0; }
.pop-check-text.done { text-decoration: line-through; opacity: 0.55; }
.pop-link { color: var(--accent); text-decoration: underline; cursor: pointer; }
.pop-view ul, .pop-view ol, .pop-editor ul, .pop-editor ol { margin: 2px 0; padding-left: 18px; }
.pop-editor {
  width: 100%; min-height: 100%; border: none; outline: none;
  background: transparent; color: var(--text);
  font-family: inherit; font-size: 12.5px; line-height: 1.5;
  word-break: break-word;
  cursor: text;
}
.note-thumbs {
  display: flex;
  flex-direction: column;
  gap: 2px;
  overflow: hidden;
  margin-bottom: 8px;
  border-radius: 6px;
}
.note-thumbs:empty { display: none; }
)' . SN_GetSharedKeepThumbsCss() . SN_GetSharedCtxMenuCss() . '
(
.sn-ctx-menu {
  min-width: 152px;
  max-height: calc(100vh - 8px);
  overflow-y: auto;
  padding: 4px;
  gap: 1px;
}
.sn-ctx-fmt {
  gap: 2px;
  padding: 1px 2px 3px 2px;
}
.fmt-btn {
  flex: 1;
  min-width: 22px;
  height: 23px;
  padding: 0 4px;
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
}
.fmt-btn:hover { background: var(--hover); color: var(--text); }
.fmt-btn.active { background: var(--accent-bg); color: var(--accent); }
.fmt-btn svg { width: 13px; height: 13px; }
.sn-ctx-item {
  font-size: 11.5px;
  padding: 4px 8px;
}
.sn-ctx-k { font-size: 10px; }
)' . SN_GetSharedLightboxCss() . '
(
</style>
</head>
<body>
<div class="pop-app" id="popApp">
  <div class="pop-hdr" id="popHdr">
    <div class="pop-actions">
      <button type="button" class="pop-btn" id="popListBtn" title="Quick Note">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="8" y1="6" x2="21" y2="6"/><line x1="8" y1="12" x2="21" y2="12"/><line x1="8" y1="18" x2="21" y2="18"/><line x1="3" y1="6" x2="3.01" y2="6"/><line x1="3" y1="12" x2="3.01" y2="12"/><line x1="3" y1="18" x2="3.01" y2="18"/></svg>
      </button>
      <button type="button" class="pop-btn" id="popNewBtn" title="New note">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/></svg>
      </button>
    </div>
    <div class="pop-actions">
      <button type="button" class="pop-btn" id="popPinBtn" title="Pin on top">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 17v5"/><path d="M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z"/></svg>
      </button>
      <button type="button" class="pop-btn close" id="popCloseBtn" title="Close">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>
      </button>
    </div>
  </div>
  <div class="pop-body" id="popBody">
    <div class="pop-thumbs note-thumbs" id="popThumbs"></div>
    <div class="pop-view" id="popView"></div>
  </div>
  <input type="file" id="popImgInput" accept="image/*" multiple hidden />
  <div class="sn-ctx-menu" id="popCtxMenu">
    <div class="sn-ctx-fmt" id="popCtxFmt">
      <button type="button" class="fmt-btn" data-cmd="bold" title="Bold (Ctrl+B)"><b>B</b></button>
      <button type="button" class="fmt-btn" data-cmd="italic" title="Italic (Ctrl+I)"><i>I</i></button>
      <button type="button" class="fmt-btn" data-cmd="underline" title="Underline (Ctrl+U)"><u>U</u></button>
      <button type="button" class="fmt-btn" data-cmd="insertUnorderedList" title="List (Ctrl+Shift+L)"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="9" y1="6" x2="20" y2="6"/><line x1="9" y1="12" x2="20" y2="12"/><line x1="9" y1="18" x2="20" y2="18"/><circle cx="4" cy="6" r="1.2" fill="currentColor"/><circle cx="4" cy="12" r="1.2" fill="currentColor"/><circle cx="4" cy="18" r="1.2" fill="currentColor"/></svg></button>
      <button type="button" class="fmt-btn" data-cmd="insertCheckbox" title="Checkbox"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="3"/><polyline points="8 12 11 15 16 9"/></svg></button>
      <button type="button" class="fmt-btn" id="popCtxFmtImgBtn" title="Add image"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/><polyline points="21 15 16 10 5 21"/></svg></button>
    </div>
    <div class="sn-ctx-sep" id="popCtxFmtSep"></div>
    <button type="button" class="sn-ctx-item" id="popCtxCutBtn"><span id="popCtxCutLbl">Cut</span><span class="sn-ctx-k">Ctrl+X</span></button>
    <button type="button" class="sn-ctx-item" id="popCtxCopyBtn"><span id="popCtxCopyLbl">Copy</span><span class="sn-ctx-k">Ctrl+C</span></button>
    <button type="button" class="sn-ctx-item" id="popCtxPasteBtn"><span id="popCtxPasteLbl">Paste</span><span class="sn-ctx-k">Ctrl+V</span></button>
    <div class="sn-ctx-sep"></div>
    <button type="button" class="sn-ctx-item" id="popCtxSelAllBtn"><span id="popCtxSelAllLbl">Select all</span><span class="sn-ctx-k">Ctrl+A</span></button>
  </div>
)' . SN_GetSharedLightboxHtml() . '
(
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const popApp = document.getElementById("popApp");
const popHdr = document.getElementById("popHdr");
const popListBtn = document.getElementById("popListBtn");
const popNewBtn = document.getElementById("popNewBtn");
const popPinBtn = document.getElementById("popPinBtn");
const popCloseBtn = document.getElementById("popCloseBtn");
const popBody = document.getElementById("popBody");
const popThumbs = document.getElementById("popThumbs");
const popView = document.getElementById("popView");
const popCtxMenu = document.getElementById("popCtxMenu");
const popCtxFmt = document.getElementById("popCtxFmt");
const popCtxFmtSep = document.getElementById("popCtxFmtSep");
const popCtxCutBtn = document.getElementById("popCtxCutBtn");
const popCtxCopyBtn = document.getElementById("popCtxCopyBtn");
const popCtxPasteBtn = document.getElementById("popCtxPasteBtn");
const popCtxFmtImgBtn = document.getElementById("popCtxFmtImgBtn");
const popCtxSelAllBtn = document.getElementById("popCtxSelAllBtn");
const popCtxCutLbl = document.getElementById("popCtxCutLbl");
const popCtxCopyLbl = document.getElementById("popCtxCopyLbl");
const popCtxPasteLbl = document.getElementById("popCtxPasteLbl");
const popCtxSelAllLbl = document.getElementById("popCtxSelAllLbl");
const popImgInput = document.getElementById("popImgInput");

let curNoteId = "";
let curNote = null;
let isDraftNote = false;
let isPopPinned = true;
let pickingImageForEdit = false;
let pendingCtxSel = "";
let pendingCtxImg = null;
let saveTimer = 0;
let isEditing = false;
let activeEditorEl = null;
let activePopSession = null;
let savedPopCaret = null;
let savedPopScrollTop = 0;
let wasEditingBeforeBlur = false;
let popPointerDown = false;
let popPointerTimer = 0;
document.addEventListener("mousedown", () => {
  popPointerDown = true;
  clearTimeout(popPointerTimer);
  popPointerTimer = setTimeout(() => { popPointerDown = false; }, 250);
}, true);
let pendingCtxPoint = null;
let lastPopCols = 0;
let ctxLabels = { cut: "Cut", copy: "Copy", paste: "Paste", insertImg: "Insert image...", selectAll: "Select all" };

const syncPopFocus = () => popApp.classList.toggle("focused", document.hasFocus());
window.addEventListener("focus", () => {
  syncPopFocus();
  if (pickingImageForEdit) {
    setTimeout(() => {
      if (pickingImageForEdit) finishPopImagePicker();
    }, 250);
    return;
  }
  if (!popPointerDown && wasEditingBeforeBlur && !isEditing && curNote) {
    const saved = savedPopCaret;
    setTimeout(() => {
      if (popPointerDown || !wasEditingBeforeBlur || isEditing || !curNote || !document.hasFocus()) return;
      wasEditingBeforeBlur = false;
      enterPopoutEdit(null, saved);
    }, 30);
  }
});
window.addEventListener("blur", () => {
  syncPopFocus();
  if (isEditing && !pickingImageForEdit && !popCtxMenu.classList.contains("open") && !snLightbox.classList.contains("open")) {
    if (activeEditorEl) {
      const off = getCaretOffsets(activeEditorEl);
      if (off) savedPopCaret = off;
    }
    wasEditingBeforeBlur = true;
    finishPopoutEdit();
  }
});
syncPopFocus();

popHdr.addEventListener("mousedown", (e) => {
  if (e.button === 0 && !e.target.closest("button")) post({ action: "dragWindow" });
});
popListBtn.addEventListener("click", () => post({ action: "openMainNotes" }));
popNewBtn.addEventListener("click", () => post({ action: "newPopoutNote" }));
popPinBtn.addEventListener("click", () => post({ action: "togglePin" }));
popCloseBtn.addEventListener("click", () => {
  if (saveTimer || isEditing) savePopoutNow();
  post({ action: "closeWindow" });
});
window.addEventListener("beforeunload", () => {
  if (saveTimer || isEditing) savePopoutNow();
});

)' . SN_GetSharedRichTextJs() . SN_GetSharedImageJs() . SN_GetSharedLightboxJs() . SN_GetSharedNoteEditorJs() . '
(
function appendTextWithLinks(container, text) {
  const urlRe = /(https?:\/\/[^\s<>"'\)]+)/gi;
  let last = 0, m;
  while ((m = urlRe.exec(text)) !== null) {
    if (m.index > last) container.appendChild(document.createTextNode(text.slice(last, m.index)));
    const a = document.createElement("a");
    a.className = "pop-link";
    a.textContent = m[0];
    a.href = m[0];
    a.addEventListener("click", (e) => {
      e.preventDefault(); e.stopPropagation();
      post({ action: "openUrl", url: m[0] });
    });
    container.appendChild(a);
    last = m.index + m[0].length;
  }
  if (last < text.length) container.appendChild(document.createTextNode(text.slice(last)));
}

function savePopoutNow() {
  if (!curNote) return;
  clearTimeout(saveTimer);
  saveTimer = 0;
  if (!hasNoteContent(curNote)) {
    if (!isDraftNote) {
      isDraftNote = true;
      post({ action: "deletePopoutNote" });
    }
    return;
  }
  isDraftNote = false;
  post({ action: "savePopoutNote", noteEnc: encodeURIComponent(JSON.stringify(curNote)) });
}
function schedulePopoutSave() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(savePopoutNow, 250);
}

function getPopEffectiveMaxCols() {
  const w = popBody.clientWidth || window.innerWidth || 320;
  return Math.max(3, Math.min(6, Math.floor(w / 145)));
}
function renderPopThumbs() {
  if (!curNote) return;
  const cols = getPopEffectiveMaxCols();
  lastPopCols = cols;
  buildKeepThumbsDom(popThumbs, curNote.images || [], isEditing, (idx) => {
    if (!Array.isArray(curNote.images)) return;
    const removedFn = curNote.images.splice(idx, 1)[0];
    if (removedFn) delete pendingImgUrls[removedFn];
    if (curNote.images.length === 0) delete curNote.images;
    curNote.updatedAt = Date.now();
    renderPopThumbs();
    schedulePopoutSave();
  }, cols, openLightbox, null);
}
async function addPopImageFile(file) {
  if (!curNote) return;
  if (Array.isArray(curNote.images) && curNote.images.length >= 6) return;
  const fn = await compressAndSaveImage(file);
  if (fn) {
    if (!Array.isArray(curNote.images)) curNote.images = [];
    curNote.images.push(fn);
    curNote.updatedAt = Date.now();
    renderPopThumbs();
    savePopoutNow();
  }
}
let popResizeTimer = 0;
window.addEventListener("resize", () => {
  clearTimeout(popResizeTimer);
  popResizeTimer = setTimeout(() => {
    const colsNow = getPopEffectiveMaxCols();
    if (colsNow !== lastPopCols) renderPopThumbs();
  }, 80);
});

function renderPopout() {
  if (!curNote) return;
  const prevScroll = popBody.scrollTop;
  renderPopThumbs();
  if (isEditing) return;
  popView.innerHTML = "";
  if (curNote.html && hasRichFormatting(curNote.html)) {
    const tmp = document.createElement("div");
    tmp.innerHTML = sanitizeRichHtml(curNote.html);
    tmp.querySelectorAll("a").forEach(a => {
      a.className = "pop-link";
      const href = a.getAttribute("href") || a.textContent || "";
      a.href = "#";
      a.addEventListener("click", (e) => {
        e.preventDefault(); e.stopPropagation();
        if (href) post({ action: "openUrl", url: href });
      });
    });
    const walker = document.createTreeWalker(tmp, NodeFilter.SHOW_TEXT, null);
    const textNodes = [];
    let tn;
    while ((tn = walker.nextNode())) {
      if (!tn.parentElement || tn.parentElement.closest("a")) continue;
      textNodes.push(tn);
    }
    textNodes.forEach(node => {
      const val = node.nodeValue || "";
      if (/(https?:\/\/[^\s<>"'\)]+)/i.test(val)) {
        const frag = document.createDocumentFragment();
        appendTextWithLinks(frag, val);
        node.parentNode.replaceChild(frag, node);
      }
    });
    popView.appendChild(tmp);
    if (prevScroll > 0) popBody.scrollTop = prevScroll;
    return;
  }
  const lines = (curNote.text || "").split("\n");
  lines.forEach((line, lineIdx) => {
    const chk = line.match(/^(\s*)\[([ xX])\](.*)$/);
    if (chk) {
      const row = document.createElement("div");
      row.className = "pop-check-row";
      const cb = document.createElement("input");
      cb.type = "checkbox";
      cb.className = "pop-check";
      cb.checked = chk[2].toLowerCase() === "x";
      const sp = document.createElement("span");
      sp.className = "pop-check-text" + (cb.checked ? " done" : "");
      appendTextWithLinks(sp, chk[3].replace(/^\s+/, ""));
      cb.addEventListener("click", (e) => e.stopPropagation());
      cb.addEventListener("change", () => {
        const curLines = (curNote.text || "").split("\n");
        if (curLines[lineIdx] !== undefined) {
          const m2 = curLines[lineIdx].match(/^(\s*)\[([ xX])\](.*)$/);
          if (m2) {
            curLines[lineIdx] = m2[1] + "[" + (cb.checked ? "x" : " ") + "]" + m2[3];
            curNote.text = curLines.join("\n");
            curNote.updatedAt = Date.now();
            delete curNote.html;
            sp.className = "pop-check-text" + (cb.checked ? " done" : "");
            savePopoutNow();
          }
        }
      });
      row.appendChild(cb); row.appendChild(sp);
      popView.appendChild(row);
    } else {
      const div = document.createElement("div");
      div.className = "pop-line";
      if (line === "") div.innerHTML = "&nbsp;";
      else appendTextWithLinks(div, line);
      popView.appendChild(div);
    }
  });
  if (prevScroll > 0) popBody.scrollTop = prevScroll;
}

function finishPopoutEdit() {
  if (activePopSession) activePopSession.finish();
}

function enterPopoutEdit(pt, savedOffsets) {
  if (isEditing || !curNote) return;
  isEditing = true;
  wasEditingBeforeBlur = false;
  renderPopThumbs();
  activePopSession = createNoteEditorSession({
    note: curNote,
    hostEl: popBody,
    viewEl: popView,
    scrollEl: popBody,
    fallbackScrollTop: savedPopScrollTop,
    editorClass: "pop-editor",
    point: pt,
    savedOffsets,
    onImagePaste: addPopImageFile,
    onSaveSchedule: schedulePopoutSave,
    onCaretChange: (off) => { savedPopCaret = off; },
    onFormat: (cmd, ed) => applyPopFormat(cmd, ed),
    onEscapeBeforeClose: () => {
      if (popCtxMenu.classList.contains("open")) {
        closePopCtxMenu();
        return true;
      }
      return false;
    },
    onFinish: ({ changed, scrollTop, finishOpts }) => {
      activePopSession = null;
      activeEditorEl = null;
      isEditing = false;
      savedPopScrollTop = scrollTop || 0;
      if (finishOpts && finishOpts.fromEscape) {
        wasEditingBeforeBlur = false;
        savedPopCaret = null;
      }
      renderPopout();
      if (scrollTop > 0) popBody.scrollTop = scrollTop;
      if (changed || saveTimer) savePopoutNow();
    }
  });
  if (activePopSession) activeEditorEl = activePopSession.editor;
}

function closePopCtxMenu() {
  popCtxMenu.classList.remove("open");
}
function updatePopFmtState() {
  popCtxFmt.querySelectorAll(".fmt-btn[data-cmd]").forEach(btn => {
    const cmd = btn.getAttribute("data-cmd");
    let active = false;
    if (cmd !== "insertCheckbox") {
      try { active = document.queryCommandState(cmd); } catch {}
    }
    btn.classList.toggle("active", !!active);
  });
}
function applyPopFormat(cmd, ed) {
  if (!ed) return;
  ed.focus();
  if (cmd === "insertCheckbox") {
    document.execCommand("insertText", false, "[ ] ");
  } else {
    document.execCommand(cmd, false, null);
  }
  ed.dispatchEvent(new Event("input", { bubbles: true }));
  updatePopFmtState();
}
function openPopCtxMenu(x, y, hasSel, hasVal) {
  const editingNow = !!activeEditorEl && isEditing;
  popCtxFmt.style.display = editingNow ? "" : "none";
  popCtxFmtSep.style.display = editingNow ? "" : "none";
  popCtxCutBtn.style.display = editingNow ? "" : "none";
  popCtxPasteBtn.style.display = editingNow ? "" : "none";
  popCtxSelAllBtn.style.display = editingNow ? "" : "none";
  if (popCtxSelAllBtn.previousElementSibling) popCtxSelAllBtn.previousElementSibling.style.display = editingNow ? "" : "none";

  popCtxCutLbl.textContent = ctxLabels.cut || "Cut";
  popCtxCopyLbl.textContent = ctxLabels.copy || "Copy";
  popCtxPasteLbl.textContent = ctxLabels.paste || "Paste";
  popCtxSelAllLbl.textContent = ctxLabels.selectAll || "Select all";
  popCtxCutBtn.disabled = !hasSel;
  popCtxCopyBtn.disabled = editingNow ? !hasSel : (!hasSel && !hasVal);
  popCtxSelAllBtn.disabled = !hasVal;
  if (editingNow) updatePopFmtState();

  popCtxMenu.style.left = "0px";
  popCtxMenu.style.top = "0px";
  popCtxMenu.classList.add("open");
  const mw = popCtxMenu.offsetWidth || 156;
  const mh = popCtxMenu.offsetHeight || 136;
  popCtxMenu.style.left = Math.max(4, Math.min(x, window.innerWidth - mw - 4)) + "px";
  popCtxMenu.style.top = Math.max(4, Math.min(y, window.innerHeight - mh - 4)) + "px";
}
popCtxMenu.addEventListener("mousedown", (e) => e.preventDefault());
popCtxFmt.addEventListener("click", (e) => {
  const btn = e.target.closest(".fmt-btn[data-cmd]");
  if (!btn || !activeEditorEl) return;
  e.stopPropagation();
  applyPopFormat(btn.getAttribute("data-cmd"), activeEditorEl);
  closePopCtxMenu();
});
popCtxCutBtn.addEventListener("click", () => {
  if (!activeEditorEl) return;
  const selStr = window.getSelection()?.toString() || "";
  if (selStr) {
    post({ action: "copyItem", text: selStr });
    activeEditorEl.focus();
    document.execCommand("delete");
  }
  closePopCtxMenu();
});
popCtxCopyBtn.addEventListener("click", () => {
  const selStr = window.getSelection()?.toString() || "";
  const fallbackTxt = activeEditorEl ? htmlToPlainText(activeEditorEl.innerHTML) : (curNote?.text || "");
  post({ action: "copyItem", text: selStr || fallbackTxt });
  closePopCtxMenu();
});
popCtxPasteBtn.addEventListener("click", () => {
  closePopCtxMenu();
  post({ action: "requestPaste" });
});
popCtxFmtImgBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  closePopCtxMenu();
  if (!isEditing) enterPopoutEdit();
  pickingImageForEdit = true;
  post({ action: "pickingFile", active: true });
  popImgInput.click();
});
const finishPopImagePicker = () => {
  pickingImageForEdit = false;
  post({ action: "pickingFile", active: false });
  if (activeEditorEl && activeEditorEl.isConnected) activeEditorEl.focus();
};
popImgInput.addEventListener("change", async () => {
  const files = Array.from(popImgInput.files || []);
  popImgInput.value = "";
  for (const f of files) {
    await addPopImageFile(f);
  }
  finishPopImagePicker();
});
popImgInput.addEventListener("cancel", finishPopImagePicker);
window.addEventListener("focus", () => {
  if (pickingImageForEdit) {
    setTimeout(() => {
      if (pickingImageForEdit) finishPopImagePicker();
    }, 250);
  }
});
popCtxSelAllBtn.addEventListener("click", () => {
  if (activeEditorEl) {
    activeEditorEl.focus();
    document.execCommand("selectAll");
  }
  closePopCtxMenu();
});
document.addEventListener("mousedown", (e) => {
  if (!e.target.closest("#popCtxMenu")) closePopCtxMenu();
});
document.addEventListener("contextmenu", (e) => {
  e.preventDefault();
  closePopCtxMenu();
  const selStr = window.getSelection()?.toString() || "";
  const targetImg = e.target.closest(".sn-lightbox img, .note-thumbs img");
  if (isEditing && activeEditorEl) {
    pendingCtxSel = "";
    pendingCtxImg = null;
    pendingCtxPoint = { x: e.clientX, y: e.clientY };
    if (selStr.length === 0) {
      activeEditorEl.focus();
      placeCaretAtPoint(activeEditorEl, e.clientX, e.clientY);
      const off = getCaretOffsets(activeEditorEl);
      if (off) savedPopCaret = off;
    }
    const hasVal = (activeEditorEl.innerText || "").trim().length > 0;
    openPopCtxMenu(e.clientX, e.clientY, selStr.length > 0, hasVal);
  } else if (targetImg && snLightbox.classList.contains("open")) {
    pendingCtxSel = "";
    pendingCtxImg = targetImg;
    pendingCtxPoint = null;
    post({ action: "showCtxMenu", kind: "image" });
  } else if (curNote) {
    pendingCtxSel = selStr;
    pendingCtxImg = targetImg || null;
    pendingCtxPoint = { x: e.clientX, y: e.clientY };
    post({ action: "showCtxMenu", kind: "card", hasSel: selStr.length > 0, hasVal: true, isPinned: isPopPinned, hasImg: !!targetImg });
  }
});

popBody.addEventListener("scroll", () => {
  savedPopScrollTop = popBody.scrollTop;
});
popBody.addEventListener("click", (e) => {
  if (e.target.closest(".pop-check") || e.target.closest(".pop-link")) return;
  const selStr = window.getSelection()?.toString() || "";
  if (selStr.length > 0) {
    const off = getCaretOffsets(popView);
    enterPopoutEdit(null, off);
    return;
  }
  enterPopoutEdit({ x: e.clientX, y: e.clientY });
});

document.addEventListener("keydown", (e) => {
  if (!snLightbox.classList.contains("open")) return;
  if (e.key === "Escape") {
    e.preventDefault(); e.stopPropagation();
    closeLightbox();
  } else if (e.key === "ArrowLeft") {
    e.preventDefault(); stepLightbox(-1);
  } else if (e.key === "ArrowRight") {
    e.preventDefault(); stepLightbox(1);
  }
});

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg) return;
  if (msg.type === "copyImageDone") {
    if (msg.ok && snLightbox.classList.contains("open")) flashLightboxCopyOk();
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
        post({ action: "copyImage", dataUrl: canvas.toDataURL("image/png") });
      } catch {}
    };
    tmpImg.src = msg.dataUrl;
    return;
  }
  if (msg.type === "saveImageDone") {
    if (msg.fileName) delete pendingImgUrls[msg.fileName];
    return;
  }
  if (msg.type === "ctxCmd") {
    if (msg.cmd === "copySel" && pendingCtxSel) {
      post({ action: "copyItem", text: pendingCtxSel });
    } else if (msg.cmd === "copyImg" && pendingCtxImg) {
      copyImageElementToClipboard(pendingCtxImg);
    } else if (msg.cmd === "cardEdit") {
      enterPopoutEdit(pendingCtxPoint);
    } else if (msg.cmd === "cardPin") {
      post({ action: "togglePin" });
    } else if (msg.cmd === "cardCopy" && curNote) {
      post({ action: "copyItem", text: curNote.text || "" });
    } else if (msg.cmd === "cardDelete") {
      post({ action: "trashPopoutNote" });
    }
    return;
  }
  if (msg.type === "pasteText" && activeEditorEl) {
    insertPlainTextAtCaret(activeEditorEl, msg.text || "");
    return;
  }
  if (msg.type !== "popoutState") return;
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  curNoteId = msg.noteId || "";
  isDraftNote = !!msg.isDraft;
  isPopPinned = !!msg.pinned;
  popListBtn.title = msg.listTip || "Quick Note";
  popNewBtn.title = msg.addTip || "New note";
  popCtxFmtImgBtn.title = msg.addImageTip || "Add image (or paste Ctrl+V)";
  snLightboxCopyBtn.title = msg.copyImgTip || "Copy image";
  popPinBtn.title = msg.pinTip || "Pin on top";
  popPinBtn.classList.toggle("active", !!msg.pinned);
  popCloseBtn.title = msg.closeTip || "Close";
  ctxLabels = {
    cut: msg.ctxCut || "Cut",
    copy: msg.ctxCopy || "Copy",
    paste: msg.ctxPaste || "Paste",
    insertImg: msg.ctxInsertImg || "Insert image...",
    selectAll: msg.ctxSelectAll || "Select all"
  };

  let found = msg.note && msg.note.id === curNoteId ? msg.note : null;
  if (!found && msg.isDraft) {
    const nextColor = Number(msg.nextColor || 0) % 4;
    found = { id: curNoteId, updatedAt: Date.now(), text: "", color: nextColor };
  }
  if (!found) {
    post({ action: "closeWindow" });
    return;
  }
  curNote = found;
  const colorIdx = Number(found.color || 0) % 4;
  popApp.className = "pop-app c" + colorIdx + (msg.autoColor === false ? " no-color" : "");
  if (isEditing && activePopSession && !activePopSession.isDirty()) {
    activePopSession.syncFromNote(found);
  }
  renderPopout();
  if (msg.isDraft && !isEditing) enterPopoutEdit();
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}
