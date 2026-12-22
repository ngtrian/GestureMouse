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
    if (FileExist(icoPath))
        return icoPath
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
; (Các hàm lưu trữ dữ liệu & ảnh đã được tách sang Lib\QuickNoteStorage.ahk)

; (Các hàm Backup/ZIP/Cloud đã được tách sang Lib\QuickNoteBackup.ahk)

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
            colorIdx := Mod(Integer(cm[1]) + 1, 10)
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
    global GM_IsWorkerUI
    if (!GM_IsWorkerUI) {
        WorkerIPC_SendToUI("SHOW_STICKYNOTE", noActivate ? "1" : "0")
        return
    }
    _QuickNote_ShowLocal(noActivate)
}

PrewarmQuickNoteWebView() {
    global SN_Gui, SN_Hwnd
    if (IsObject(SN_Gui) && SN_Hwnd && DllCall("IsWindow", "Ptr", SN_Hwnd))
        return
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    _QuickNote_CreateHost(isDark, false, true)
}

_QuickNote_ShowLocal(noActivate := false) {
    global SN_Gui, SN_Hwnd, SN_WV, SN_WebReady, SN_IsVisible
    global SN_Collapsed, SN_IsDark, SN_UserResized, SN_AutoHide

    SN_UserResized := false
    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    SN_IsDark := isDark

    if (IsObject(SN_Gui) && SN_Hwnd && DllCall("IsWindow", "Ptr", SN_Hwnd)) {
        if (!IsObject(SN_WV)) {
            try SN_Gui.Destroy()
            SN_Gui := 0, SN_Hwnd := 0, SN_WebReady := false
            _QuickNote_CreateHost(isDark, true, noActivate)
            return
        }
        if (SN_Collapsed)
            ToggleStickyNoteCollapse()
        SN_Gui.BackColor := isDark ? "1E2028" : "FFFFFF"
        try SN_BodyHost.Opt("Background" . (isDark ? "1E2028" : "FFFFFF"))
        try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)
        try SN_Gui.Opt(SN_Pinned ? "+AlwaysOnTop" : "-AlwaysOnTop")
        SN_WV.SetVisible(true)
        SN_WV.Resize()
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

    _QuickNote_CreateHost(isDark, true, noActivate)
}

_QuickNote_CreateHost(isDark, showNow := true, noActivate := false) {
    global SN_Gui, SN_Hwnd, SN_BodyHost, SN_WV, SN_WebReady, SN_IsVisible
    global SN_Pinned, SN_TrashOpen, SN_SettingsOpen, SN_Collapsed, SN_AutoHide
    global SN_LastX, SN_LastY, SN_LastWidth, SN_LastExpandedH, SN_IsDark

    SN_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF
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
    showOpts := (showNow ? (noActivate ? "NoActivate " : "") : "Hide ") . "x" . px . " y" . py . " w" . initW . " h" . initH
    g.Show(showOpts)

    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SN_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    SN_IsVisible := showNow
    if (showNow)
        SaveStickyNoteWinState()
    try {
        SN_WV := WebView2Host(SN_BodyHost, "", OnStickyNoteWebReady, bgArgb)
        SN_WV.OnMessage := OnStickyNoteWebMessage
        if (!showNow)
            SN_WV.SetVisible(false)
    }
    if (showNow && SN_AutoHide)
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
    global SN_Hwnd
    if (SN_Hwnd && !DllCall("IsWindowVisible", "Ptr", SN_Hwnd))
        wv.SetVisible(false)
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
                if (SaveStickyNoteDataJson(SN_SanitizeJsonRaw(dj))) {
                    SyncAllStickyNotePopouts()
                } else {
                    SN_LogClientError("main", "saveData", "SaveStickyNoteDataJson rejected payload", "")
                    if (IsObject(SN_WV))
                        try SN_WV.PostWebMessageAsJson('{"type":"syncError","message":"Sync error: failed to save note data"}')
                }
            } else {
                SN_LogClientError("main", "saveData", "Invalid JSON payload", dj)
                if (IsObject(SN_WV))
                    try SN_WV.PostWebMessageAsJson('{"type":"syncError","message":"Sync error: invalid note data payload"}')
            }
        case "logClientError":
            src := SN_ExtractRawJsonStr(jsonStr, "source")
            ctx := SN_ExtractRawJsonStr(jsonStr, "context")
            msg := SN_ExtractRawJsonStr(jsonStr, "message")
            stk := SN_ExtractRawJsonStr(jsonStr, "stack")
            SN_LogClientError(src != "" ? src : "main", ctx, msg, stk)
            if ((ctx = "fatal" || ctx = "renderCrash") && IsObject(SN_WV)) {
                static lastReloadTick := 0
                if (A_TickCount - lastReloadTick > 10000) {
                    lastReloadTick := A_TickCount
                    SN_WebReady := false
                    try SN_WV.NavigateToString(GetStickyNoteHtml())
                }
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
    static cachedGdList := [], cachedOdList := [], cloudScanned := false, lastSentLang := ""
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
    if (mode = "settings" || (!cloudScanned && SN_SettingsOpen)) {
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

; (Các hàm tài nguyên UI dùng chung đã được tách sang Lib\QuickNoteAssets.ahk)
SN_LogClientError(source, context, message, stack := "") {
    try {
        logDir := EnvGet("LOCALAPPDATA") . "\GestureMouse"
        if (!DirExist(logDir))
            DirCreate(logDir)
        logPath := logDir . "\quicknote_error.log"
        ts := FormatTime(A_Now, "yyyy-MM-dd HH:mm:ss")
        line := "[" . ts . "] [" . source . ":" . context . "] " . message
        if (stack != "")
            line .= " | " . StrReplace(StrReplace(stack, "`r", " "), "`n", " -> ")
        FileAppend(line . "`n", logPath, "UTF-8")
    }
}

GetStickyNoteHtml() {
    html := SN_LoadNoteEditorAsset("quicknote.html")
    if (html = "")
        return "<!DOCTYPE html><html><body>Missing quicknote.html</body></html>"
    html := StrReplace(html, "{{SHARED_CTX_MENU_CSS}}", SN_GetSharedCtxMenuCss())
    html := StrReplace(html, "{{SHARED_NOTE_EDITOR_CSS}}", SN_GetSharedNoteEditorCss())
    html := StrReplace(html, "{{SHARED_KEEP_THUMBS_CSS}}", SN_GetSharedKeepThumbsCss())
    html := StrReplace(html, "{{SHARED_LIGHTBOX_CSS}}", SN_GetSharedLightboxCss())
    html := StrReplace(html, "{{SHARED_LIGHTBOX_HTML}}", SN_GetSharedLightboxHtml())
    html := StrReplace(html, "{{SHARED_IMAGE_JS}}", SN_GetSharedImageJs())
    html := StrReplace(html, "{{SHARED_LIGHTBOX_JS}}", SN_GetSharedLightboxJs())
    html := StrReplace(html, "{{SHARED_NOTE_EDITOR_JS}}", SN_GetSharedNoteEditorJs())
    return html
}


; ========================================================
; QuickNote Pop-out Window (Cửa sổ riêng cho từng ghi chú)
; ========================================================

; (Các hàm Pop-out đã được tách sang Lib\QuickNotePopout.ahk)
