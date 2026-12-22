; ========================================================
; QuickNoteStorage.ahk - Lưu trữ dữ liệu & ảnh cho Quick Note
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
    tmpPath := outPath . ".tmp"
    try {
        if (FileExist(tmpPath))
            FileDelete(tmpPath)
        f := FileOpen(tmpPath, "w")
        f.RawWrite(buf, byteLen)
        f.Close()
        FileMove(tmpPath, outPath, 1)
        return true
    } catch {
        if (FileExist(tmpPath))
            try FileDelete(tmpPath)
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

GetStickyNoteBackupJsonPath() {
    return GetStickyNoteDataDir() . "\notes.json.bak"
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

; Kiểm tra nhanh JSON object không bị rỗng hoặc cắt cụt (cân bằng ngoặc {} ngoài chuỗi)
SN_IsLikelyValidJsonObject(raw) {
    s := Trim(raw, " `t`r`n")
    len := StrLen(s)
    if (len < 2 || SubStr(s, 1, 1) != "{" || SubStr(s, len, 1) != "}")
        return false
    depth := 0
    inStr := false
    esc := false
    Loop Parse, s {
        ch := A_LoopField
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
                depth += 1
            } else if (ch = "}") {
                depth -= 1
                if (depth < 0)
                    return false
            }
        }
    }
    return (!inStr && depth = 0)
}

_SN_TryParseNotesJsonFile(fp, &outJson) {
    outJson := ""
    if (!FileExist(fp))
        return false
    try {
        raw := Trim(FileRead(fp, "UTF-8"), " `t`r`n")
        if (SubStr(raw, 1, 1) = "{") {
            fixed := SN_SanitizeJsonRaw(raw)
            if (SN_IsLikelyValidJsonObject(fixed)) {
                outJson := fixed
                return (fixed = raw) ? 1 : 2
            }
        } else if (SubStr(raw, 1, 1) = "[") {
            if (SubStr(raw, StrLen(raw), 1) = "]") {
                migrated := '{"notes":' . SN_SanitizeJsonRaw(raw) . ',"trash":[]}'
                if (SN_IsLikelyValidJsonObject(migrated)) {
                    outJson := migrated
                    return 2
                }
            }
        }
    }
    return false
}

LoadStickyNoteDataJson() {
    jsonPath := GetStickyNoteJsonPath()
    parseRes := _SN_TryParseNotesJsonFile(jsonPath, &parsedJson)
    if (parseRes) {
        if (parseRes = 2)
            SaveStickyNoteDataJson(parsedJson, false)
        return parsedJson
    }

    ; Nếu notes.json bị thiếu hoặc hỏng/cắt cụt, tự động khôi phục từ bản dự phòng .bak
    bakPath := GetStickyNoteBackupJsonPath()
    if (_SN_TryParseNotesJsonFile(bakPath, &bakJson)) {
        SaveStickyNoteDataJson(bakJson, false)
        return bakJson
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
    payload := Trim(jsonObjStr, " `t`r`n")
    if (!SN_IsLikelyValidJsonObject(payload))
        return false

    fp := GetStickyNoteJsonPath()
    tmpFp := fp . ".tmp"
    bakFp := GetStickyNoteBackupJsonPath()
    try {
        if (FileExist(tmpFp))
            FileDelete(tmpFp)
        f := FileOpen(tmpFp, "w", "UTF-8")
        f.Write(payload)
        f.Close()

        if (!FileExist(tmpFp) || FileGetSize(tmpFp) <= 0) {
            if (FileExist(tmpFp))
                try FileDelete(tmpFp)
            return false
        }

        if (FileExist(fp) && _SN_TryParseNotesJsonFile(fp, &_))
            try FileCopy(fp, bakFp, 1)

        FileMove(tmpFp, fp, 1)
        if (markDirty)
            SN_MarkBackupDirty()
        return true
    } catch {
        if (FileExist(tmpFp))
            try FileDelete(tmpFp)
        return false
    }
}
