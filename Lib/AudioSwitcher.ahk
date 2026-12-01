; AudioSwitcher.ahk - Chuyển nhanh thiết bị phát âm thanh (AutoHotkey v2)
#Requires AutoHotkey v2.0

global AudioSwitchEnabled := 1
global AudioSwitchHotkey := "^!a"
global AudioSwitchSelectedIds := "" ; Danh sách ID cách nhau bởi "|" (rỗng = xoay vòng tất cả thiết bị đang bật)
global AudioSwitchOsdGui := ""
global AudioSwitchOsdHwnd := 0
global AudioSwitchOsdBitmap := 0
global AudioSwitchOsdAlpha := 255
global AudioSwitchOsdVisible := false
global AudioSwitchOsdX := 0
global AudioSwitchOsdY := 0
global AudioSwitchOsdW := 0
global AudioSwitchOsdH := 0

InitAudioSwitcher() {
    global AudioSwitchEnabled, AudioSwitchHotkey, AudioSwitchSelectedIds

    AudioSwitchEnabled := 1
    AudioSwitchHotkey := "^!a"
    AudioSwitchSelectedIds := ""

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try {
        vEn := RegRead(regKey, "AudioSwitchEnabled")
        if (vEn != "")
            AudioSwitchEnabled := vEn ? 1 : 0
    }
    try {
        vHk := RegRead(regKey, "AudioSwitchHotkey")
        AudioSwitchHotkey := vHk
    }
    try {
        vIds := RegRead(regKey, "AudioSwitchSelectedIds")
        AudioSwitchSelectedIds := vIds
    }

    ApplyAudioSwitchHotkey()
    OnExit(CleanupAudioSwitcher)
}

SaveAudioSwitcherSettings() {
    global AudioSwitchEnabled, AudioSwitchHotkey, AudioSwitchSelectedIds
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(AudioSwitchEnabled ? 1 : 0, "REG_DWORD", regKey, "AudioSwitchEnabled")
    try RegWrite(AudioSwitchHotkey, "REG_SZ", regKey, "AudioSwitchHotkey")
    try RegWrite(AudioSwitchSelectedIds, "REG_SZ", regKey, "AudioSwitchSelectedIds")
}

ApplyAudioSwitchHotkey() {
    global AllHotkeysEnabled, AudioSwitchEnabled, AudioSwitchHotkey
    static regHk := ""

    if (regHk != "") {
        try Hotkey(regHk, AudioSwitchHotkeyHandler, "Off")
        regHk := ""
    }
    if (AllHotkeysEnabled && AudioSwitchEnabled && AudioSwitchHotkey != "") {
        try {
            Hotkey(AudioSwitchHotkey, AudioSwitchHotkeyHandler, "On")
            regHk := AudioSwitchHotkey
        }
    }
}

AudioSwitchHotkeyHandler(*) {
    Send("{Blind}{vkE8}")
    CycleAudioOutputDevice()
}

GetPlaybackDevices() {
    devices := []
    defaultId := ""
    collection := 0
    defDev := 0

    try {
        enumerator := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
        if (ComCall(4, enumerator, "UInt", 0, "UInt", 0, "Ptr*", &defDev, "Int") = 0 && defDev) {
            pDefId := 0
            if (ComCall(5, defDev, "Ptr*", &pDefId, "Int") = 0 && pDefId) {
                defaultId := StrGet(pDefId, "UTF-16")
                DllCall("Ole32\CoTaskMemFree", "Ptr", pDefId)
            }
            ObjRelease(defDev)
            defDev := 0
        }

        if (ComCall(3, enumerator, "UInt", 0, "UInt", 1, "Ptr*", &collection, "Int") = 0 && collection) {
            count := 0
            ComCall(3, collection, "UInt*", &count)
            Loop count {
                idx := A_Index - 1
                dev := 0
                if (ComCall(4, collection, "UInt", idx, "Ptr*", &dev, "Int") = 0 && dev) {
                    devId := ""
                    pId := 0
                    if (ComCall(5, dev, "Ptr*", &pId, "Int") = 0 && pId) {
                        devId := StrGet(pId, "UTF-16")
                        DllCall("Ole32\CoTaskMemFree", "Ptr", pId)
                    }
                    devName := IsSet(GetAudioDeviceFriendlyName) ? GetAudioDeviceFriendlyName(dev) : ReadAudioPlaybackFriendlyName(dev)
                    if (devId != "") {
                        if (devName = "")
                            devName := devId
                        devices.Push({ id: devId, name: devName, isDefault: (devId = defaultId) })
                    }
                    ObjRelease(dev)
                }
            }
        }
    }
    if (collection)
        ObjRelease(collection)
    return devices
}

ReadAudioPlaybackFriendlyName(dev) {
    propStore := 0
    name := ""
    try {
        if (ComCall(4, dev, "UInt", 0, "Ptr*", &propStore, "Int") = 0 && propStore) {
            pkey := Buffer(20, 0)
            DllCall("Ole32\CLSIDFromString", "WStr", "{A45C254E-DF1C-4EFD-8020-67D146A850E0}", "Ptr", pkey.Ptr)
            NumPut("UInt", 14, pkey, 16)
            pv := Buffer(24, 0)
            if (ComCall(5, propStore, "Ptr", pkey.Ptr, "Ptr", pv.Ptr, "Int") = 0) {
                vt := NumGet(pv, 0, "UShort")
                if (vt = 31) {
                    pStr := NumGet(pv, 8, "Ptr")
                    if (pStr)
                        name := StrGet(pStr, "UTF-16")
                }
                DllCall("Ole32\PropVariantClear", "Ptr", pv.Ptr)
            }
            ObjRelease(propStore)
        }
    }
    return name
}

SetDefaultAudioPlaybackDevice(devId) {
    if (devId = "")
        return false
    ok := false
    ; IPolicyConfig (Win7/8/10/11) & IPolicyConfigVista fallback
    for pair in [
        ["{870AF99C-171D-4F9E-AF0D-E63DF40C2BC9}", "{F8679F50-850A-41CF-9C72-430F290290C8}"],
        ["{294935CE-F637-4E7C-A41B-AB255460B862}", "{568B9108-44BF-40B4-9006-86AFE5B5A620}"]
    ] {
        try {
            policy := ComObject(pair[1], pair[2])
            for role in [0, 1, 2] { ; eConsole, eMultimedia, eCommunications
                if (ComCall(13, policy, "WStr", devId, "UInt", role, "Int") = 0)
                    ok := true
            }
            if (ok)
                return true
        }
    }
    return false
}

CycleAudioOutputDevice() {
    global AudioSwitchEnabled, AudioSwitchSelectedIds
    if (!AudioSwitchEnabled)
        return

    allDevs := GetPlaybackDevices()
    if (allDevs.Length = 0) {
        ShowAudioSwitchOsd(L("Audio_NoDevices"), false)
        return
    }

    candidates := []
    if (Trim(AudioSwitchSelectedIds) != "") {
        selectedMap := Map()
        for _, id in StrSplit(AudioSwitchSelectedIds, "|") {
            if (id != "")
                selectedMap[id] := true
        }
        for _, d in allDevs {
            if (selectedMap.Has(d.id))
                candidates.Push(d)
        }
    }
    if (candidates.Length = 0)
        candidates := allDevs

    if (candidates.Length = 1) {
        SetDefaultAudioPlaybackDevice(candidates[1].id)
        ShowAudioSwitchOsd(candidates[1].name, true)
        return
    }

    curIdx := 0
    for idx, d in candidates {
        if (d.isDefault) {
            curIdx := idx
            break
        }
    }
    nextIdx := (curIdx >= candidates.Length || curIdx = 0) ? 1 : (curIdx + 1)
    nextDev := candidates[nextIdx]
    if (SetDefaultAudioPlaybackDevice(nextDev.id))
        ShowAudioSwitchOsd(nextDev.name, true)
}

ShowAudioSwitchOsd(deviceName, success := true) {
    global AudioSwitchOsdGui, AudioSwitchOsdHwnd, AudioSwitchOsdAlpha, AudioSwitchOsdVisible
    global AudioSwitchOsdX, AudioSwitchOsdY, AudioSwitchOsdW, AudioSwitchOsdH

    if (IsSet(EnsureMicGdip) && !EnsureMicGdip())
        return

    SetTimer(AudioSwitchOsdHoldTimer, 0)
    SetTimer(AudioSwitchOsdFadeTimer, 0)

    if (!AudioSwitchOsdHwnd) {
        AudioSwitchOsdGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x20 +E0x08000000")
        AudioSwitchOsdHwnd := AudioSwitchOsdGui.Hwnd
    }

    scale := A_ScreenDPI / 96.0
    measuredW := MeasureAudioOsdTextWidth(deviceName, 10.5 * scale, 1)
    subMeasuredW := MeasureAudioOsdTextWidth(L("Audio_OsdTitle"), 8.5 * scale, 0)
    maxTextW := Max(measuredW, subMeasuredW)
    osdW := Max(Round(280 * scale), Min(Round(540 * scale), Round(86 * scale + maxTextW)))
    osdH := Round(58 * scale)

    MonitorGetWorkArea(1, &waL, &waT, &waR, &waB)
    osdX := Round(waL + (waR - waL - osdW) / 2)
    osdY := Round(waB - osdH - 28 * scale)

    AudioSwitchOsdW := osdW
    AudioSwitchOsdH := osdH
    AudioSwitchOsdX := osdX
    AudioSwitchOsdY := osdY

    if (!RenderAudioSwitchOsdBitmap(osdW, osdH, scale, deviceName, L("Audio_OsdTitle"), success))
        return

    AudioSwitchOsdAlpha := 255
    PresentAudioSwitchOsdBitmap(255)
    DllCall("ShowWindow", "Ptr", AudioSwitchOsdHwnd, "Int", 8)
    DllCall("SetWindowPos", "Ptr", AudioSwitchOsdHwnd, "Ptr", -1, "Int", osdX, "Int", osdY, "Int", osdW, "Int", osdH, "UInt", 0x0053)
    AudioSwitchOsdVisible := true

    SetTimer(AudioSwitchOsdHoldTimer, -1600)
}

MeasureAudioOsdTextWidth(text, fontSize, isBold := 0) {
    pBmp := 0, pG := 0, pFamily := 0, pFont := 0, pFormat := 0
    w := 0.0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 16, "Int", 16, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBmp)
    if (!pBmp)
        return StrLen(text) * 9.0
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBmp, "Ptr*", &pG)
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFamily)
    if (pG && pFamily) {
        DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", isBold ? 1 : 0, "Int", 3, "Ptr*", &pFont)
        DllCall("gdiplus\GdipCreateStringFormat", "Int", 0x1000, "UShort", 0, "Ptr*", &pFormat)
        if (pFont && pFormat) {
            layoutRc := Buffer(16, 0)
            NumPut("Float", 0.0, layoutRc, 0), NumPut("Float", 0.0, layoutRc, 4), NumPut("Float", 2000.0, layoutRc, 8), NumPut("Float", 100.0, layoutRc, 12)
            outRc := Buffer(16, 0)
            DllCall("gdiplus\GdipMeasureString", "Ptr", pG, "WStr", text, "Int", -1, "Ptr", pFont, "Ptr", layoutRc.Ptr, "Ptr", pFormat, "Ptr", outRc.Ptr, "Int*", 0, "Int*", 0)
            w := NumGet(outRc, 8, "Float") + 16.0
        }
    }
    if (pFormat)
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFormat)
    if (pFont)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    if (pFamily)
        DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFamily)
    if (pG)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pG)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
    return (w > 0) ? w : (StrLen(text) * 9.0)
}

TestAudioSwitchOsd(*) {
    allDevs := GetPlaybackDevices()
    devName := L("Audio_OsdTitle")
    for _, d in allDevs {
        if (d.isDefault) {
            devName := d.name
            break
        }
    }
    if (devName = L("Audio_OsdTitle") && allDevs.Length > 0)
        devName := allDevs[1].name
    ShowAudioSwitchOsd(devName, true)
}

RenderAudioSwitchOsdBitmap(w, h, scale, titleText, subText, success := true) {
    global AudioSwitchOsdBitmap

    if (AudioSwitchOsdBitmap) {
        DllCall("DeleteObject", "Ptr", AudioSwitchOsdBitmap)
        AudioSwitchOsdBitmap := 0
    }

    pBitmap := 0, pGraphics := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBitmap)
    if (!pBitmap)
        return false

    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics)
    if (!pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return false
    }

    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", pGraphics, "Int", 2)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", 0x00000000)

    radius := h / 2.0
    bgColor := 0xE81C1E22
    borderColor := success ? 0x6638BDF8 : 0x66FF4D4F

    pPath := CreateMicRoundedRectPath(1.0, 1.0, w - 2.0, h - 2.0, radius - 1.0)
    if (pPath) {
        pBgBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", bgColor, "Ptr*", &pBgBrush)
        if (pBgBrush) {
            DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBgBrush, "Ptr", pPath)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
        }
        pBorderPen := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", borderColor, "Float", 1.2 * scale, "Int", 2, "Ptr*", &pBorderPen)
        if (pBorderPen) {
            DllCall("gdiplus\GdipDrawPath", "Ptr", pGraphics, "Ptr", pBorderPen, "Ptr", pPath)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pBorderPen)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    }

    badgeSize := 36.0 * scale
    badgeX := 11.0 * scale
    badgeY := (h - badgeSize) / 2.0
    badgeFill := success ? 0x3338BDF8 : 0x33FF4D4F
    accentColor := success ? 0xFF38BDF8 : 0xFFFF5A5F

    pBadgeBrush := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", badgeFill, "Ptr*", &pBadgeBrush)
    if (pBadgeBrush) {
        DllCall("gdiplus\GdipFillEllipse", "Ptr", pGraphics, "Ptr", pBadgeBrush, "Float", badgeX, "Float", badgeY, "Float", badgeSize, "Float", badgeSize)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBadgeBrush)
    }

    DrawAudioSpeakerVectorIcon(pGraphics, badgeX + badgeSize / 2.0, badgeY + badgeSize / 2.0, scale, accentColor)

    textX := badgeX + badgeSize + 12.0 * scale
    textW := w - textX - 16.0 * scale
    DrawMicOsdText(pGraphics, titleText, textX, 9.0 * scale, textW, 22.0 * scale, 10.5 * scale, 1, 0xFFFFFFFF)
    DrawMicOsdText(pGraphics, subText,   textX, 30.0 * scale, textW, 18.0 * scale, 8.5 * scale,  0, 0xFFB8C0CC)

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)

    if (!hBitmap)
        return false

    AudioSwitchOsdBitmap := hBitmap
    return true
}

DrawAudioSpeakerVectorIcon(pGraphics, cx, cy, scale, color) {
    ; Thân loa đối xứng 6 điểm
    pts := Buffer(48, 0)
    NumPut("Float", cx - 8.0 * scale, pts, 0),  NumPut("Float", cy - 3.2 * scale, pts, 4)
    NumPut("Float", cx - 3.8 * scale, pts, 8),  NumPut("Float", cy - 3.2 * scale, pts, 12)
    NumPut("Float", cx + 1.2 * scale, pts, 16), NumPut("Float", cy - 7.2 * scale, pts, 20)
    NumPut("Float", cx + 1.2 * scale, pts, 24), NumPut("Float", cy + 7.2 * scale, pts, 28)
    NumPut("Float", cx - 3.8 * scale, pts, 32), NumPut("Float", cy + 3.2 * scale, pts, 36)
    NumPut("Float", cx - 8.0 * scale, pts, 40), NumPut("Float", cy + 3.2 * scale, pts, 44)
    pPoly := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPoly)
    if (pPoly) {
        DllCall("gdiplus\GdipAddPathPolygon", "Ptr", pPoly, "Ptr", pts.Ptr, "Int", 6)
        pBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &pBrush)
        if (pBrush) {
            DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBrush, "Ptr", pPoly)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPoly)
    }
    ; Sóng âm
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.7 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipDrawArc", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - 1.5 * scale, "Float", cy - 4.5 * scale, "Float", 7.0 * scale, "Float", 9.0 * scale, "Float", -55.0, "Float", 110.0)
        DllCall("gdiplus\GdipDrawArc", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - 2.5 * scale, "Float", cy - 7.5 * scale, "Float", 12.0 * scale, "Float", 15.0 * scale, "Float", -55.0, "Float", 110.0)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }
}

PresentAudioSwitchOsdBitmap(alpha := 255) {
    global AudioSwitchOsdHwnd, AudioSwitchOsdBitmap, AudioSwitchOsdX, AudioSwitchOsdY, AudioSwitchOsdW, AudioSwitchOsdH
    if (!AudioSwitchOsdHwnd || !AudioSwitchOsdBitmap)
        return
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", AudioSwitchOsdBitmap, "Ptr")

    ptDst := Buffer(8, 0), NumPut("Int", AudioSwitchOsdX, "Int", AudioSwitchOsdY, ptDst)
    sz := Buffer(8, 0), NumPut("Int", AudioSwitchOsdW, "Int", AudioSwitchOsdH, sz)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0)
    NumPut("UChar", 0, "UChar", 0, "UChar", alpha, "UChar", 1, blend)

    DllCall("UpdateLayeredWindow", "Ptr", AudioSwitchOsdHwnd, "Ptr", hdcScreen, "Ptr", ptDst.Ptr, "Ptr", sz.Ptr, "Ptr", hdcMem, "Ptr", ptSrc.Ptr, "UInt", 0, "Ptr", blend.Ptr, "UInt", 2)

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
}

AudioSwitchOsdHoldTimer() {
    SetTimer(AudioSwitchOsdFadeTimer, 16)
}

AudioSwitchOsdFadeTimer() {
    global AudioSwitchOsdAlpha
    AudioSwitchOsdAlpha -= 24
    if (AudioSwitchOsdAlpha <= 0) {
        AudioSwitchOsdAlpha := 0
        SetTimer(AudioSwitchOsdFadeTimer, 0)
        HideAudioSwitchOsd()
    } else {
        PresentAudioSwitchOsdBitmap(AudioSwitchOsdAlpha)
    }
}

HideAudioSwitchOsd(*) {
    global AudioSwitchOsdHwnd, AudioSwitchOsdVisible, AudioSwitchOsdBitmap
    SetTimer(AudioSwitchOsdHoldTimer, 0)
    SetTimer(AudioSwitchOsdFadeTimer, 0)
    if (AudioSwitchOsdHwnd && AudioSwitchOsdVisible) {
        DllCall("ShowWindow", "Ptr", AudioSwitchOsdHwnd, "Int", 0)
        AudioSwitchOsdVisible := false
    }
    if (AudioSwitchOsdBitmap) {
        DllCall("DeleteObject", "Ptr", AudioSwitchOsdBitmap)
        AudioSwitchOsdBitmap := 0
    }
}

CleanupAudioSwitcher(*) {
    global AudioSwitchOsdGui, AudioSwitchOsdHwnd
    HideAudioSwitchOsd()
    if (IsObject(AudioSwitchOsdGui)) {
        try AudioSwitchOsdGui.Destroy()
        AudioSwitchOsdGui := ""
    }
    AudioSwitchOsdHwnd := 0
}
