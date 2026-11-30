; MicMute.ahk - Quản lý tắt/bật Microphone (WASAPI Core Audio + Toggle / Push-to-Talk / Push-to-Mute + GDI+ OSD tự ẩn) (AutoHotkey v2)
#Requires AutoHotkey v2.0

global MicMuteEnabled := 1
global MicMuteHotkey := "^!m"
global MicPttHotkey := "CapsLock"
global MicPttInvert := 1
global MicMuteAllDevices := 1
global MicTargetDeviceId := ""
global MicMuteReleaseDelay := 200
global MicMuteOsdEnabled := 1
global MicMuteOsdDuration := 1500
global MicMuteBadgeEnabled := 1
global MicMuteBeepEnabled := 0
global MicMuteRegToggleHk := ""
global MicMuteRegPttDownHk := ""
global MicMuteRegPttUpHk := ""
global MicPttKeyHeld := false
global MicPttCapsPressTick := 0
global MicPttActionMode := ""
global MicPttLastActionMode := ""
global MicMutePendingRelease := false
global MicOsdGuiObj := ""
global hMicOsdGui := 0
global MicOsdVisible := false
global MicOsdAlpha := 255
global MicOsdBitmap := 0
global MicOsdW := 0, MicOsdH := 0, MicOsdX := 0, MicOsdY := 0
global MicBadgeGuiObj := ""
global hMicBadgeGui := 0
global MicBadgeVisible := false
global MicBadgeLastMuted := -1
global MicGdipModule := 0
global MicGdipToken := 0

InitMicMute() {
    global MicMuteEnabled, MicMuteHotkey, MicPttHotkey, MicPttInvert
    global MicMuteAllDevices, MicTargetDeviceId, MicMuteReleaseDelay
    global MicMuteOsdEnabled, MicMuteOsdDuration, MicMuteBadgeEnabled, MicMuteBeepEnabled
    global MicMuteRegToggleHk, MicMuteRegPttDownHk, MicMuteRegPttUpHk
    global MicPttKeyHeld, MicPttActionMode, MicPttLastActionMode, MicMutePendingRelease
    global hMicOsdGui, MicOsdVisible, MicOsdAlpha, MicOsdBitmap, MicOsdW, MicOsdH, MicOsdX, MicOsdY
    global hMicBadgeGui, MicBadgeVisible, MicBadgeLastMuted
    global MicGdipModule, MicGdipToken

    MicMuteEnabled       := 1
    MicMuteHotkey        := "^!m"
    MicPttHotkey         := "CapsLock"
    MicPttInvert         := 1
    MicMuteAllDevices    := 1
    MicTargetDeviceId    := ""
    MicMuteReleaseDelay  := 200
    MicMuteOsdEnabled    := 1
    MicMuteOsdDuration   := 1500
    MicMuteBadgeEnabled  := 1
    MicMuteBeepEnabled   := 0

    MicMuteRegToggleHk    := ""
    MicMuteRegPttDownHk   := ""
    MicMuteRegPttUpHk     := ""
    MicPttKeyHeld         := false
    MicPttActionMode      := ""
    MicPttLastActionMode  := ""
    MicMutePendingRelease := false

    hMicOsdGui   := 0
    MicOsdVisible := false
    MicOsdAlpha  := 255
    MicOsdBitmap := 0
    MicOsdW := 0, MicOsdH := 0, MicOsdX := 0, MicOsdY := 0

    hMicBadgeGui      := 0
    MicBadgeVisible   := false
    MicBadgeLastMuted := -1

    MicGdipModule := 0
    MicGdipToken  := 0

    LoadMicMuteSettings()
    ApplyMicMuteHotkey()
    UpdateMicBadge()
    SyncMicBadgeTimer()

    OnExit(CleanupMicMute)
}

LoadMicMuteSettings() {
    global MicMuteEnabled, MicMuteHotkey, MicPttHotkey, MicPttInvert
    global MicMuteAllDevices, MicTargetDeviceId, MicMuteReleaseDelay
    global MicMuteOsdEnabled, MicMuteOsdDuration, MicMuteBadgeEnabled, MicMuteBeepEnabled

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try {
        val := RegRead(regKey, "MicMuteEnabled")
        if (val != "")
            MicMuteEnabled := val ? 1 : 0
    }
    try {
        val := RegRead(regKey, "MicMuteHotkey")
        if (val != "")
            MicMuteHotkey := val
    }
    try {
        val := RegRead(regKey, "MicPttHotkey")
        if (val != "")
            MicPttHotkey := val
    }
    try {
        val := RegRead(regKey, "MicPttInvert")
        if (val != "")
            MicPttInvert := val ? 1 : 0
    }
    try {
        val := RegRead(regKey, "MicMuteAllDevices")
        if (val != "")
            MicMuteAllDevices := val ? 1 : 0
    }
    try MicTargetDeviceId := RegRead(regKey, "MicTargetDeviceId")
    try {
        val := RegRead(regKey, "MicMuteReleaseDelay")
        if (val != "") {
            val := Integer(val)
            if (val >= 0 && val <= 2000)
                MicMuteReleaseDelay := val
        }
    }
    try {
        val := RegRead(regKey, "MicMuteOsdEnabled")
        if (val != "")
            MicMuteOsdEnabled := val ? 1 : 0
    }
    try {
        val := RegRead(regKey, "MicMuteOsdDuration")
        if (val != "") {
            val := Integer(val)
            if (val >= 400 && val <= 10000)
                MicMuteOsdDuration := val
        }
    }
    try {
        val := RegRead(regKey, "MicMuteBadgeEnabled")
        if (val != "")
            MicMuteBadgeEnabled := val ? 1 : 0
    }
    try {
        val := RegRead(regKey, "MicMuteBeepEnabled")
        if (val != "")
            MicMuteBeepEnabled := val ? 1 : 0
    }
}

SaveMicMuteSettings() {
    global MicMuteEnabled, MicMuteHotkey, MicPttHotkey, MicPttInvert
    global MicMuteAllDevices, MicTargetDeviceId, MicMuteReleaseDelay
    global MicMuteOsdEnabled, MicMuteOsdDuration, MicMuteBadgeEnabled, MicMuteBeepEnabled

    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    try RegWrite(MicMuteEnabled, "REG_DWORD", regKey, "MicMuteEnabled")
    try RegWrite(MicMuteHotkey, "REG_SZ", regKey, "MicMuteHotkey")
    try RegWrite(MicPttHotkey, "REG_SZ", regKey, "MicPttHotkey")
    try RegWrite(MicPttInvert, "REG_DWORD", regKey, "MicPttInvert")
    try RegWrite(MicMuteAllDevices, "REG_DWORD", regKey, "MicMuteAllDevices")
    try RegWrite(MicTargetDeviceId, "REG_SZ", regKey, "MicTargetDeviceId")
    try RegWrite(MicMuteReleaseDelay, "REG_DWORD", regKey, "MicMuteReleaseDelay")
    try RegWrite(MicMuteOsdEnabled, "REG_DWORD", regKey, "MicMuteOsdEnabled")
    try RegWrite(MicMuteOsdDuration, "REG_DWORD", regKey, "MicMuteOsdDuration")
    try RegWrite(MicMuteBadgeEnabled, "REG_DWORD", regKey, "MicMuteBadgeEnabled")
    try RegWrite(MicMuteBeepEnabled, "REG_DWORD", regKey, "MicMuteBeepEnabled")
}

ApplyMicMuteHotkey() {
    global AllHotkeysEnabled, MicMuteEnabled, MicMuteHotkey, MicPttHotkey
    global MicMuteRegToggleHk, MicMuteRegPttDownHk, MicMuteRegPttUpHk

    if (MicMuteRegToggleHk != "") {
        try Hotkey(MicMuteRegToggleHk, MicToggleKeyHandler, "Off")
        MicMuteRegToggleHk := ""
    }
    if (MicMuteRegPttDownHk != "") {
        try Hotkey(MicMuteRegPttDownHk, MicPttKeyDownHandler, "Off")
        MicMuteRegPttDownHk := ""
    }
    if (MicMuteRegPttUpHk != "") {
        try Hotkey(MicMuteRegPttUpHk, MicPttKeyUpHandler, "Off")
        MicMuteRegPttUpHk := ""
    }

    if (!AllHotkeysEnabled || !MicMuteEnabled)
        return

    if (MicMuteHotkey != "") {
        try {
            Hotkey(MicMuteHotkey, MicToggleKeyHandler, "On")
            MicMuteRegToggleHk := MicMuteHotkey
        } catch {
            MicMuteRegToggleHk := ""
        }
    }

    if (MicPttHotkey != "") {
        isSingleMod := (MicPttHotkey ~= "i)^(L|R)(Ctrl|Shift|Alt|Win)$")
        hkPrefix := isSingleMod ? "~*" : "*"
        hkPtt := (SubStr(MicPttHotkey, 1, 1) = "*" || SubStr(MicPttHotkey, 1, 1) = "~") ? MicPttHotkey : (hkPrefix . MicPttHotkey)
        try {
            Hotkey(hkPtt, MicPttKeyDownHandler, "On")
            MicMuteRegPttDownHk := hkPtt
        } catch {
            MicMuteRegPttDownHk := ""
            return
        }
        hkPttUp := hkPtt . " Up"
        try {
            Hotkey(hkPttUp, MicPttKeyUpHandler, "On")
            MicMuteRegPttUpHk := hkPttUp
        } catch {
            MicMuteRegPttUpHk := ""
        }
    }
}

MicToggleKeyHandler(*) {
    global MicPttLastActionMode, MicMuteEnabled
    MicPttLastActionMode := ""
    if (MicMuteEnabled)
        ToggleMicMute(false)
}

MicPttKeyDownHandler(*) {
    HandleMicPttKeyDown()
}

MicPttKeyUpHandler(*) {
    HandleMicPttKeyUp()
}

HandleMicPttKeyDown() {
    global MicMuteEnabled, MicPttInvert, MicPttKeyHeld, MicPttCapsPressTick, MicPttActionMode, MicPttLastActionMode, MicMutePendingRelease, MicMuteOsdEnabled
    if (!MicMuteEnabled || MicPttKeyHeld)
        return
    MicPttKeyHeld := true
    MicPttCapsPressTick := A_TickCount

    if (MicMutePendingRelease) {
        SetTimer(MicMutePttReleaseTimer, 0)
        MicMutePendingRelease := false
        MicPttActionMode := "talk"
        MicPttLastActionMode := "talk"
        if (MicMuteOsdEnabled)
            ShowMicMuteOsd(false)
        SetTimer(MicMuteWatchKeyUpTimer, 30)
        return
    }

    curMuted := GetMicMuteState()
    if (curMuted = 1) {
        MicPttActionMode := "talk"
        MicPttLastActionMode := "talk"
        SetMicMuteState(false, true)
    } else if (curMuted = 0 && MicPttInvert) {
        MicPttActionMode := "mute"
        MicPttLastActionMode := "mute"
        SetMicMuteState(true, true)
    } else {
        MicPttActionMode := ""
        MicPttLastActionMode := ""
    }

    SetTimer(MicMuteWatchKeyUpTimer, 30)
}

HandleMicPttKeyUp() {
    global MicPttKeyHeld, MicPttCapsPressTick, MicPttHotkey, MicPttActionMode, MicPttLastActionMode, MicMuteReleaseDelay, MicMutePendingRelease
    if (!MicPttKeyHeld)
        return
    MicPttKeyHeld := false
    SetTimer(MicMuteWatchKeyUpTimer, 0)

    ; Nếu Push-to-Talk dùng CapsLock: nhấn nhả nhanh (< 250ms) vẫn bật/tắt CapsLock bình thường
    if (MicPttHotkey ~= "i)^CapsLock$" && (A_TickCount - MicPttCapsPressTick) < 250) {
        try SetCapsLockState(!GetKeyState("CapsLock", "T"))
    }

    MicPttLastActionMode := MicPttActionMode
    if (MicPttActionMode = "talk") {
        if (MicMuteReleaseDelay > 0) {
            MicMutePendingRelease := true
            SetTimer(MicMutePttReleaseTimer, -MicMuteReleaseDelay)
        } else {
            SetMicMuteState(true, true)
            MicPttLastActionMode := ""
        }
    } else if (MicPttActionMode = "mute") {
        SetMicMuteState(false, true)
        MicPttLastActionMode := ""
    }
    MicPttActionMode := ""
}

MicMutePttReleaseTimer() {
    global MicMutePendingRelease, MicPttKeyHeld, MicPttLastActionMode
    MicMutePendingRelease := false
    if (!MicPttKeyHeld) {
        SetMicMuteState(true, true)
        MicPttLastActionMode := ""
    }
}

MicMuteWatchKeyUpTimer() {
    global MicPttHotkey
    if (!IsMicHotkeyPhysicallyDown(MicPttHotkey))
        HandleMicPttKeyUp()
}

IsMicHotkeyPhysicallyDown(hk) {
    if (hk = "")
        return false
    baseKey := RegExReplace(hk, "^[*~$#!^+<>]+", "")
    if (baseKey = "")
        return false
    return GetKeyState(baseKey, "P") ? true : false
}

; ========================================================
; ĐIỀU KHIỂN MICROPHONE QUA WINDOWS CORE AUDIO (WASAPI COM)
; ========================================================
ToggleMicMute(showFeedback := true) {
    curMuted := GetMicMuteState()
    if (curMuted = -1)
        return -1
    newMuted := !curMuted
    SetMicMuteState(newMuted, showFeedback)
    return newMuted ? 1 : 0
}

GetMicMuteState() {
    global MicMuteAllDevices, MicTargetDeviceId
    device := 0, epVol := 0
    result := -1
    try {
        enumerator := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
        if (!MicMuteAllDevices && MicTargetDeviceId != "")
            try ComCall(5, enumerator, "WStr", MicTargetDeviceId, "Ptr*", &device)
        if (!device) {
            hr := ComCall(4, enumerator, "UInt", 1, "UInt", 0, "Ptr*", &device, "Int")
            if (hr != 0 || !device)
                try ComCall(4, enumerator, "UInt", 1, "UInt", 2, "Ptr*", &device)
        }
        if (device) {
            epVol := ActivateAudioEndpointVolume(device)
            if (epVol) {
                muted := 0
                if (ComCall(15, epVol, "Int*", &muted, "Int") = 0)
                    result := muted ? 1 : 0
            }
        }
    }
    if (epVol)
        ObjRelease(epVol)
    if (device)
        ObjRelease(device)
    return result
}

SetMicMuteState(mute, showFeedback := true) {
    global MicMuteAllDevices, MicTargetDeviceId, MicMuteOsdEnabled, MicMuteBeepEnabled

    bMute := mute ? 1 : 0
    changedAny := false
    collection := 0

    try {
        enumerator := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
        if (MicMuteAllDevices) {
            if (ComCall(3, enumerator, "UInt", 1, "UInt", 1, "Ptr*", &collection, "Int") = 0 && collection) {
                count := 0
                ComCall(3, collection, "UInt*", &count)
                Loop count {
                    idx := A_Index - 1
                    dev := 0, vol := 0
                    if (ComCall(4, collection, "UInt", idx, "Ptr*", &dev, "Int") = 0 && dev) {
                        vol := ActivateAudioEndpointVolume(dev)
                        if (vol) {
                            if (ComCall(14, vol, "Int", bMute, "Ptr", 0, "Int") = 0)
                                changedAny := true
                            ObjRelease(vol)
                        }
                        ObjRelease(dev)
                    }
                }
            }
        } else if (MicTargetDeviceId != "") {
            dev := 0, vol := 0
            if (ComCall(5, enumerator, "WStr", MicTargetDeviceId, "Ptr*", &dev, "Int") = 0 && dev) {
                vol := ActivateAudioEndpointVolume(dev)
                if (vol) {
                    if (ComCall(14, vol, "Int", bMute, "Ptr", 0, "Int") = 0)
                        changedAny := true
                    ObjRelease(vol)
                }
                ObjRelease(dev)
            }
        }

        if (!changedAny) {
            for role in [0, 2] {
                dev := 0, vol := 0
                if (ComCall(4, enumerator, "UInt", 1, "UInt", role, "Ptr*", &dev, "Int") = 0 && dev) {
                    vol := ActivateAudioEndpointVolume(dev)
                    if (vol) {
                        if (ComCall(14, vol, "Int", bMute, "Ptr", 0, "Int") = 0)
                            changedAny := true
                        ObjRelease(vol)
                    }
                    ObjRelease(dev)
                }
            }
        }
    }

    if (collection)
        ObjRelease(collection)

    if (changedAny) {
        UpdateMicBadge(bMute)
        if (showFeedback) {
            if (MicMuteOsdEnabled)
                ShowMicMuteOsd(bMute)
            if (MicMuteBeepEnabled)
                PlayMicMuteBeep(bMute)
        }
    }
    return changedAny
}

GetCaptureDevices() {
    devices := []
    collection := 0, defDev := 0
    defaultId := ""

    try {
        enumerator := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
        if (ComCall(4, enumerator, "UInt", 1, "UInt", 0, "Ptr*", &defDev, "Int") = 0 && defDev) {
            pDefId := 0
            if (ComCall(5, defDev, "Ptr*", &pDefId, "Int") = 0 && pDefId) {
                defaultId := StrGet(pDefId, "UTF-16")
                DllCall("ole32\CoTaskMemFree", "Ptr", pDefId)
            }
            ObjRelease(defDev)
        }

        if (ComCall(3, enumerator, "UInt", 1, "UInt", 1, "Ptr*", &collection, "Int") = 0 && collection) {
            count := 0
            ComCall(3, collection, "UInt*", &count)
            Loop count {
                idx := A_Index - 1
                dev := 0
                if (ComCall(4, collection, "UInt", idx, "Ptr*", &dev, "Int") = 0 && dev) {
                    devId := "", devName := ""
                    pId := 0
                    if (ComCall(5, dev, "Ptr*", &pId, "Int") = 0 && pId) {
                        devId := StrGet(pId, "UTF-16")
                        DllCall("ole32\CoTaskMemFree", "Ptr", pId)
                    }
                    devName := GetAudioDeviceFriendlyName(dev)
                    if (devId != "" && devName != "")
                        devices.Push({ id: devId, name: devName, isDefault: (devId = defaultId) })
                    ObjRelease(dev)
                }
            }
        }
    }
    if (collection)
        ObjRelease(collection)
    return devices
}

GetAudioDeviceFriendlyName(pDevice) {
    static pkeyFriendly := ""
    if (!IsObject(pkeyFriendly)) {
        pkeyFriendly := Buffer(20, 0)
        DllCall("ole32\CLSIDFromString", "WStr", "{A45C254E-DF1C-4EFD-8020-67D146A850E0}", "Ptr", pkeyFriendly.Ptr)
        NumPut("UInt", 14, pkeyFriendly, 16)
    }
    name := ""
    pProps := 0
    if (ComCall(4, pDevice, "UInt", 0, "Ptr*", &pProps, "Int") = 0 && pProps) {
        pv := Buffer(24, 0)
        if (ComCall(5, pProps, "Ptr", pkeyFriendly.Ptr, "Ptr", pv.Ptr, "Int") = 0) {
            if (NumGet(pv, 0, "UShort") = 31) {
                pStr := NumGet(pv, 8, "Ptr")
                if (pStr)
                    name := StrGet(pStr, "UTF-16")
            }
            DllCall("ole32\PropVariantClear", "Ptr", pv.Ptr)
        }
        ObjRelease(pProps)
    }
    return name
}

ActivateAudioEndpointVolume(pDevice) {
    static iidAudioEndpointVolume := ""
    if (!IsObject(iidAudioEndpointVolume)) {
        iidAudioEndpointVolume := Buffer(16, 0)
        DllCall("ole32\CLSIDFromString", "WStr", "{5CDF2C82-841E-4546-9722-0CF74078229A}", "Ptr", iidAudioEndpointVolume.Ptr)
    }
    pVol := 0
    hr := ComCall(3, pDevice, "Ptr", iidAudioEndpointVolume.Ptr, "UInt", 23, "Ptr", 0, "Ptr*", &pVol, "Int")
    return (hr = 0) ? pVol : 0
}

PlayMicMuteBeep(isMuted) {
    if (isMuted) {
        SoundBeep(520, 45)
        SoundBeep(390, 60)
    } else {
        SoundBeep(520, 45)
        SoundBeep(740, 60)
    }
}

; ========================================================
; GDI+ OSD TỰ ẨN
; ========================================================
EnsureMicGdip() {
    global MicGdipModule, MicGdipToken
    if (MicGdipToken)
        return true
    if (!MicGdipModule)
        MicGdipModule := DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    if (!MicGdipModule)
        return false
    si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
    NumPut("UInt", 1, si, 0)
    token := 0
    if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &token, "Ptr", si.Ptr, "Ptr", 0) != 0)
        return false
    MicGdipToken := token
    return true
}

ShowMicMuteOsd(isMuted) {
    global MicOsdGuiObj, hMicOsdGui, MicOsdVisible, MicOsdAlpha, MicMuteOsdDuration
    global MicPttKeyHeld, MicPttLastActionMode, MicOsdW, MicOsdH, MicOsdX, MicOsdY

    if (!EnsureMicGdip())
        return

    SetTimer(MicMuteOsdHoldTimer, 0)
    SetTimer(MicMuteOsdFadeTimer, 0)

    if (!hMicOsdGui) {
        MicOsdGuiObj := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x20 +E0x08000000")
        hMicOsdGui := MicOsdGuiObj.Hwnd
    }

    scale := A_ScreenDPI / 96.0
    osdW := Round(216 * scale)
    osdH := Round(58 * scale)

    MonitorGetWorkArea(1, &waLeft, &waTop, &waRight, &waBottom)
    osdX := Round(waLeft + (waRight - waLeft - osdW) / 2)
    osdY := Round(waBottom - osdH - 28 * scale)

    MicOsdW := osdW
    MicOsdH := osdH
    MicOsdX := osdX
    MicOsdY := osdY

    titleText := GetMicOsdTitle(isMuted)
    subText   := GetMicOsdSubtitle()

    if (!RenderMicOsdBitmap(osdW, osdH, scale, isMuted, titleText, subText))
        return

    MicOsdAlpha := 255
    PresentMicOsdBitmap(255)
    DllCall("ShowWindow", "Ptr", hMicOsdGui, "Int", 8)
    DllCall("SetWindowPos", "Ptr", hMicOsdGui, "Ptr", -1, "Int", osdX, "Int", osdY, "Int", osdW, "Int", osdH, "UInt", 0x0053)
    MicOsdVisible := true

    if (!MicPttKeyHeld) {
        duration := (MicMuteOsdDuration >= 400) ? MicMuteOsdDuration : 1500
        if (MicPttLastActionMode != "" && duration > 800)
            duration := 800
        SetTimer(MicMuteOsdHoldTimer, -duration)
    }
}

GetMicOsdTitle(isMuted) {
    if (IsSet(L)) {
        key := isMuted ? "Mic_OsdMuted" : "Mic_OsdUnmuted"
        val := L(key)
        if (val != "" && val != key)
            return val
    }
    return isMuted ? "Mic đã tắt" : "Mic đang bật"
}

GetMicOsdSubtitle() {
    global MicPttKeyHeld, MicPttActionMode, MicPttLastActionMode
    mode := MicPttKeyHeld ? MicPttActionMode : MicPttLastActionMode
    if (mode = "talk")
        return "Push-to-Talk"
    if (mode = "mute")
        return "Push-to-Mute"
    return "Microphone"
}

RenderMicOsdBitmap(w, h, scale, isMuted, titleText, subText) {
    global MicOsdBitmap

    if (MicOsdBitmap) {
        DllCall("DeleteObject", "Ptr", MicOsdBitmap)
        MicOsdBitmap := 0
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
    borderColor := isMuted ? 0x66FF4D4F : 0x662ECC71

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
    badgeFill := isMuted ? 0x33FF4D4F : 0x332ECC71
    accentColor := isMuted ? 0xFFFF5A5F : 0xFF34D399

    pBadgeBrush := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", badgeFill, "Ptr*", &pBadgeBrush)
    if (pBadgeBrush) {
        DllCall("gdiplus\GdipFillEllipse", "Ptr", pGraphics, "Ptr", pBadgeBrush, "Float", badgeX, "Float", badgeY, "Float", badgeSize, "Float", badgeSize)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBadgeBrush)
    }

    DrawMicVectorIcon(pGraphics, badgeX + badgeSize / 2.0, badgeY + badgeSize / 2.0, scale, accentColor, isMuted)

    textX := badgeX + badgeSize + 12.0 * scale
    textW := w - textX - 14.0 * scale
    DrawMicOsdText(pGraphics, titleText, textX, 9.0 * scale, textW, 22.0 * scale, 11.0 * scale, 1, 0xFFFFFFFF)
    DrawMicOsdText(pGraphics, subText,   textX, 30.0 * scale, textW, 18.0 * scale, 8.5 * scale,  0, 0xFFB8C0CC)

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)

    if (!hBitmap)
        return false

    MicOsdBitmap := hBitmap
    return true
}

CreateMicRoundedRectPath(x, y, w, h, r) {
    maxR := (w < h ? w : h) / 2.0
    if (r > maxR)
        r := maxR
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    if (!pPath)
        return 0
    d := r * 2.0
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x, "Float", y, "Float", d, "Float", d, "Float", 180.0, "Float", 90.0)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x + w - d, "Float", y, "Float", d, "Float", d, "Float", 270.0, "Float", 90.0)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x + w - d, "Float", y + h - d, "Float", d, "Float", d, "Float", 0.0, "Float", 90.0)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x, "Float", y + h - d, "Float", d, "Float", d, "Float", 90.0, "Float", 90.0)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)
    return pPath
}

DrawMicVectorIcon(pGraphics, cx, cy, scale, color, isMuted) {
    capW := 7.6 * scale
    capH := 12.5 * scale
    capX := cx - capW / 2.0
    capY := cy - 8.5 * scale
    pCapPath := CreateMicRoundedRectPath(capX, capY, capW, capH, capW / 2.0)
    if (pCapPath) {
        pBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &pBrush)
        if (pBrush) {
            DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBrush, "Ptr", pCapPath)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
        }
        DllCall("gdiplus\GdipDeletePath", "Ptr", pCapPath)
    }

    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", color, "Float", 1.8 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
        DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
        arcR := 6.6 * scale
        DllCall("gdiplus\GdipDrawArc", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - arcR, "Float", cy - 5.5 * scale, "Float", arcR * 2.0, "Float", 13.0 * scale, "Float", 0.0, "Float", 180.0)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx, "Float", cy + 7.5 * scale, "Float", cx, "Float", cy + 10.5 * scale)
        DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pPen, "Float", cx - 4.0 * scale, "Float", cy + 10.5 * scale, "Float", cx + 4.0 * scale, "Float", cy + 10.5 * scale)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }

    if (isMuted) {
        pSlashPen := 0
        DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFFFF5A5F, "Float", 2.2 * scale, "Int", 2, "Ptr*", &pSlashPen)
        if (pSlashPen) {
            DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pSlashPen, "Int", 2)
            DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pSlashPen, "Int", 2)
            DllCall("gdiplus\GdipDrawLine", "Ptr", pGraphics, "Ptr", pSlashPen, "Float", cx - 9.0 * scale, "Float", cy + 9.0 * scale, "Float", cx + 9.0 * scale, "Float", cy - 9.0 * scale)
            DllCall("gdiplus\GdipDeletePen", "Ptr", pSlashPen)
        }
    }
}

DrawMicOsdText(pGraphics, text, x, y, w, h, fontSize, isBold, color) {
    pFamily := 0, pFont := 0, pFormat := 0, pBrush := 0
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFamily)
    if (!pFamily)
        return
    DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", isBold ? 1 : 0, "Int", 3, "Ptr*", &pFont)
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0x1000, "UShort", 0, "Ptr*", &pFormat)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", color, "Ptr*", &pBrush)

    if (pFont && pFormat && pBrush) {
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFormat, "Int", 0)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFormat, "Int", 1)
        rectF := Buffer(16, 0)
        NumPut("Float", x, rectF, 0), NumPut("Float", y, rectF, 4)
        NumPut("Float", w, rectF, 8), NumPut("Float", h, rectF, 12)
        DllCall("gdiplus\GdipDrawString", "Ptr", pGraphics, "WStr", text, "Int", -1, "Ptr", pFont, "Ptr", rectF.Ptr, "Ptr", pFormat, "Ptr", pBrush)
    }

    if (pBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
    if (pFormat)
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFormat)
    if (pFont)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFamily)
}

PresentMicOsdBitmap(alpha) {
    global hMicOsdGui, MicOsdBitmap, MicOsdW, MicOsdH, MicOsdX, MicOsdY
    if (!hMicOsdGui || !MicOsdBitmap)
        return

    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", MicOsdBitmap, "Ptr")

    ptDst := Buffer(8, 0), NumPut("Int", MicOsdX, "Int", MicOsdY, ptDst)
    sz := Buffer(8, 0), NumPut("Int", MicOsdW, "Int", MicOsdH, sz)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0)
    NumPut("UChar", 0, "UChar", 0, "UChar", alpha, "UChar", 1, blend)

    DllCall("UpdateLayeredWindow", "Ptr", hMicOsdGui, "Ptr", hdcScreen, "Ptr", ptDst.Ptr, "Ptr", sz.Ptr, "Ptr", hdcMem, "Ptr", ptSrc.Ptr, "UInt", 0, "Ptr", blend.Ptr, "UInt", 2)

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
}

MicMuteOsdHoldTimer() {
    SetTimer(MicMuteOsdFadeTimer, 16)
}

MicMuteOsdFadeTimer() {
    global MicOsdAlpha
    MicOsdAlpha -= 24
    if (MicOsdAlpha <= 0) {
        MicOsdAlpha := 0
        SetTimer(MicMuteOsdFadeTimer, 0)
        HideMicMuteOsd()
    } else {
        PresentMicOsdBitmap(MicOsdAlpha)
    }
}

HideMicMuteOsd() {
    global hMicOsdGui, MicOsdVisible, MicOsdBitmap
    SetTimer(MicMuteOsdHoldTimer, 0)
    SetTimer(MicMuteOsdFadeTimer, 0)
    if (hMicOsdGui && MicOsdVisible) {
        DllCall("ShowWindow", "Ptr", hMicOsdGui, "Int", 0)
        MicOsdVisible := false
    }
    if (MicOsdBitmap) {
        DllCall("DeleteObject", "Ptr", MicOsdBitmap)
        MicOsdBitmap := 0
    }
}

SyncMicBadgeTimer() {
    global MicMuteEnabled, MicMuteBadgeEnabled
    if (MicMuteEnabled && MicMuteBadgeEnabled)
        SetTimer(MicBadgeSyncTimer, 600)
    else
        SetTimer(MicBadgeSyncTimer, 0)
}

MicBadgeSyncTimer() {
    UpdateMicBadge()
}

UpdateMicBadge(forceState := -1) {
    global MicMuteEnabled, MicMuteBadgeEnabled, MicBadgeLastMuted, MicBadgeVisible
    if (!MicMuteEnabled || !MicMuteBadgeEnabled) {
        MicBadgeLastMuted := -1
        HideMicBadge()
        return
    }
    isMuted := (forceState != -1) ? (forceState ? 1 : 0) : GetMicMuteState()
    if (isMuted = 1) {
        if (!MicBadgeVisible || MicBadgeLastMuted != 1)
            ShowMicBadge()
        MicBadgeLastMuted := 1
    } else {
        if (MicBadgeVisible)
            HideMicBadge()
        MicBadgeLastMuted := (isMuted = 0) ? 0 : -1
    }
}

ShowMicBadge() {
    global MicBadgeGuiObj, hMicBadgeGui, MicBadgeVisible
    if (!EnsureMicGdip())
        return

    if (!hMicBadgeGui) {
        MicBadgeGuiObj := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x20 +E0x08000000")
        hMicBadgeGui := MicBadgeGuiObj.Hwnd
    }

    scale := A_ScreenDPI / 96.0
    size := Round(38 * scale)

    MonitorGetWorkArea(1, &waLeft, &waTop, &waRight, &waBottom)
    bx := Round(waRight - size - 24 * scale)
    by := Round(waTop + 48 * scale)

    pBitmap := 0, pGraphics := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", size, "Int", size, "Int", 0, "Int", 0xE200B, "Ptr", 0, "Ptr*", &pBitmap)
    if (!pBitmap)
        return
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics)
    if (!pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return
    }

    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", pGraphics, "Int", 2)
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", pGraphics, "UInt", 0x00000000)

    pBgBrush := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xCC1C1E22, "Ptr*", &pBgBrush)
    if (pBgBrush) {
        DllCall("gdiplus\GdipFillEllipse", "Ptr", pGraphics, "Ptr", pBgBrush, "Float", 1.5, "Float", 1.5, "Float", size - 3.0, "Float", size - 3.0)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
    }
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0xAAFF4D4F, "Float", 1.3 * scale, "Int", 2, "Ptr*", &pPen)
    if (pPen) {
        DllCall("gdiplus\GdipDrawEllipse", "Ptr", pGraphics, "Ptr", pPen, "Float", 1.5, "Float", 1.5, "Float", size - 3.0, "Float", size - 3.0)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
    }

    DrawMicVectorIcon(pGraphics, size / 2.0, size / 2.0, scale * 0.85, 0xFFFF5A5F, true)

    hBitmap := 0
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", pBitmap, "Ptr*", &hBitmap, "UInt", 0x00000000)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    if (!hBitmap)
        return

    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldBmp := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hBitmap, "Ptr")

    ptDst := Buffer(8, 0), NumPut("Int", bx, "Int", by, ptDst)
    sz := Buffer(8, 0), NumPut("Int", size, "Int", size, sz)
    ptSrc := Buffer(8, 0)
    blend := Buffer(4, 0), NumPut("UChar", 0, "UChar", 0, "UChar", 185, "UChar", 1, blend)

    DllCall("UpdateLayeredWindow", "Ptr", hMicBadgeGui, "Ptr", hdcScreen, "Ptr", ptDst.Ptr, "Ptr", sz.Ptr, "Ptr", hdcMem, "Ptr", ptSrc.Ptr, "UInt", 0, "Ptr", blend.Ptr, "UInt", 2)

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteObject", "Ptr", hBitmap)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

    DllCall("ShowWindow", "Ptr", hMicBadgeGui, "Int", 8)
    DllCall("SetWindowPos", "Ptr", hMicBadgeGui, "Ptr", -1, "Int", bx, "Int", by, "Int", size, "Int", size, "UInt", 0x0053)
    MicBadgeVisible := true
}

HideMicBadge() {
    global hMicBadgeGui, MicBadgeVisible
    if (hMicBadgeGui && MicBadgeVisible) {
        DllCall("ShowWindow", "Ptr", hMicBadgeGui, "Int", 0)
        MicBadgeVisible := false
    }
}

CleanupMicMute(*) {
    global MicOsdGuiObj, MicBadgeGuiObj, hMicOsdGui, hMicBadgeGui, MicOsdBitmap, MicGdipToken, MicGdipModule
    SetTimer(MicMuteWatchKeyUpTimer, 0)
    SetTimer(MicMutePttReleaseTimer, 0)
    SetTimer(MicBadgeSyncTimer, 0)
    HideMicMuteOsd()
    HideMicBadge()
    if (IsObject(MicOsdGuiObj)) {
        try MicOsdGuiObj.Destroy()
        MicOsdGuiObj := ""
    }
    hMicOsdGui := 0
    if (IsObject(MicBadgeGuiObj)) {
        try MicBadgeGuiObj.Destroy()
        MicBadgeGuiObj := ""
    }
    hMicBadgeGui := 0
    if (MicOsdBitmap) {
        DllCall("DeleteObject", "Ptr", MicOsdBitmap)
        MicOsdBitmap := 0
    }
    if (MicGdipToken) {
        DllCall("gdiplus\GdiplusShutdown", "Ptr", MicGdipToken)
        MicGdipToken := 0
    }
    if (MicGdipModule) {
        DllCall("FreeLibrary", "Ptr", MicGdipModule)
        MicGdipModule := 0
    }
}

FormatMicHotkeyText(hk) {
    if (IsSet(FormatHotkeyText))
        return FormatHotkeyText(hk)
    return hk
}
