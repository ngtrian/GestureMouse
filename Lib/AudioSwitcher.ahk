; AudioSwitcher.ahk - Chuyển nhanh thiết bị phát âm thanh (AutoHotkey v2)
#Requires AutoHotkey v2.0

global AudioSwitchEnabled := 1
global AudioSwitchHotkey := "^!a"
global AudioSwitchSelectedIds := "" ; Danh sách ID cách nhau bởi "|" (rỗng = xoay vòng tất cả thiết bị đang bật)
global AudioSwitchOsdGui := ""
global AudioSwitchOsdHwnd := 0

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
    global AudioSwitchOsdGui, AudioSwitchOsdHwnd

    SetTimer(HideAudioSwitchOsd, 0)
    if (IsObject(AudioSwitchOsdGui)) {
        try AudioSwitchOsdGui.Destroy()
        AudioSwitchOsdGui := ""
    }
    AudioSwitchOsdHwnd := 0

    isDark := (IsSet(LoadSettingsTheme) && LoadSettingsTheme() = "dark")
    bgCol := isDark ? "1E2028" : "FFFFFF"
    subCol := isDark ? "94A3B8" : "64748B"
    titleCol := isDark ? "F8FAFC" : "0F172A"
    borderCol := isDark ? 0x00443B34 : 0x00E8DFD5

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
    g.BackColor := bgCol
    g.MarginX := 16
    g.MarginY := 12
    g.SetFont("s9 c" . subCol, "Segoe UI")
    g.AddText("xm ym", (success ? "🔊 " : "⚠ ") . L("Audio_OsdTitle"))
    g.SetFont("s10.5 Bold c" . titleCol, "Segoe UI")
    g.AddText("xm y+3 w290", deviceName)

    g.Show("AutoSize NoActivate Hide")
    g.GetPos(, , &gw, &gh)
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    px := waL + ((waR - waL - gw) // 2)
    py := waB - gh - 48
    g.Show("x" . px . " y" . py . " NoActivate")

    AudioSwitchOsdGui := g
    AudioSwitchOsdHwnd := g.Hwnd
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "UInt", 34, "UInt*", borderCol, "UInt", 4)
    SetTimer(HideAudioSwitchOsd, -1600)
}

HideAudioSwitchOsd(*) {
    global AudioSwitchOsdGui, AudioSwitchOsdHwnd
    SetTimer(HideAudioSwitchOsd, 0)
    if (IsObject(AudioSwitchOsdGui)) {
        try AudioSwitchOsdGui.Destroy()
        AudioSwitchOsdGui := ""
    }
    AudioSwitchOsdHwnd := 0
}

CleanupAudioSwitcher(*) {
    HideAudioSwitchOsd()
}
