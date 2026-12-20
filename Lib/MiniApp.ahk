; ========================================================
; MiniApp.ahk - Mini App WebView2 & Dashboard Popout (AutoHotkey v2)
; ========================================================
#Requires AutoHotkey v2.0

global MiniApp_List := []
global MiniApp_Windows := Map()      ; id -> { gui, wv, headerGui, headerTimer, hoverActive, menuOpen, app, ... }
global MiniApp_HwndToId := Map()     ; hwnd -> id
global MiniApp_TrayMap := Map()      ; uID -> id
global MiniApp_IdToTray := Map()     ; id -> uID
global MiniApp_NextTrayId := 5100
global MiniApp_TrayMsgGui := 0
global MiniApp_ActiveTrayMenu := 0
global MiniApp_DashGui := 0
global MiniApp_DashWV := 0
global MiniApp_DashReady := false
global MiniApp_DashVisible := false
global MiniApp_DashLastHideTick := 0
global MiniApp_DashSuppressBlur := false
global MiniApp_MenuGui := 0
global MiniApp_MenuWV := 0
global MiniApp_MenuReady := false
global MiniApp_MenuVisible := false
global MiniApp_MenuLastHideTick := 0
global MiniApp_MenuWin := ""
global MiniApp_Initialized := false
global MiniApp_HooksInstalled := false
global MiniApp_MobileUA := "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36"
global MiniApp_WM_TRAY := 0x8101
global MiniApp_DASH_TRAY_UID := 5099
global MiniApp_DashTrayAdded := false
global MiniApp_IconBig := 0
global MiniApp_IconSmall := 0
global MiniApp_HeaderHwndToWin := Map()
global MiniApp_GdipToken := 0
global MiniApp_Settings := { enabled: true, autoPinTray: true, defaultMobileUA: true, autoHideHeader: true, showHeaderOnOpen: true, blockPopups: true, blockAds: true, autoSuspend: true, closeOnX: false, showDashTray: true, boundsResetV2: false }
global MiniAppDashHotkey := ""
global MiniAppDashRegHk := ""

InitMiniApp() {
    global MiniApp_Initialized, MiniApp_HooksInstalled
    global MiniApp_List, MiniApp_Windows, MiniApp_HwndToId, MiniApp_TrayMap, MiniApp_IdToTray
    global MiniApp_NextTrayId, MiniApp_TrayMsgGui, MiniApp_DashGui, MiniApp_DashWV
    global MiniApp_DashReady, MiniApp_DashVisible, MiniApp_DashSuppressBlur
    if (!IsSet(MiniApp_List))
        MiniApp_List := []
    if (!IsSet(MiniApp_Windows))
        MiniApp_Windows := Map()
    if (!IsSet(MiniApp_HwndToId))
        MiniApp_HwndToId := Map()
    if (!IsSet(MiniApp_TrayMap))
        MiniApp_TrayMap := Map()
    if (!IsSet(MiniApp_IdToTray))
        MiniApp_IdToTray := Map()
    if (!IsSet(MiniApp_NextTrayId))
        MiniApp_NextTrayId := 5100
    if (!IsSet(MiniApp_TrayMsgGui))
        MiniApp_TrayMsgGui := 0
    if (!IsSet(MiniApp_DashGui))
        MiniApp_DashGui := 0
    if (!IsSet(MiniApp_DashWV))
        MiniApp_DashWV := 0
    if (!IsSet(MiniApp_DashReady))
        MiniApp_DashReady := false
    if (!IsSet(MiniApp_DashVisible))
        MiniApp_DashVisible := false
    if (!IsSet(MiniApp_DashSuppressBlur))
        MiniApp_DashSuppressBlur := false
    if (IsSet(MiniApp_Initialized) && MiniApp_Initialized)
        return
    MiniApp_Initialized := true
    MiniApp_LoadSettings()
    MiniApp_LoadData()
    if (!MiniApp_Settings.boundsResetV2) {
        for app in MiniApp_List {
            app.width := 390
            app.height := 700
            app.x := -1
            app.y := -1
        }
        MiniApp_Settings.boundsResetV2 := true
        MiniApp_SaveData()
        MiniApp_SaveSettings()
    }
    if (!MiniApp_HooksInstalled) {
        MiniApp_HooksInstalled := true
        OnMessage(0x0083, MiniApp_OnNcCalcSize)        ; WM_NCCALCSIZE
        OnMessage(0x0084, MiniApp_OnNcHitTest)         ; WM_NCHITTEST
        OnMessage(0x0214, MiniApp_OnSizing)            ; WM_SIZING (khóa tỷ lệ điện thoại)
        OnMessage(0x02E0, MiniApp_OnDpiChanged)        ; WM_DPICHANGED (đa màn hình DPI)
        OnMessage(0x0006, MiniApp_OnActivate)          ; WM_ACTIVATE
        OnMessage(0x0014, MiniApp_OnHeaderEraseBkgnd)  ; WM_ERASEBKGND
        OnMessage(0x000F, MiniApp_OnHeaderPaint)       ; WM_PAINT
        OnMessage(0x0200, MiniApp_OnHeaderMouseMove)   ; WM_MOUSEMOVE
        OnMessage(0x02A3, MiniApp_OnHeaderMouseLeave)  ; WM_MOUSELEAVE
        OnMessage(0x0201, MiniApp_OnHeaderLButtonDown) ; WM_LBUTTONDOWN
        OnMessage(0x0202, MiniApp_OnHeaderLButtonUp)   ; WM_LBUTTONUP
        OnExit(MiniApp_OnExit)
    }
    MiniApp_SyncAllTrayIcons()
    ApplyMiniAppDashHotkey()
}

MiniApp_GetDataDir() {
    dir := A_AppData . "\GestureMouse"
    if (!DirExist(dir))
        try DirCreate(dir)
    return dir
}

MiniApp_GetFaviconDir() {
    dir := MiniApp_GetDataDir() . "\favicons"
    if (!DirExist(dir))
        try DirCreate(dir)
    return dir
}

MiniApp_GetJsonPath() {
    return MiniApp_GetDataDir() . "\miniapps.json"
}

MiniApp_GetSettingsPath() {
    return MiniApp_GetDataDir() . "\miniapp_settings.json"
}

MiniApp_LoadSettings() {
    global MiniApp_Settings, MiniAppDashHotkey
    MiniApp_Settings := { enabled: true, autoPinTray: true, defaultMobileUA: true, autoHideHeader: true, showHeaderOnOpen: true, blockPopups: true, blockAds: true, autoSuspend: true, closeOnX: false, showDashTray: true, boundsResetV2: false }
    try MiniAppDashHotkey := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "MiniAppDashHotkey")
    catch
        MiniAppDashHotkey := ""
    path := MiniApp_GetSettingsPath()
    if (!FileExist(path))
        return
    try raw := FileRead(path, "UTF-8")
    catch
        return
    if (RegExMatch(raw, '"enabled"\s*:'))
        MiniApp_Settings.enabled := JsonGetBool(raw, "enabled")
    if (RegExMatch(raw, '"autoPinTray"\s*:'))
        MiniApp_Settings.autoPinTray := JsonGetBool(raw, "autoPinTray")
    if (RegExMatch(raw, '"defaultMobileUA"\s*:'))
        MiniApp_Settings.defaultMobileUA := JsonGetBool(raw, "defaultMobileUA")
    if (RegExMatch(raw, '"autoHideHeader"\s*:'))
        MiniApp_Settings.autoHideHeader := JsonGetBool(raw, "autoHideHeader")
    if (RegExMatch(raw, '"showHeaderOnOpen"\s*:'))
        MiniApp_Settings.showHeaderOnOpen := JsonGetBool(raw, "showHeaderOnOpen")
    if (RegExMatch(raw, '"blockPopups"\s*:'))
        MiniApp_Settings.blockPopups := JsonGetBool(raw, "blockPopups")
    if (RegExMatch(raw, '"blockAds"\s*:'))
        MiniApp_Settings.blockAds := JsonGetBool(raw, "blockAds")
    if (RegExMatch(raw, '"autoSuspend"\s*:'))
        MiniApp_Settings.autoSuspend := JsonGetBool(raw, "autoSuspend")
    if (RegExMatch(raw, '"closeOnX"\s*:'))
        MiniApp_Settings.closeOnX := JsonGetBool(raw, "closeOnX")
    if (RegExMatch(raw, '"showDashTray"\s*:'))
        MiniApp_Settings.showDashTray := JsonGetBool(raw, "showDashTray")
    if (RegExMatch(raw, '"boundsResetV2"\s*:'))
        MiniApp_Settings.boundsResetV2 := JsonGetBool(raw, "boundsResetV2")
}

MiniApp_SaveSettings() {
    global MiniApp_Settings
    out := '{"enabled":' . (MiniApp_Settings.enabled ? "true" : "false")
        . ',"autoPinTray":' . (MiniApp_Settings.autoPinTray ? "true" : "false")
        . ',"defaultMobileUA":' . (MiniApp_Settings.defaultMobileUA ? "true" : "false")
        . ',"autoHideHeader":' . (MiniApp_Settings.autoHideHeader ? "true" : "false")
        . ',"showHeaderOnOpen":' . (MiniApp_Settings.showHeaderOnOpen ? "true" : "false")
        . ',"blockPopups":' . (MiniApp_Settings.blockPopups ? "true" : "false")
        . ',"blockAds":' . (MiniApp_Settings.blockAds ? "true" : "false")
        . ',"autoSuspend":' . (MiniApp_Settings.autoSuspend ? "true" : "false")
        . ',"closeOnX":' . (MiniApp_Settings.closeOnX ? "true" : "false")
        . ',"showDashTray":' . (MiniApp_Settings.showDashTray ? "true" : "false")
        . ',"boundsResetV2":' . (MiniApp_Settings.boundsResetV2 ? "true" : "false") . "}"
    path := MiniApp_GetSettingsPath()
    tmp := path . ".tmp"
    try {
        if (FileExist(tmp))
            FileDelete(tmp)
        FileAppend(out, tmp, "UTF-8")
        FileMove(tmp, path, 1)
    }
}

MiniApp_NormalizeUrl(url) {
    u := Trim(url)
    if (u = "")
        return ""
    if (!RegExMatch(u, "i)^https?://"))
        u := "https://" . u
    return u
}

MiniApp_ExtractHost(url) {
    if (RegExMatch(url, "i)^https?://([^/:?#]+)", &m))
        return StrLower(m[1])
    return ""
}

MiniApp_SanitizeFileName(name) {
    return RegExReplace(name, "[^a-zA-Z0-9._-]", "_")
}

MiniApp_GetFaviconUrl(url) {
    host := MiniApp_ExtractHost(url)
    if (host = "")
        return ""
    return "https://www.google.com/s2/favicons?domain_url=" . MiniApp_UrlEncodeSimple(url) . "&sz=64"
}

MiniApp_UrlEncodeSimple(str) {
    if (str = "")
        return ""
    byteLen := StrPut(str, "UTF-8") - 1
    if (byteLen <= 0)
        return ""
    buf := Buffer(byteLen + 1, 0)
    StrPut(str, buf, "UTF-8")
    out := ""
    Loop byteLen {
        b := NumGet(buf, A_Index - 1, "UChar")
        if ((b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || b = 45 || b = 95 || b = 46 || b = 126)
            out .= Chr(b)
        else
            out .= Format("%{:02X}", b)
    }
    return out
}

MiniApp_IsAuthRedirectUrl(origUrl, targetUrl) {
    origHost := MiniApp_ExtractHost(origUrl)
    targetHost := MiniApp_ExtractHost(targetUrl)
    if (targetHost = "" || origHost = "" || targetHost = origHost)
        return false
    path := ""
    if (RegExMatch(targetUrl, "i)^https?://[^/?#]+(/[^?#]*)", &pm))
        path := pm[1]
    return (RegExMatch(targetHost, "i)(^|\.)(accounts\.|login\.|auth\.|signin\.|sso\.|id\.)")
        || RegExMatch(path, "i)/(signin|login|servicelogin|oauth)"))
}

MiniApp_LoadData() {
    global MiniApp_List
    MiniApp_List := []
    path := MiniApp_GetJsonPath()
    if (!FileExist(path))
        return
    try raw := FileRead(path, "UTF-8")
    catch
        return
    pos := 1
    while (RegExMatch(raw, "\{[^{}]*\}", &m, pos)) {
        objStr := m[0]
        pos := m.Pos + m.Len
        id := JsonGetStr(objStr, "id")
        url := JsonGetStr(objStr, "url")
        if (id = "" || url = "")
            continue
        name := JsonGetStr(objStr, "name")
        if (name = "")
            name := MiniApp_ExtractHost(url)
        zoomVal := 0.0
        if (RegExMatch(objStr, '"zoom"\s*:\s*([0-9.]+)', &zm))
            zoomVal := Float(zm[1])
        autoUAVal := RegExMatch(objStr, '"autoUA"\s*:') ? JsonGetBool(objStr, "autoUA") : true
        item := {
            id: id,
            name: name,
            autoTitle: JsonGetBool(objStr, "autoTitle"),
            url: url,
            width: Max(280, JsonGetInt(objStr, "width", 320)),
            height: Max(260, JsonGetInt(objStr, "height", 580)),
            x: JsonGetInt(objStr, "x", -1),
            y: JsonGetInt(objStr, "y", -1),
            zoom: zoomVal,
            autoUA: autoUAVal,
            mobileUA: RegExMatch(objStr, '"mobileUA"\s*:') ? JsonGetBool(objStr, "mobileUA") : true,
            alwaysOnTop: JsonGetBool(objStr, "alwaysOnTop"),
            pinTray: JsonGetBool(objStr, "pinTray"),
            lastOpened: JsonGetStr(objStr, "lastOpened")
        }
        MiniApp_List.Push(item)
    }
}

MiniApp_SaveData() {
    global MiniApp_List
    out := "["
    for idx, app in MiniApp_List {
        if (idx > 1)
            out .= ","
        out .= '{"id":"' . EscapeJsonStr(app.id) . '"'
            . ',"name":"' . EscapeJsonStr(app.name) . '"'
            . ',"autoTitle":' . ((app.HasOwnProp("autoTitle") && app.autoTitle) ? "true" : "false")
            . ',"url":"' . EscapeJsonStr(app.url) . '"'
            . ',"width":' . Integer(app.width)
            . ',"height":' . Integer(app.height)
            . ',"x":' . Integer(app.x)
            . ',"y":' . Integer(app.y)
            . ',"zoom":' . Round(app.HasOwnProp("zoom") ? Float(app.zoom) : 0.0, 2)
            . ',"autoUA":' . ((!app.HasOwnProp("autoUA") || app.autoUA) ? "true" : "false")
            . ',"mobileUA":' . (app.mobileUA ? "true" : "false")
            . ',"alwaysOnTop":' . (app.alwaysOnTop ? "true" : "false")
            . ',"pinTray":' . (app.pinTray ? "true" : "false")
            . ',"lastOpened":"' . EscapeJsonStr(app.HasOwnProp("lastOpened") ? app.lastOpened : "") . '"}'
    }
    out .= "]"
    path := MiniApp_GetJsonPath()
    tmp := path . ".tmp"
    try {
        if (FileExist(tmp))
            FileDelete(tmp)
        FileAppend(out, tmp, "UTF-8")
        FileMove(tmp, path, 1)
    }
}

MiniApp_FindById(id) {
    global MiniApp_List
    for app in MiniApp_List {
        if (app.id = id)
            return app
    }
    return ""
}

MiniApp_AddOrUpdate(id, name, url, mobileUA := true) {
    global MiniApp_List, MiniApp_Windows
    normUrl := MiniApp_NormalizeUrl(url)
    if (normUrl = "")
        return ""
    cleanName := Trim(name)
    isAutoTitle := (cleanName = "")
    if (isAutoTitle)
        cleanName := MiniApp_ExtractHost(normUrl)

    if (id != "") {
        app := MiniApp_FindById(id)
        if (IsObject(app)) {
            urlChanged := (app.url != normUrl)
            uaChanged := (app.mobileUA != mobileUA)
            app.name := cleanName
            app.autoTitle := isAutoTitle
            app.url := normUrl
            app.mobileUA := mobileUA
            if (urlChanged)
                app.pendingFaviconSync := true
            MiniApp_SaveData()
            MiniApp_EnsureFaviconAsync(normUrl, (*) => MiniApp_OnFaviconUpdated(id), id, urlChanged)
            if (MiniApp_Windows.Has(id)) {
                win := MiniApp_Windows[id]
                MiniApp_UpdateHeaderTitle(win)
                if (IsObject(win.wv) && win.wv._ready) {
                    if (uaChanged)
                        MiniApp_ApplyUserAgent(win.wv, app.mobileUA, app.url)
                    if (urlChanged || uaChanged)
                        win.wv.Navigate(app.url)
                }
            }
            if (urlChanged)
                MiniApp_SyncTrayIcon(id)
            else
                MiniApp_SyncTrayTip(id)
            MiniApp_PushDashboardState()
            return app
        }
    }

    static seq := 0
    seq += 1
    newId := "ma_" . A_TickCount . "_" . seq
    autoTray := MiniApp_Settings.autoPinTray
    app := {
        id: newId,
        name: cleanName,
        autoTitle: isAutoTitle,
        url: normUrl,
        width: 390,
        height: 700,
        x: -1,
        y: -1,
        zoom: 0.0,
        autoUA: true,
        mobileUA: mobileUA,
        alwaysOnTop: false,
        pinTray: autoTray,
        lastOpened: ""
    }
    if (isAutoTitle)
        app.pendingUrlSync := true
    app.pendingFaviconSync := true
    MiniApp_List.Push(app)
    MiniApp_SaveData()
    if (autoTray)
        MiniApp_AddTrayIcon(newId)
    MiniApp_EnsureFaviconAsync(normUrl, (*) => MiniApp_OnFaviconUpdated(newId), newId, true)
    if (isAutoTitle)
        MiniApp_FetchPageMetaAsync(newId, normUrl)
    MiniApp_PushDashboardState()
    return app
}

MiniApp_FetchPageMetaAsync(id, url) {
    metaFile := MiniApp_GetDataDir() . "\meta_" . MiniApp_SanitizeFileName(id) . ".txt"
    try {
        if (FileExist(metaFile))
            FileDelete(metaFile)
    }
    q := Chr(39)
    psScript := "$u=" . q . StrReplace(url, q, q . q) . q . ";"
        . "$out=" . q . StrReplace(metaFile, q, q . q) . q . ";"
        . "try{"
        . "  $origUri=[Uri]$u;"
        . "  $r=Invoke-WebRequest -Uri $u -UseBasicParsing -MaximumRedirection 5 -TimeoutSec 6 -Headers @{'User-Agent'='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36'};"
        . "  $ru=$null;try{$ru=$r.BaseResponse.ResponseUri}catch{};"
        . "  $isAuthRedir=($ru -and $ru.Host -ne $origUri.Host -and ($ru.Host -match '(?i)(^|\.)(accounts\.|login\.|auth\.|signin\.|sso\.|id\.)' -or $ru.AbsolutePath -match '(?i)/(signin|login|servicelogin|oauth)'));"
        . "  if(-not $isAuthRedir){"
        . "    $fu='';if($ru){$fu=$ru.AbsoluteUri};if(-not $fu){$fu=$u};"
        . "    $t='';if($r.Content -match '(?is)<title[^>]*>(.*?)</title>'){$t=[System.Net.WebUtility]::HtmlDecode(($Matches[1] -replace '\s+',' ').Trim())};"
        . "    [System.IO.File]::WriteAllText($out,($fu + [char]10 + $t),[System.Text.Encoding]::UTF8);"
        . "  }"
        . "}catch{}"
    enc := MiniApp_EncodePowerShellCommand(psScript)
    if (enc = "")
        return
    try {
        Run("powershell.exe -NoProfile -WindowStyle Hidden -EncodedCommand " . enc, , "Hide")
    } catch {
        return
    }
    for delay in [1500, 3000, 5000]
        SetTimer(((*) => MiniApp_CheckMetaFile(id, metaFile)), -delay)
}

MiniApp_CheckMetaFile(id, metaFile) {
    if (!FileExist(metaFile))
        return
    try {
        raw := FileRead(metaFile, "UTF-8")
        try FileDelete(metaFile)
    } catch {
        return
    }
    lines := StrSplit(raw, "`n", "`r")
    finalUrl := lines.Length >= 1 ? Trim(lines[1]) : ""
    pageTitle := lines.Length >= 2 ? Trim(lines[2]) : ""
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    urlChanged := false
    titleChanged := false
    if (finalUrl != "" && RegExMatch(finalUrl, "i)^https?://") && !MiniApp_IsAuthRedirectUrl(app.url, finalUrl) && app.url != finalUrl) {
        app.url := finalUrl
        urlChanged := true
    }
    if (pageTitle != "" && app.HasOwnProp("autoTitle") && app.autoTitle && app.name != pageTitle) {
        app.name := pageTitle
        titleChanged := true
    }
    if (urlChanged || titleChanged) {
        MiniApp_SaveData()
        if (urlChanged) {
            MiniApp_EnsureFaviconAsync(app.url, (*) => MiniApp_OnFaviconUpdated(id), id, true)
            MiniApp_SyncTrayIcon(id)
        } else {
            MiniApp_SyncTrayTip(id)
        }
        MiniApp_PushDashboardState()
    }
}

MiniApp_Delete(id) {
    global MiniApp_List
    MiniApp_CloseWindow(id)
    MiniApp_RemoveTrayIcon(id)
    MiniApp_DeleteFaviconCache(id)
    for idx, app in MiniApp_List {
        if (app.id = id) {
            MiniApp_List.RemoveAt(idx)
            break
        }
    }
    MiniApp_SaveData()
    MiniApp_PushDashboardState()
}

; ========================================================
; DWM & WIN32 HELPERS
; ========================================================
MiniApp_CreateTaskbarIcon(size := 32) {
    if (!MiniApp_EnsureGdip())
        return 0
    pBitmap := 0
    if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", size, "Int", size, "Int", 0, "UInt", 0x26200A, "Ptr", 0, "Ptr*", &pBitmap) != 0 || !pBitmap)
        return 0
    pGraphics := 0
    if (DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBitmap, "Ptr*", &pGraphics) != 0 || !pGraphics) {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
        return 0
    }
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGraphics, "Int", 4)
    pBrushBg := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF2563EB, "Ptr*", &pBrushBg)
    r := Round(size * 0.22)
    pad := Round(size * 0.06)
    s := size - pad * 2
    pPath := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
    if (pPath && pBrushBg) {
        d := r * 2
        DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", pad, "Float", pad, "Float", d, "Float", d, "Float", 180, "Float", 90)
        DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", pad + s - d, "Float", pad, "Float", d, "Float", d, "Float", 270, "Float", 90)
        DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", pad + s - d, "Float", pad + s - d, "Float", d, "Float", d, "Float", 0, "Float", 90)
        DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", pad, "Float", pad + s - d, "Float", d, "Float", d, "Float", 90, "Float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)
        DllCall("gdiplus\GdipFillPath", "Ptr", pGraphics, "Ptr", pBrushBg, "Ptr", pPath)
    }
    if (pPath)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
    if (pBrushBg)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrushBg)

    ; 2x2 white grid inside
    pBrushFg := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFFFFFFF, "Ptr*", &pBrushFg)
    if (pBrushFg) {
        cell := size * 0.21
        gap := size * 0.10
        start := (size - (cell * 2 + gap)) / 2.0
        for row in [0, 1] {
            for col in [0, 1] {
                cx := start + col * (cell + gap)
                cy := start + row * (cell + gap)
                DllCall("gdiplus\GdipFillRectangle", "Ptr", pGraphics, "Ptr", pBrushFg, "Float", cx, "Float", cy, "Float", cell, "Float", cell)
            }
        }
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrushFg)
    }
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGraphics)
    hIcon := 0
    DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", pBitmap, "Ptr*", &hIcon)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    return hIcon
}

MiniApp_ApplyWindowIcon(hwnd) {
    global MiniApp_IconBig, MiniApp_IconSmall
    if (!MiniApp_IconBig)
        MiniApp_IconBig := MiniApp_CreateTaskbarIcon(48)
    if (!MiniApp_IconSmall)
        MiniApp_IconSmall := MiniApp_CreateTaskbarIcon(16)
    if (MiniApp_IconBig)
        DllCall("SendMessageW", "Ptr", hwnd, "UInt", 0x0080, "Ptr", 1, "Ptr", MiniApp_IconBig, "Ptr")
    if (MiniApp_IconSmall)
        DllCall("SendMessageW", "Ptr", hwnd, "UInt", 0x0080, "Ptr", 0, "Ptr", MiniApp_IconSmall, "Ptr")
}

MiniApp_SetPropStoreStr(pStore, pid, val) {
    if (val = "")
        return
    pkey := Buffer(20, 0)
    DllCall("Ole32\CLSIDFromString", "WStr", "{9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3}", "Ptr", pkey.Ptr, "Int")
    NumPut("UInt", pid, pkey, 16)
    propVar := Buffer(24, 0)
    NumPut("UShort", 31, propVar, 0) ; VT_LPWSTR
    NumPut("Ptr", StrPtr(val), propVar, 8)
    try ComCall(6, pStore, "Ptr", pkey.Ptr, "Ptr", propVar.Ptr, "Int")
}

MiniApp_SetWindowAppId(hwnd) {
    if (!hwnd)
        return
    iidStore := Buffer(16, 0)
    if (DllCall("Ole32\CLSIDFromString", "WStr", "{886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99}", "Ptr", iidStore.Ptr, "Int") < 0)
        return
    pStore := 0
    hr := DllCall("Shell32\SHGetPropertyStoreForWindow", "Ptr", hwnd, "Ptr", iidStore.Ptr, "Ptr*", &pStore, "Int")
    if (hr < 0 || !pStore)
        return
    MiniApp_SetPropStoreStr(pStore, 5, "GestureMouse.MiniApp")
    MiniApp_SetPropStoreStr(pStore, 4, "GestureMouse Mini Apps")
    try ComCall(7, pStore, "Int")
    ObjRelease(pStore)
}

MiniApp_GetWindowRect(hwnd, &x := 0, &y := 0, &w := 0, &h := 0) {
    rc := Buffer(16, 0)
    if (!hwnd || !DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rc.Ptr))
        return false
    x := NumGet(rc, 0, "Int")
    y := NumGet(rc, 4, "Int")
    w := NumGet(rc, 8, "Int") - x
    h := NumGet(rc, 12, "Int") - y
    return true
}

MiniApp_GetDpiScale(hwnd := 0) {
    if (hwnd) {
        try {
            dpi := DllCall("User32\GetDpiForWindow", "Ptr", hwnd, "UInt")
            if (dpi > 0)
                return dpi / 96.0
        }
    }
    return A_ScreenDPI / 96.0
}

MiniApp_ApplyRoundedCorners(hwnd, cornerPref := 2) {
    ; DWMWA_WINDOW_CORNER_PREFERENCE = 33, DWMWCP_ROUND = 2
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 33, "Int*", cornerPref, "UInt", 4)
}

MiniApp_ApplyDwmStyling(hwnd, isDark := -1, borderColor := -1) {
    if (!hwnd)
        return
    if (isDark = -1)
        isDark := MiniApp_IsDarkTheme()
    darkVal := isDark ? 1 : 0
    ; DWMWA_USE_IMMERSIVE_DARK_MODE = 20
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 20, "Int*", darkVal, "UInt", 4)
    ; DWMWA_WINDOW_CORNER_PREFERENCE = 33, DWMWCP_ROUND = 2
    MiniApp_ApplyRoundedCorners(hwnd, 2)
    ; DWMWA_BORDER_COLOR = 34 (COLORREF 0x00BBGGRR)
    if (borderColor = -1)
        borderColor := isDark ? 0x003D322B : 0x00E1D5CB
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 34, "UInt*", borderColor, "UInt", 4)
}

MiniApp_OnDpiChanged(wParam, lParam, msg, hwnd) {
    global MiniApp_HwndToId, MiniApp_Windows
    if (!IsSet(MiniApp_HwndToId) || !IsSet(MiniApp_Windows) || !MiniApp_HwndToId.Has(hwnd))
        return
    id := MiniApp_HwndToId[hwnd]
    if (!MiniApp_Windows.Has(id))
        return
    win := MiniApp_Windows[id]
    if (win.isFullscreen || !lParam)
        return
    l := NumGet(lParam, 0, "Int"), t := NumGet(lParam, 4, "Int")
    r := NumGet(lParam, 8, "Int"), b := NumGet(lParam, 12, "Int")
    DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", l, "Int", t, "Int", r - l, "Int", b - t, "UInt", 0x0014)
    if (IsObject(win.wv))
        win.wv.Resize()
    MiniApp_SyncHeaderPosition(win)
    MiniApp_ApplyZoom(win)
    if (!win.saveTimerFn)
        win.saveTimerFn := (*) => MiniApp_SaveWindowBounds(win)
    SetTimer(win.saveTimerFn, -350)
    return 0
}

MiniApp_OnNcCalcSize(wParam, lParam, msg, hwnd) {
    global MiniApp_HwndToId
    if (IsSet(MiniApp_HwndToId) && MiniApp_HwndToId.Has(hwnd) && wParam != 0)
        return 0
}

MiniApp_OnNcHitTest(wParam, lParam, msg, hwnd) {
    global MiniApp_HwndToId, MiniApp_Windows
    if (!IsSet(MiniApp_HwndToId) || !IsSet(MiniApp_Windows) || !MiniApp_HwndToId.Has(hwnd))
        return
    id := MiniApp_HwndToId[hwnd]
    if (MiniApp_Windows.Has(id) && MiniApp_Windows[id].isFullscreen)
        return
    x := (lParam << 48) >> 48
    y := (lParam << 32) >> 48
    rc := Buffer(16, 0)
    if (!DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rc.Ptr))
        return
    left := NumGet(rc, 0, "Int"), top := NumGet(rc, 4, "Int")
    right := NumGet(rc, 8, "Int"), bottom := NumGet(rc, 12, "Int")
    grip := Round(9 * MiniApp_GetDpiScale(hwnd))
    onLeft := (x >= left && x < left + grip)
    onRight := (x <= right && x > right - grip)
    onTop := (y >= top && y < top + grip)
    onBottom := (y <= bottom && y > bottom - grip)
    ; Cho phép kéo resize tự do 4 góc và 4 cạnh
    if (onTop && onLeft)
        return 13 ; HTTOPLEFT
    if (onTop && onRight)
        return 14 ; HTTOPRIGHT
    if (onBottom && onLeft)
        return 16 ; HTBOTTOMLEFT
    if (onBottom && onRight)
        return 17 ; HTBOTTOMRIGHT
    if (onLeft)
        return 10 ; HTLEFT
    if (onRight)
        return 11 ; HTRIGHT
    if (onTop)
        return 12 ; HTTOP
    if (onBottom)
        return 15 ; HTBOTTOM
}

MiniApp_OnSizing(wParam, lParam, msg, hwnd) {
    global MiniApp_HwndToId, MiniApp_Windows
    if (!IsSet(MiniApp_HwndToId) || !IsSet(MiniApp_Windows) || !MiniApp_HwndToId.Has(hwnd))
        return
    id := MiniApp_HwndToId[hwnd]
    if (!MiniApp_Windows.Has(id) || MiniApp_Windows[id].isFullscreen)
        return
    dpi := MiniApp_GetDpiScale(hwnd)
    minW := Round(280 * dpi)
    minH := Round(260 * dpi)
    left := NumGet(lParam, 0, "Int")
    top := NumGet(lParam, 4, "Int")
    right := NumGet(lParam, 8, "Int")
    bottom := NumGet(lParam, 12, "Int")
    w := Max(minW, right - left)
    h := Max(minH, bottom - top)

    if (wParam = 1 || wParam = 4 || wParam = 7) ; LEFT / TOPLEFT / BOTTOMLEFT
        NumPut("Int", right - w, lParam, 0)
    else if (wParam = 2 || wParam = 5 || wParam = 8) ; RIGHT / TOPRIGHT / BOTTOMRIGHT
        NumPut("Int", left + w, lParam, 8)
    if (wParam = 3 || wParam = 4 || wParam = 5) ; TOP / TOPLEFT / TOPRIGHT
        NumPut("Int", bottom - h, lParam, 4)
    else if (wParam = 6 || wParam = 7 || wParam = 8) ; BOTTOM / BOTTOMLEFT / BOTTOMRIGHT
        NumPut("Int", top + h, lParam, 12)
    return 1
}

MiniApp_OnActivate(wParam, lParam, msg, hwnd) {
    global MiniApp_DashGui, MiniApp_DashVisible, MiniApp_DashSuppressBlur
    global MiniApp_MenuGui, MiniApp_MenuVisible
    state := wParam & 0xFFFF
    if (IsSet(MiniApp_DashGui) && MiniApp_DashGui && hwnd = MiniApp_DashGui.Hwnd) {
        if (state = 0 && IsSet(MiniApp_DashVisible) && MiniApp_DashVisible && (!IsSet(MiniApp_DashSuppressBlur) || !MiniApp_DashSuppressBlur)) {
            SetTimer(() => MiniApp_CheckDashBlurHide(), -60)
        }
    } else if (IsSet(MiniApp_MenuGui) && MiniApp_MenuGui && hwnd = MiniApp_MenuGui.Hwnd) {
        if (state = 0 && IsSet(MiniApp_MenuVisible) && MiniApp_MenuVisible) {
            SetTimer(() => MiniApp_CheckMenuBlurHide(), -60)
        }
    }
}

MiniApp_CheckMenuBlurHide() {
    global MiniApp_MenuGui, MiniApp_MenuVisible
    if (!IsSet(MiniApp_MenuVisible) || !MiniApp_MenuVisible || !IsSet(MiniApp_MenuGui) || !MiniApp_MenuGui)
        return
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg = MiniApp_MenuGui.Hwnd)
        return
    MiniApp_HideHeaderMenu()
}

MiniApp_CheckDashBlurHide() {
    global MiniApp_DashGui, MiniApp_DashVisible, MiniApp_DashSuppressBlur
    if (!IsSet(MiniApp_DashVisible) || !MiniApp_DashVisible || (IsSet(MiniApp_DashSuppressBlur) && MiniApp_DashSuppressBlur) || !IsSet(MiniApp_DashGui) || !MiniApp_DashGui)
        return
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg = MiniApp_DashGui.Hwnd)
        return
    MiniApp_HideDashboard()
}

; ========================================================
; CỬA SỔ MINI APP (PHONE VIEWPORT + AUTO-HIDE HEADER)
; ========================================================
MiniApp_GetEffectiveMobileUA(win, w := 0, h := 0) {
    app := win.app
    if (!app.HasOwnProp("autoUA") || app.autoUA) {
        if (w <= 0 || h <= 0) {
            w := Integer(app.width)
            h := Integer(app.height)
        }
        return (w < h && w <= 480)
    }
    return app.mobileUA
}

MiniApp_ComputeAutoZoom(w, h) {
    if (w > 0 && w < h && w <= 420)
        return Round(Max(0.72, Min(0.95, (w - 8) / 480.0)), 2)
    return 1.0
}

MiniApp_ApplyZoom(win) {
    if (!IsObject(win.wv) || !win.wv.Controller)
        return
    if (win.isFullscreen) {
        win.wv.SetZoomFactor(1.0)
        return
    }
    z := (win.app.HasOwnProp("zoom") && win.app.zoom > 0) ? Float(win.app.zoom) : 0.0
    if (z <= 0) {
        w := Integer(win.app.width)
        h := Integer(win.app.height)
        try {
            if (MiniApp_GetWindowRect(win.gui.Hwnd, , , &pw, &ph)) {
                dpi := MiniApp_GetDpiScale(win.gui.Hwnd)
                if (pw > 0 && ph > 0) {
                    w := Round(pw / dpi)
                    h := Round(ph / dpi)
                }
            }
        }
        z := MiniApp_ComputeAutoZoom(w, h)
    }
    win.wv.SetZoomFactor(z)
}

MiniApp_ApplyUserAgent(wv, isMobile, url := "") {
    global MiniApp_MobileUA
    if (!IsObject(wv) || !wv.Core)
        return
    ; YouTube và TikTok dùng Desktop UA (YouTube tối ưu thao tác chuột; TikTok tránh lệch fingerprint & lỗi đăng nhập mobile web)
    useMobile := isMobile && !(url != "" && RegExMatch(url, "i)(^|//|\.)(youtube\.com|youtu\.be|tiktok\.com)\b"))
    if (useMobile) {
        wv.SetUserAgent(MiniApp_MobileUA)
        cdpUa := '{"userAgent":"' . EscapeJsonStr(MiniApp_MobileUA) . '","acceptLanguage":"vi-VN,vi,en-US,en","platform":"Linux armv8l","userAgentMetadata":{"brands":[{"brand":"Chromium","version":"124"},{"brand":"Google Chrome","version":"124"},{"brand":"Not-A.Brand","version":"99"}],"fullVersionList":[{"brand":"Chromium","version":"124.0.6367.82"},{"brand":"Google Chrome","version":"124.0.6367.82"},{"brand":"Not-A.Brand","version":"99.0.0.0"}],"platform":"Android","platformVersion":"13.0.0","architecture":"","model":"Pixel 7","mobile":true,"bitness":"","wow64":false}}'
        wv.CallDevToolsProtocolMethod("Emulation.setUserAgentOverride", cdpUa)
        wv.CallDevToolsProtocolMethod("Emulation.setTouchEmulationEnabled", '{"enabled":true,"maxTouchPoints":5}')
    } else {
        if (!wv.ResetUserAgent())
            wv.SetUserAgent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36")
        wv.CallDevToolsProtocolMethod("Emulation.setTouchEmulationEnabled", '{"enabled":false}')
        if (wv._defaultUA != "")
            wv.CallDevToolsProtocolMethod("Emulation.setUserAgentOverride", '{"userAgent":"' . EscapeJsonStr(wv._defaultUA) . '"}')
    }
}

MiniApp_OpenOrFocusWindow(id) {
    global MiniApp_Windows, MiniApp_Settings
    InitMiniApp()
    if (!MiniApp_Settings.enabled)
        return
    if (MiniApp_Windows.Has(id)) {
        win := MiniApp_Windows[id]
        app := win.app
        app.lastOpened := A_Now
        MiniApp_SaveData()
        if (DllCall("IsIconic", "Ptr", win.gui.Hwnd))
            WinRestore("ahk_id " . win.gui.Hwnd)
        MiniApp_ShowWindow(id)
        try WinActivate("ahk_id " . win.gui.Hwnd)
        return
    }
    MiniApp_OpenWindow(id)
}

MiniApp_ToggleWindow(id) {
    global MiniApp_Windows, MiniApp_Settings
    InitMiniApp()
    if (!MiniApp_Settings.enabled)
        return
    if (MiniApp_Windows.Has(id)) {
        win := MiniApp_Windows[id]
        hwnd := win.gui.Hwnd
        if (!DllCall("IsWindowVisible", "Ptr", hwnd) || DllCall("IsIconic", "Ptr", hwnd)) {
            if (DllCall("IsIconic", "Ptr", hwnd))
                WinRestore("ahk_id " . hwnd)
            MiniApp_ShowWindow(id)
            try WinActivate("ahk_id " . hwnd)
        } else {
            fg := DllCall("GetForegroundWindow", "Ptr")
            hdrHwnd := IsObject(win.headerGui) ? win.headerGui.Hwnd : 0
            if (fg != hwnd && fg != hdrHwnd && !win.app.alwaysOnTop) {
                try WinActivate("ahk_id " . hwnd)
            } else {
                MiniApp_HideWindow(id)
            }
        }
        return
    }
    MiniApp_OpenWindow(id)
}

MiniApp_OpenWindow(id) {
    global MiniApp_List, MiniApp_Windows, MiniApp_HwndToId, MiniApp_Settings
    InitMiniApp()
    if (!MiniApp_Settings.enabled)
        return
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    app.lastOpened := A_Now
    MiniApp_SaveData()
    if (MiniApp_Windows.Has(id)) {
        MiniApp_ShowWindow(id)
        return
    }

    ; Tính vị trí mặc định nếu chưa lưu (tính theo DPI thực tế)
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    dpi := MiniApp_GetDpiScale(0)
    maxLogicalW := Max(360, Round((waR - waL) / dpi) - 32)
    maxLogicalH := Max(360, Round((waB - waT) / dpi) - 32)
    w := Min(maxLogicalW, Max(280, Integer(app.width)))
    h := Min(maxLogicalH, Max(260, Integer(app.height)))
    physW := Round(w * dpi)
    physH := Round(h * dpi)
    if (app.x >= waL - 100 && app.x <= waR - 80 && app.y >= waT - 40 && app.y <= waB - 80) {
        x := Integer(app.x)
        y := Integer(app.y)
    } else {
        x := waL + Round((waR - waL - physW) / 2)
        y := waT + Round((waB - waT - physH) / 2)
    }

    isDark := MiniApp_IsDarkTheme()
    g := Gui("+Resize -Caption +MinSize280x260", app.name)
    g.BackColor := isDark ? "18181B" : "E3E9F4"
    g.MarginX := 0
    g.MarginY := 0

    win := {
        id: id,
        app: app,
        gui: g,
        wv: "",
        headerGui: "",
        headerWV: "",
        headerReady: false,
        headerVisible: false,
        headerOffset: -Round(38 * (A_ScreenDPI / 96.0)),
        headerTargetOffset: -Round(38 * (A_ScreenDPI / 96.0)),
        headerAnimFn: "",
        headerHoverBtn: "",
        headerPressedBtn: "",
        headerFavBmp: 0,
        headerFavPath: "",
        headerBtns: Map(),
        menuOpen: false,
        menuClosedTick: 0,
        canGoBack: false,
        canGoForward: false,
        isPlayingAudio: false,
        isMuted: false,
        lastAutoMobile: MiniApp_GetEffectiveMobileUA({ app: app }, w, h),
        leaveTicks: 0,
        isFullscreen: false,
        preFsBounds: "",
        saveTimerFn: "",
        hoverTimerFn: "",
        suspendTimerFn: ""
    }

    MiniApp_Windows[id] := win
    MiniApp_HwndToId[g.Hwnd] := id

    g.OnEvent("Size", (guiObj, minMax, nw, nh) => MiniApp_OnWindowSize(win, minMax, nw, nh))
    g.OnEvent("Close", (*) => MiniApp_CloseWindow(id))

    ; Tạo thanh tiêu đề overlay (ẩn mặc định, hiện khi rê chuột vào vùng header)
    MiniApp_CreateHeaderBar(win)

    g.Show("Hide w" . w . " h" . h)
    DllCall("SetWindowPos", "Ptr", g.Hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", physW, "Int", physH, "UInt", 0x0044)
    MiniApp_SetWindowAppId(g.Hwnd)
    MiniApp_ApplyWindowIcon(g.Hwnd)
    MiniApp_ApplyDwmStyling(g.Hwnd, isDark)
    MiniApp_ApplyPinState(win)

    ; Khởi tạo WebView2 với allowBrowserFeatures = true và padding = 4px cho viền resize
    ; Dùng nền trắng mặc định cho canvas web để tránh trang không khai báo background bị nền tối đè chữ đen
    wv := WebView2Host(g, "", (host) => MiniApp_OnWebViewReady(win, host), 0xFFFFFFFF, true)
    wv.Padding := 4
    wv.BlockPopups := MiniApp_Settings.blockPopups
    wv.BlockAds := MiniApp_Settings.blockAds
    wv.OnMessage := (jsonStr) => MiniApp_OnWebViewMessage(win, jsonStr)
    wv.OnFullScreenChanged := (isFs) => SetTimer(() => MiniApp_OnWebFullScreenChanged(win, isFs), -10)
    wv.OnHistoryChanged := (canBack, canFwd) => (win.canGoBack := canBack, win.canGoForward := canFwd, SetTimer(() => MiniApp_InvalidateHeader(win), -1))
    wv.OnDocumentTitleChanged := (title) => SetTimer(() => MiniApp_OnNativeTitleChanged(win, title), -1)
    wv.OnAudioStateChanged := (playing, muted) => (win.isPlayingAudio := playing, win.isMuted := muted, SetTimer(() => MiniApp_InvalidateHeader(win), -1))
    win.wv := wv

    hoverFn := (*) => MiniApp_PollHeaderHover(win)
    win.hoverTimerFn := hoverFn
    SetTimer(hoverFn, 90)

    MiniApp_EnsureFaviconAsync(app.url, (*) => MiniApp_OnFaviconUpdated(id), id, false)
    if (MiniApp_Settings.showHeaderOnOpen || !MiniApp_Settings.autoHideHeader) {
        MiniApp_ShowHeaderBar(win)
    }
    MiniApp_PushDashboardState()
}

MiniApp_OnWebViewReady(win, host) {
    useMobile := MiniApp_GetEffectiveMobileUA(win)
    win.lastAutoMobile := useMobile
    MiniApp_ApplyUserAgent(host, useMobile, win.app.url)
    ; Bơm script theo dõi cuộn lên/xuống, phím F11/Esc/Zoom/Preset, tự động nhận tiêu đề trang, làm mảnh thanh cuộn, tự vừa ngang và chặn quảng cáo video YouTube (A+B)
    ytAdBlockJs := ""
    if (MiniApp_Settings.blockAds) {
        ytAdBlockJs := "if(/(^|\.)(youtube\.com|youtu\.be)$/i.test(location.hostname)){"
            . "function stripAds(o){if(!o||typeof o!=='object')return o;try{delete o.adPlacements;delete o.playerAds;delete o.adSlots;delete o.adBreakHeartbeatParams;}catch(e){}return o;}"
            . "try{if(window.ytInitialPlayerResponse)stripAds(window.ytInitialPlayerResponse);var _ytInit=window.ytInitialPlayerResponse;Object.defineProperty(window,'ytInitialPlayerResponse',{configurable:true,get:function(){return _ytInit;},set:function(v){_ytInit=stripAds(v);}});}catch(e){}"
            . "if(window.fetch){var _origFetch=window.fetch;window.fetch=function(input,init){var u=(typeof input==='string')?input:(input&&input.url?input.url:'');if(u.indexOf('/youtubei/v1/player')!==-1){return _origFetch.apply(this,arguments).then(function(resp){if(!resp||!resp.ok||resp.type==='opaque')return resp;return resp.text().then(function(txt){try{var d=JSON.parse(txt);stripAds(d);return new Response(JSON.stringify(d),{status:resp.status,statusText:resp.statusText,headers:resp.headers});}catch(e){return new Response(txt,{status:resp.status,statusText:resp.statusText,headers:resp.headers});}});});}return _origFetch.apply(this,arguments);};}"
            . "var _adActive=false,_adPrevMuted=false;"
            . "setInterval(function(){try{var mp=document.getElementById('movie_player');if(!mp)return;var isAd=mp.classList.contains('ad-showing')||mp.classList.contains('ad-interrupting');var v=mp.querySelector('video.html5-main-video')||mp.querySelector('video');if(isAd){if(!_adActive){_adActive=true;_adPrevMuted=v?!!v.muted:false;}if(v){v.muted=true;if(isFinite(v.duration)&&v.duration>0.2&&v.currentTime<v.duration-0.15){try{v.currentTime=v.duration-0.05;}catch(e){}}try{v.playbackRate=16;}catch(e){}}var sk=mp.querySelector('.ytp-skip-ad-button,.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-skip-ad-button__text');if(sk)try{sk.click();}catch(e){}}else if(_adActive){_adActive=false;if(v){try{v.muted=_adPrevMuted;}catch(e){}try{if(v.playbackRate>2)v.playbackRate=1;}catch(e){}}}}catch(e){}},250);"
            . "}"
    }
    js := "(function(){"
        . "if(window.__gmMiniAppHooked)return;window.__gmMiniAppHooked=true;"
        . ytAdBlockJs
        . "function injectThinScroll(){try{if(document.getElementById('__gmThinScroll'))return;var st=document.createElement('style');st.id='__gmThinScroll';var css='::-webkit-scrollbar{width:5px;height:5px;}::-webkit-scrollbar-thumb{background:rgba(128,128,128,0.38);border-radius:999px;}::-webkit-scrollbar-thumb:hover{background:rgba(128,128,128,0.6);}::-webkit-scrollbar-track{background:transparent;}ytm-watch,ytm-single-column-watch-next-results-renderer,ytm-slim-video-metadata-section-renderer,ytm-item-section-renderer{max-width:100vw!important;overflow-x:hidden!important;}ytm-slim-video-action-bar-renderer .slim-video-action-bar-actions{max-width:100%!important;overflow-x:auto!important;scrollbar-width:none!important;}';"
        . "if(/(^|\.)(youtube\.com|youtu\.be)$/i.test(location.hostname)){css+='#cinematics,#cinematics-container,.ytp-ambient-light,ytd-video-preview,#video-preview,#mouseover-overlay ytd-moving-thumbnail-renderer,ytd-thumbnail-overlay-loading-preview-renderer,ytd-merch-shelf-renderer,ytd-companion-slot-renderer,ytd-action-companion-ad-renderer,#masthead-ad,ytd-ad-slot-renderer,ytd-promoted-sparkles-web-renderer{display:none!important;}@media (max-width:680px){html,body,ytd-app,#content.ytd-app,ytd-page-manager,#page-manager.ytd-app{max-width:100vw!important;overflow-x:clip!important;}ytd-masthead,#container.ytd-masthead{max-width:100vw!important;padding:0 8px!important;box-sizing:border-box!important;}#start.ytd-masthead,#center.ytd-masthead,#end.ytd-masthead{min-width:0!important;}ytd-topbar-logo-renderer{margin-right:4px!important;}#voice-search-button.ytd-masthead{display:none!important;}ytd-watch-flexy,#columns.ytd-watch-flexy,#primary.ytd-watch-flexy,#primary-inner.ytd-watch-flexy,#below.ytd-watch-flexy,#secondary.ytd-watch-flexy{max-width:100%!important;min-width:0!important;width:100%!important;margin-left:0!important;margin-right:0!important;padding-left:0!important;padding-right:0!important;box-sizing:border-box!important;}#player.ytd-watch-flexy,#player-container-outer.ytd-watch-flexy,#player-container-inner.ytd-watch-flexy,#movie_player{max-width:100%!important;min-width:0!important;width:100%!important;}#above-the-fold.ytd-watch-metadata,ytd-comments{padding-left:12px!important;padding-right:12px!important;box-sizing:border-box!important;max-width:100%!important;}ytd-watch-metadata,#title.ytd-watch-metadata,#top-row.ytd-watch-metadata,#owner.ytd-watch-metadata{max-width:100%!important;min-width:0!important;box-sizing:border-box!important;}#title.ytd-watch-metadata h1{overflow-wrap:anywhere!important;}#actions.ytd-watch-metadata,#actions-inner.ytd-watch-metadata,ytd-menu-renderer.ytd-watch-metadata{max-width:100%!important;overflow-x:auto!important;scrollbar-width:none!important;}yt-chip-cloud-renderer,#chips-wrapper.ytd-feed-filter-chip-bar-renderer,ytd-browse,ytd-search,ytd-rich-grid-renderer,ytd-two-column-browse-results-renderer,ytd-section-list-renderer,ytd-item-section-renderer,ytd-rich-item-renderer{max-width:100%!important;min-width:0!important;margin-left:0!important;margin-right:0!important;box-sizing:border-box!important;}}';}"
        . "st.textContent=css;(document.head||document.documentElement).appendChild(st);}catch(e){}}"
        . "function optimizeYouTube(){try{if(!/(^|\.)(youtube\.com|youtu\.be)$/i.test(location.hostname))return;"
        . "var chat=document.querySelector('ytd-live-chat-frame:not([collapsed]) #show-hide-button button');if(chat&&!window.__gmChatCollapsed){window.__gmChatCollapsed=true;chat.click();}"
        . "var mp=document.getElementById('movie_player');if(mp&&window.innerWidth<=680&&typeof mp.setPlaybackQualityRange==='function'){try{mp.setPlaybackQualityRange('small','hd720');}catch(e){}}"
        . "}catch(e){}}"
        . "if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',injectThinScroll);}else{injectThinScroll();}"
        . "var lastY=window.scrollY||0,lastT=0,lastTitle='',fitTimer=null,lastFitW=0;"
        . "function send(ev,extra){var now=Date.now();if((ev==='scrollUp'||ev==='scrollDown')&&now-lastT<120)return;lastT=now;try{var msg={__gmMiniApp:true,event:ev};if(extra){for(var k in extra)msg[k]=extra[k];}window.chrome.webview.postMessage(msg);}catch(e){}}"
        . "function pushMeta(){var t=(document.title||'').trim();if(t&&t!==lastTitle){lastTitle=t;send('title',{title:t});}}"
        . "window.__gmPushFavicon=function(force){if(window.__gmFavSent&&!force)return;try{if(/(^|\.)(accounts\.|login\.|auth\.|signin\.|sso\.|id\.)/i.test(location.hostname)||/\/(signin|login|servicelogin|oauth)/i.test(location.pathname))return;var links=document.querySelectorAll('link[rel*=icon i],link[rel=apple-touch-icon i]');var best='',bestScore=-1;for(var i=0;i<links.length;i++){var lk=links[i];var href=lk.href||'';if(!href)continue;var rel=(lk.getAttribute('rel')||'').toLowerCase();var sc=10;if(rel.indexOf('apple-touch-icon')!==-1)sc+=50;var sz=(lk.getAttribute('sizes')||'').match(/(\d+)/);if(sz){var n=parseInt(sz[1],10);if(n>=32)sc+=Math.min(n,128);}if(/\.svg(\?|$)/i.test(href))sc-=5;if(sc>bestScore){bestScore=sc;best=href;}}if(!best)best=location.origin+'/favicon.ico';window.__gmFavSent=true;var curPage=location.href;function drawSrc(src,revoke){var img=new Image();img.onload=function(){try{var iw=img.naturalWidth||img.width||0,ih=img.naturalHeight||img.height||0;var c=document.createElement('canvas');c.width=64;c.height=64;var ctx=c.getContext('2d');if(iw>0&&ih>0){var sc=Math.min(64/iw,64/ih);var dw=Math.max(1,Math.round(iw*sc)),dh=Math.max(1,Math.round(ih*sc));var dx=Math.floor((64-dw)/2),dy=Math.floor((64-dh)/2);ctx.drawImage(img,dx,dy,dw,dh);}else{ctx.drawImage(img,0,0,64,64);}var du=c.toDataURL('image/png');send('favicon',{dataUrl:du,href:best,pageUrl:curPage});}catch(e){send('favicon',{href:best,pageUrl:curPage});}if(revoke)try{URL.revokeObjectURL(src);}catch(e){}};img.onerror=function(){if(revoke)try{URL.revokeObjectURL(src);}catch(e){}send('favicon',{href:best,pageUrl:curPage});};img.src=src;}if(best.indexOf('data:')===0){drawSrc(best,false);return;}if(window.fetch){fetch(best,{credentials:'include'}).then(function(resp){if(!resp||!resp.ok)throw new Error('http');return resp.blob();}).then(function(blob){var objUrl=URL.createObjectURL(blob);drawSrc(objUrl,true);}).catch(function(){send('favicon',{href:best,pageUrl:curPage});});}else{drawSrc(best,false);}}catch(e){}};"
        . "function checkFit(){var iw=window.innerWidth||0;if(iw<=100)return;if(window.scrollX!==0){window.scrollTo(0,window.scrollY);}var sw=document.documentElement?document.documentElement.scrollWidth:0;if(sw>iw+4&&sw!==lastFitW){lastFitW=sw;send('fitZoom',{ratio:iw/sw});}}"
        . "function scheduleFit(){clearTimeout(fitTimer);fitTimer=setTimeout(checkFit,320);}"
        . "window.addEventListener('wheel',function(e){if(e.ctrlKey)return;if(e.deltaY<-10)send('scrollUp');else if(e.deltaY>10)send('scrollDown');},{passive:true});"
        . "window.addEventListener('scroll',function(){var y=window.scrollY||0;if(y<lastY-8)send('scrollUp');else if(y>lastY+10)send('scrollDown');lastY=y;},{passive:true});"
        . "window.addEventListener('keydown',function(e){if(e.key==='F11'){e.preventDefault();send('f11');}else if(e.key==='Escape'){send('esc');}else if(e.ctrlKey&&!e.altKey){if(e.key==='='||e.key==='+'||e.code==='NumpadAdd'){e.preventDefault();send('zoomIn');}else if(e.key==='-'||e.code==='NumpadSubtract'){e.preventDefault();send('zoomOut');}else if(e.key==='0'||e.code==='Numpad0'){e.preventDefault();send('zoomReset');}else if(e.key==='1'){e.preventDefault();send('presetSmall');}else if(e.key==='2'){e.preventDefault();send('presetMedium');}else if(e.key==='3'){e.preventDefault();send('presetLarge');}}},true);"
        . "window.addEventListener('DOMContentLoaded',function(){pushMeta();scheduleFit();optimizeYouTube();});"
        . "window.addEventListener('load',function(){pushMeta();scheduleFit();optimizeYouTube();setTimeout(function(){window.__gmPushFavicon(false);},350);});"
        . "window.addEventListener('yt-navigate-finish',function(){window.__gmChatCollapsed=false;pushMeta();scheduleFit();setTimeout(optimizeYouTube,400);});"
        . "window.addEventListener('yt-page-data-updated',scheduleFit);"
        . "setTimeout(pushMeta,800);"
        . "})();"
    host.AddScriptToExecuteOnDocumentCreated(js)
    host.Navigate(win.app.url)
    host.Resize()
    MiniApp_ApplyZoom(win)
}

MiniApp_OnWebViewMessage(win, jsonStr) {
    if (!InStr(jsonStr, "__gmMiniApp"))
        return
    ev := JsonGetStr(jsonStr, "event")
    if (ev = "scrollUp") {
        MiniApp_ShowHeaderBar(win)
    } else if (ev = "scrollDown") {
        if (MiniApp_Settings.autoHideHeader && !win.menuOpen && !MiniApp_IsCursorInHeader(win))
            MiniApp_HideHeaderBar(win)
    } else if (ev = "f11") {
        SetTimer(() => MiniApp_ToggleFullscreen(win), -10)
    } else if (ev = "esc") {
        if (win.isFullscreen)
            SetTimer(() => MiniApp_ToggleFullscreen(win), -10)
        else
            SetTimer(() => MiniApp_HideWindow(win.id), -10)
    } else if (ev = "zoomIn") {
        MiniApp_AdjustZoom(win, 0.1)
    } else if (ev = "zoomOut") {
        MiniApp_AdjustZoom(win, -0.1)
    } else if (ev = "zoomReset") {
        MiniApp_SetZoom(win, 0.0)
    } else if (ev = "presetSmall") {
        SetTimer(() => MiniApp_ApplySizePreset(win, 320, 580), -10)
    } else if (ev = "presetMedium") {
        SetTimer(() => MiniApp_ApplySizePreset(win, 390, 700), -10)
    } else if (ev = "presetLarge") {
        SetTimer(() => MiniApp_ApplySizePreset(win, 450, 800), -10)
    } else if (ev = "fitZoom") {
        if ((!win.app.HasOwnProp("zoom") || win.app.zoom <= 0) && !win.isFullscreen && IsObject(win.wv) && win.wv.Controller) {
            if (RegExMatch(jsonStr, '"ratio"\s*:\s*([0-9.]+)', &rm)) {
                ratio := Float(rm[1])
                if (ratio > 0.5 && ratio < 0.99) {
                    curZ := win.wv.GetZoomFactor()
                    newZ := Round(Max(0.55, Min(1.0, curZ * ratio * 0.98)), 2)
                    if (newZ < curZ - 0.01)
                        win.wv.SetZoomFactor(newZ)
                }
            }
        }
    } else if (ev = "meta" || ev = "title") {
        newTitle := Trim(JsonGetStr(jsonStr, "title"))
        newUrl := Trim(JsonGetStr(jsonStr, "url"))
        urlChanged := false
        titleChanged := false
        if (newTitle != "" && win.app.HasOwnProp("autoTitle") && win.app.autoTitle && win.app.name != newTitle) {
            win.app.name := newTitle
            titleChanged := true
        }
        if (newUrl != "" && RegExMatch(newUrl, "i)^https?://") && win.app.HasOwnProp("pendingUrlSync") && win.app.pendingUrlSync) {
            win.app.pendingUrlSync := false
            if (!MiniApp_IsAuthRedirectUrl(win.app.url, newUrl) && win.app.url != newUrl) {
                win.app.url := newUrl
                urlChanged := true
            }
        }
        if (urlChanged || titleChanged) {
            MiniApp_SaveData()
            if (urlChanged)
                MiniApp_EnsureFaviconAsync(win.app.url, (*) => MiniApp_OnFaviconUpdated(win.id), win.id, true)
            MiniApp_UpdateHeaderTitle(win)
            MiniApp_SyncTrayTip(win.id)
            MiniApp_PushDashboardState()
        }
    } else if (ev = "favicon") {
        pageUrl := JsonGetStr(jsonStr, "pageUrl")
        if (pageUrl != "" && MiniApp_IsAuthRedirectUrl(win.app.url, pageUrl))
            return
        idCache := MiniApp_GetFaviconCachePathById(win.id)
        needSync := (!FileExist(idCache) || (win.app.HasOwnProp("pendingFaviconSync") && win.app.pendingFaviconSync))
        if (needSync) {
            win.app.pendingFaviconSync := false
            dataUrl := JsonGetStr(jsonStr, "dataUrl")
            favHref := JsonGetStr(jsonStr, "href")
            if (dataUrl != "" && MiniApp_SaveFaviconDataUrl(win.id, dataUrl, (*) => MiniApp_OnFaviconUpdated(win.id))) {
                ; Saved directly from WebView2 canvas
            } else if (favHref != "") {
                MiniApp_FetchFaviconTier1Async(win.id, win.app.url, true, (*) => MiniApp_OnFaviconUpdated(win.id), favHref)
            }
        }
    }
}

MiniApp_OnNativeTitleChanged(win, newTitle) {
    t := Trim(newTitle)
    if (t = "" || !IsObject(win) || !IsObject(win.app))
        return
    if (win.app.HasOwnProp("autoTitle") && win.app.autoTitle && win.app.name != t) {
        win.app.name := t
        MiniApp_SaveData()
        MiniApp_UpdateHeaderTitle(win)
        MiniApp_SyncTrayTip(win.id)
        MiniApp_PushDashboardState()
    }
}

MiniApp_ShowWindow(id) {
    global MiniApp_Windows
    if (!MiniApp_Windows.Has(id)) {
        MiniApp_OpenWindow(id)
        return
    }
    win := MiniApp_Windows[id]
    if (win.suspendTimerFn) {
        try SetTimer(win.suspendTimerFn, 0)
        win.suspendTimerFn := ""
    }
    if (IsObject(win.wv)) {
        try win.wv.Resume()
        try win.wv.SetVisible(true)
        try win.wv.SetMemoryUsageTargetLevel(0) ; NORMAL
    }
    if (DllCall("IsIconic", "Ptr", win.gui.Hwnd))
        WinRestore("ahk_id " . win.gui.Hwnd)
    win.gui.Show()
    MiniApp_ApplyPinState(win)
    try WinActivate("ahk_id " . win.gui.Hwnd)
    if (win.hoverTimerFn)
        try SetTimer(win.hoverTimerFn, 90)
    if (MiniApp_Settings.showHeaderOnOpen || !MiniApp_Settings.autoHideHeader) {
        MiniApp_ShowHeaderBar(win)
    }
    MiniApp_ApplyZoom(win)
    MiniApp_PushDashboardState()
}

MiniApp_HideWindow(id) {
    global MiniApp_Windows, MiniApp_Settings
    if (!MiniApp_Windows.Has(id))
        return
    win := MiniApp_Windows[id]
    MiniApp_SaveWindowBounds(win)
    MiniApp_HideHeaderBar(win)
    if (win.hoverTimerFn)
        try SetTimer(win.hoverTimerFn, 0)
    win.gui.Hide()
    if (IsObject(win.wv)) {
        try win.wv.SetVisible(false)
        try win.wv.SetMemoryUsageTargetLevel(1) ; LOW
    }
    if (MiniApp_Settings.autoSuspend && IsObject(win.wv)) {
        if (win.suspendTimerFn)
            try SetTimer(win.suspendTimerFn, 0)
        suspFn := () => MiniApp_AutoSuspendWindow(id)
        win.suspendTimerFn := suspFn
        SetTimer(suspFn, -300000) ; Ngủ đông sau 5 phút ẩn
    }
    MiniApp_PushDashboardState()
}

MiniApp_AutoSuspendWindow(id) {
    global MiniApp_Windows, MiniApp_Settings
    if (!MiniApp_Settings.autoSuspend || !MiniApp_Windows.Has(id))
        return
    win := MiniApp_Windows[id]
    win.suspendTimerFn := ""
    if (!IsObject(win.gui) || DllCall("IsWindowVisible", "Ptr", win.gui.Hwnd))
        return
    if (IsObject(win.wv)) {
        try win.wv.SetVisible(false)
        try win.wv.TrySuspend()
    }
}

MiniApp_CloseWindow(id) {
    global MiniApp_Windows, MiniApp_HwndToId, MiniApp_HeaderHwndToWin
    if (!MiniApp_Windows.Has(id))
        return
    win := MiniApp_Windows[id]
    MiniApp_SaveWindowBounds(win)
    if (win.hoverTimerFn)
        try SetTimer(win.hoverTimerFn, 0)
    if (win.headerAnimFn)
        try SetTimer(win.headerAnimFn, 0)
    if (win.saveTimerFn)
        try SetTimer(win.saveTimerFn, 0)
    if (win.suspendTimerFn)
        try SetTimer(win.suspendTimerFn, 0)
    if (win.headerFavBmp) {
        try DllCall("gdiplus\GdipDisposeImage", "Ptr", win.headerFavBmp)
        win.headerFavBmp := 0
    }
    if (IsObject(win.headerGui)) {
        try MiniApp_HeaderHwndToWin.Delete(win.headerGui.Hwnd)
        try win.headerGui.Destroy()
    }
    if (IsObject(win.wv))
        try win.wv.Close()
    hwnd := win.gui.Hwnd
    MiniApp_HwndToId.Delete(hwnd)
    MiniApp_Windows.Delete(id)
    try win.gui.Destroy()
    MiniApp_PushDashboardState()
}

MiniApp_OnWindowSize(win, minMax, nw, nh) {
    if (minMax = -1)
        return
    if (IsObject(win.wv))
        win.wv.Resize()
    MiniApp_SyncHeaderPosition(win)
    MiniApp_ApplyZoom(win)
    if (!win.saveTimerFn)
        win.saveTimerFn := (*) => MiniApp_SaveWindowBounds(win)
    SetTimer(win.saveTimerFn, -350)
}

MiniApp_CheckAutoUAOnResize(win, w, h) {
    if (win.isFullscreen || (win.app.HasOwnProp("autoUA") && !win.app.autoUA))
        return
    wantMobile := MiniApp_GetEffectiveMobileUA(win, w, h)
    if (wantMobile != win.lastAutoMobile) {
        win.lastAutoMobile := wantMobile
        if (IsObject(win.wv) && win.wv._ready) {
            MiniApp_ApplyUserAgent(win.wv, wantMobile, win.app.url)
            win.wv.Reload()
        }
    }
}

MiniApp_SaveWindowBounds(win) {
    if (win.isFullscreen)
        return
    try {
        if (!MiniApp_GetWindowRect(win.gui.Hwnd, &x, &y, &pw, &ph))
            return
        dpi := MiniApp_GetDpiScale(win.gui.Hwnd)
        w := Round(pw / dpi)
        h := Round(ph / dpi)
        if (w >= 280 && h >= 260) {
            win.app.x := x
            win.app.y := y
            win.app.width := w
            win.app.height := h
            MiniApp_SaveData()
            MiniApp_CheckAutoUAOnResize(win, w, h)
        }
    }
}

MiniApp_ApplySizePreset(win, w, h) {
    if (win.isFullscreen)
        MiniApp_ToggleFullscreen(win)
    hwnd := win.gui.Hwnd
    hMon := DllCall("MonitorFromWindow", "Ptr", hwnd, "UInt", 2, "Ptr")
    mi := Buffer(40, 0)
    NumPut("UInt", 40, mi, 0)
    if (DllCall("GetMonitorInfoW", "Ptr", hMon, "Ptr", mi.Ptr, "Int")) {
        waL := NumGet(mi, 20, "Int"), waT := NumGet(mi, 24, "Int")
        waR := NumGet(mi, 28, "Int"), waB := NumGet(mi, 32, "Int")
    } else {
        MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    }
    dpi := MiniApp_GetDpiScale(hwnd)
    maxLogicalW := Max(280, Round((waR - waL) / dpi) - 24)
    maxLogicalH := Max(260, Round((waB - waT) / dpi) - 24)
    tw := Min(maxLogicalW, Max(280, Integer(w)))
    th := Min(maxLogicalH, Max(260, Integer(h)))
    physW := Round(tw * dpi)
    physH := Round(th * dpi)
    try {
        if (MiniApp_GetWindowRect(hwnd, &cx, &cy)) {
            nx := Max(waL + 8, Min(waR - physW - 8, cx))
            ny := Max(waT + 8, Min(waB - physH - 8, cy))
            DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", nx, "Int", ny, "Int", physW, "Int", physH, "UInt", 0x0044)
        } else {
            win.gui.Show("w" . tw . " h" . th)
        }
    } catch {
        win.gui.Show("w" . tw . " h" . th)
    }
    win.app.width := tw
    win.app.height := th
    MiniApp_SaveData()
    MiniApp_ApplyZoom(win)
    MiniApp_CheckAutoUAOnResize(win, tw, th)
}

MiniApp_SetZoom(win, factor) {
    win.app.zoom := Float(factor)
    MiniApp_SaveData()
    MiniApp_ApplyZoom(win)
}

MiniApp_AdjustZoom(win, delta) {
    cur := 1.0
    if (IsObject(win.wv) && win.wv.Controller)
        cur := win.wv.GetZoomFactor()
    newZ := Round(Max(0.5, Min(2.5, cur + delta)), 2)
    MiniApp_SetZoom(win, newZ)
}

MiniApp_ToggleFullscreen(win) {
    hwnd := win.gui.Hwnd
    if (!win.isFullscreen) {
        try {
            win.gui.GetPos(&px, &py, &pw, &ph)
            win.preFsBounds := { x: px, y: py, w: pw, h: ph }
        }
        win.isFullscreen := true
        ; Tìm màn hình chứa cửa sổ hiện tại
        hMon := DllCall("MonitorFromWindow", "Ptr", hwnd, "UInt", 2, "Ptr")
        mi := Buffer(40, 0)
        NumPut("UInt", 40, mi, 0)
        if (DllCall("GetMonitorInfoW", "Ptr", hMon, "Ptr", mi.Ptr, "Int")) {
            mL := NumGet(mi, 4, "Int"), mT := NumGet(mi, 8, "Int")
            mR := NumGet(mi, 12, "Int"), mB := NumGet(mi, 16, "Int")
        } else {
            MonitorGet(, &mL, &mT, &mR, &mB)
        }
        if (IsObject(win.wv))
            win.wv.Padding := 0
        MiniApp_ApplyRoundedCorners(hwnd, 1) ; DWMWCP_DONOTROUND
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", mL, "Int", mT, "Int", mR - mL, "Int", mB - mT, "UInt", 0x0044) ; SWP_NOZORDER | SWP_SHOWWINDOW
        MiniApp_HideHeaderBar(win)
    } else {
        win.isFullscreen := false
        if (IsObject(win.wv))
            win.wv.Padding := 4
        MiniApp_ApplyRoundedCorners(hwnd, 2) ; DWMWCP_ROUND
        if (IsObject(win.preFsBounds)) {
            b := win.preFsBounds
            win.gui.Show("x" . b.x . " y" . b.y . " w" . b.w . " h" . b.h)
        } else {
            win.gui.Show("w" . win.app.width . " h" . win.app.height)
        }
        if (!MiniApp_Settings.autoHideHeader)
            MiniApp_ShowHeaderBar(win)
    }
    if (IsObject(win.wv))
        win.wv.Resize()
    MiniApp_SyncHeaderPosition(win)
    MiniApp_ApplyZoom(win)
}

MiniApp_OnWebFullScreenChanged(win, isFs) {
    if (!IsObject(win) || !IsObject(win.gui))
        return
    if (isFs && !win.isFullscreen)
        MiniApp_ToggleFullscreen(win)
    else if (!isFs && win.isFullscreen)
        MiniApp_ToggleFullscreen(win)
}

MiniApp_IsActiveWindow() {
    global MiniApp_HwndToId, MiniApp_Windows
    if (!IsSet(MiniApp_HwndToId) || !IsSet(MiniApp_Windows))
        return false
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (MiniApp_HwndToId.Has(fg))
        return true
    for _, win in MiniApp_Windows {
        if (IsObject(win.headerGui) && win.headerGui.Hwnd = fg)
            return true
    }
    return false
}

MiniApp_OnHotkeyF11() {
    global MiniApp_HwndToId, MiniApp_Windows
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (MiniApp_HwndToId.Has(fg)) {
        id := MiniApp_HwndToId[fg]
        if (MiniApp_Windows.Has(id))
            MiniApp_ToggleFullscreen(MiniApp_Windows[id])
        return
    }
    for _, win in MiniApp_Windows {
        if (IsObject(win.headerGui) && win.headerGui.Hwnd = fg) {
            MiniApp_ToggleFullscreen(win)
            return
        }
    }
}

; ========================================================
; THANH TIÊU ĐỀ HIỆN ĐẠI (NATIVE GDI+ PILL BAR - ZERO WEBVIEW2)
; ========================================================
MiniApp_EnsureGdip() {
    global MiniApp_GdipToken
    if (MiniApp_GdipToken)
        return true
    if (!DllCall("GetModuleHandle", "Str", "gdiplus", "Ptr"))
        DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    si := Buffer(24, 0)
    NumPut("UInt", 1, si, 0)
    tok := 0
    if (DllCall("gdiplus\GdiplusStartup", "Ptr*", &tok, "Ptr", si.Ptr, "Ptr", 0) = 0 && tok) {
        MiniApp_GdipToken := tok
        return true
    }
    return false
}

MiniApp_CreateHeaderBar(win) {
    global MiniApp_HeaderHwndToWin
    hg := Gui("-Caption +Parent" . win.gui.Hwnd)
    isDark := MiniApp_IsDarkTheme()
    hg.BackColor := isDark ? "1E222D" : "E3E9F4"
    hg.MarginX := 0
    hg.MarginY := 0

    win.headerGui := hg
    win.headerWV := ""
    win.headerReady := true
    MiniApp_HeaderHwndToWin[hg.Hwnd] := win
    MiniApp_EnsureGdip()
    MiniApp_LoadHeaderFaviconBitmap(win)
}

MiniApp_LoadHeaderFaviconBitmap(win) {
    favPath := MiniApp_GetCachedFaviconPath(win.app.url, win.id)
    if (favPath = "" || !FileExist(favPath))
        return
    mtime := ""
    fsize := 0
    try mtime := FileGetTime(favPath, "M")
    try fsize := FileGetSize(favPath)
    favKey := favPath . "|" . mtime . "|" . fsize
    if (win.headerFavPath = favKey && win.headerFavBmp)
        return
    if (win.headerFavBmp) {
        try DllCall("gdiplus\GdipDisposeImage", "Ptr", win.headerFavBmp)
        win.headerFavBmp := 0
    }
    pBmp := MiniApp_LoadGdipBitmapFromFileNoLock(favPath)
    if (pBmp) {
        win.headerFavBmp := pBmp
        win.headerFavPath := favKey
    }
}

MiniApp_InvalidateHeader(win) {
    if (IsObject(win.headerGui))
        try DllCall("InvalidateRect", "Ptr", win.headerGui.Hwnd, "Ptr", 0, "Int", 0)
}

MiniApp_PushHeaderState(win) {
    if (!IsObject(win.headerGui))
        return
    MiniApp_LoadHeaderFaviconBitmap(win)
    MiniApp_InvalidateHeader(win)
}

MiniApp_ExecuteHeaderAction(win, action) {
    switch action {
        case "back":
            if (IsObject(win.wv) && win.canGoBack)
                win.wv.GoBack()
        case "forward":
            if (IsObject(win.wv) && win.canGoForward)
                win.wv.GoForward()
        case "reload":
            if (IsObject(win.wv))
                win.wv.Reload()
        case "mute":
            if (IsObject(win.wv)) {
                win.wv.SetMuted(!win.isMuted)
                win.isMuted := win.wv.IsMuted()
                MiniApp_InvalidateHeader(win)
            }
        case "menu":
            global MiniApp_MenuVisible, MiniApp_MenuLastHideTick
            if (MiniApp_MenuVisible) {
                MiniApp_HideHeaderMenu()
                return
            }
            if ((A_TickCount - MiniApp_MenuLastHideTick) < 250)
                return
            SetTimer(() => MiniApp_ShowHeaderMenu(win), -10)
        case "close":
            if (MiniApp_Settings.closeOnX)
                MiniApp_CloseWindow(win.id)
            else
                MiniApp_HideWindow(win.id)
    }
}

MiniApp_HeaderAddRoundRect(pPath, x, y, w, h, r) {
    d := Min(r * 2, Min(w, h))
    if (d <= 0) {
        DllCall("gdiplus\GdipAddPathRectangle", "Ptr", pPath, "Float", x, "Float", y, "Float", w, "Float", h)
        return
    }
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x, "Float", y, "Float", d, "Float", d, "Float", 180, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x + w - d, "Float", y, "Float", d, "Float", d, "Float", 270, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x + w - d, "Float", y + h - d, "Float", d, "Float", d, "Float", 0, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", pPath, "Float", x, "Float", y + h - d, "Float", d, "Float", d, "Float", 90, "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", pPath)
}

MiniApp_OnHeaderEraseBkgnd(wParam, lParam, msg, hwnd) {
    global MiniApp_HeaderHwndToWin
    if (MiniApp_HeaderHwndToWin.Has(hwnd))
        return 1
}

MiniApp_OnHeaderPaint(wParam, lParam, msg, hwnd) {
    global MiniApp_HeaderHwndToWin
    if (!MiniApp_HeaderHwndToWin.Has(hwnd))
        return
    win := MiniApp_HeaderHwndToWin[hwnd]
    ps := Buffer(A_PtrSize = 8 ? 72 : 64, 0)
    hdc := DllCall("BeginPaint", "Ptr", hwnd, "Ptr", ps.Ptr, "Ptr")
    if (!hdc)
        return 0

    rc := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rc.Ptr)
    w := NumGet(rc, 8, "Int")
    h := NumGet(rc, 12, "Int")

    if (w > 0 && h > 0 && MiniApp_EnsureGdip()) {
        pBmp := 0, pG := 0
        if (DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &pBmp) = 0 && pBmp) {
            if (DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBmp, "Ptr*", &pG) = 0 && pG) {
                DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pG, "Int", 4)
                DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pG, "Int", 5)
                MiniApp_DrawHeaderContent(win, pG, w, h)
                DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pG)
            }
            pScreen := 0
            if (DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdc, "Ptr*", &pScreen) = 0 && pScreen) {
                DllCall("gdiplus\GdipDrawImageI", "Ptr", pScreen, "Ptr", pBmp, "Int", 0, "Int", 0)
                DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pScreen)
            }
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
        }
    }
    DllCall("EndPaint", "Ptr", hwnd, "Ptr", ps.Ptr)
    return 0
}

MiniApp_DrawHeaderContent(win, pG, w, h) {
    dpi := MiniApp_GetDpiScale(IsObject(win.gui) ? win.gui.Hwnd : 0)
    isDark := MiniApp_IsDarkTheme()

    ; Trạng thái thu gọn (thanh mỏng 6px với grabber ở giữa)
    if (h <= Round(14 * dpi)) {
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", pG, "UInt", isDark ? 0xEB1E222D : 0xEBE3E9F4)
        win.headerBtns := Map()
        gw := Round(44 * dpi), gh := Max(2, Round(3 * dpi))
        gx := (w - gw) / 2.0, gy := (h - gh) / 2.0
        pPath := 0
        DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
        MiniApp_HeaderAddRoundRect(pPath, gx, gy, gw, gh, gh / 2.0)
        pBrush := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", isDark ? 0x7A94A3B8 : 0x7A64748B, "Ptr*", &pBrush)
        DllCall("gdiplus\GdipFillPath", "Ptr", pG, "Ptr", pBrush, "Ptr", pPath)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
        return
    }

    ; Nền gradient giống CSS: linear-gradient(180deg, #eaeff8 0%, #dfe6f2 100%)
    pt1 := Buffer(8, 0), pt2 := Buffer(8, 0)
    NumPut("Float", 0, "Float", 0, pt1)
    NumPut("Float", 0, "Float", h, pt2)
    pBgGrad := 0
    colTop := isDark ? 0xFF232834 : 0xFFEAEFF8
    colBot := isDark ? 0xFF1A1E28 : 0xFFDFE6F2
    if (DllCall("gdiplus\GdipCreateLineBrush", "Ptr", pt1.Ptr, "Ptr", pt2.Ptr, "UInt", colTop, "UInt", colBot, "Int", 0, "Ptr*", &pBgGrad) = 0 && pBgGrad) {
        DllCall("gdiplus\GdipFillRectangle", "Ptr", pG, "Ptr", pBgGrad, "Float", 0, "Float", 0, "Float", w, "Float", h)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgGrad)
    } else {
        DllCall("gdiplus\GdipGraphicsClear", "Ptr", pG, "UInt", colTop)
    }

    ; Đường viền dưới nhẹ giống CSS: 1px solid rgba(15, 23, 42, 0.08)
    pPenSep := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", isDark ? 0x1AFFFFFF : 0x140F172A, "Float", 1.0, "Int", 2, "Ptr*", &pPenSep)
    DllCall("gdiplus\GdipDrawLine", "Ptr", pG, "Ptr", pPenSep, "Float", 0, "Float", h - 0.5, "Float", w, "Float", h - 0.5)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pPenSep)

    btnSz := Round(26 * dpi)
    gap := Round(2 * dpi)
    padX := Round(8 * dpi)
    by := (h - btnSz) / 2.0

    btns := Map()
    xL := padX
    for name in ["back", "forward", "reload"] {
        btns[name] := { x: xL, y: by, w: btnSz, h: btnSz }
        xL += btnSz + gap
    }
    xR := w - padX - btnSz
    btns["close"] := { x: xR, y: by, w: btnSz, h: btnSz }
    xR -= (btnSz + gap)
    btns["menu"] := { x: xR, y: by, w: btnSz, h: btnSz }
    if (win.isPlayingAudio || win.isMuted) {
        xR -= (btnSz + gap)
        btns["mute"] := { x: xR, y: by, w: btnSz, h: btnSz }
    }
    win.headerBtns := btns

    iconCol := isDark ? 0xFF94A3B8 : 0xFF475569
    iconDisabledCol := isDark ? 0x4D94A3B8 : 0x4D475569
    iconHovCol := isDark ? 0xFFF1F5F9 : 0xFF0F172A
    hoverBg := isDark ? 0x1AFFFFFF : 0x120F172A
    pressBg := isDark ? 0x2BFFFFFF : 0x1E0F172A

    for name, rc in btns {
        isDisabled := (name = "back" && !win.canGoBack) || (name = "forward" && !win.canGoForward)
        isHov := (!isDisabled && win.headerHoverBtn = name)
        isPrs := (!isDisabled && win.headerPressedBtn = name)
        if (isHov || isPrs) {
            if (name = "close")
                fill := isDark ? (isPrs ? 0x44EF4444 : 0x2EEF4444) : (isPrs ? 0x38EF4444 : 0x26EF4444)
            else
                fill := isPrs ? pressBg : hoverBg
            pPath := 0, pBr := 0
            DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
            MiniApp_HeaderAddRoundRect(pPath, rc.x, rc.y, rc.w, rc.h, Round(7 * dpi))
            DllCall("gdiplus\GdipCreateSolidFill", "UInt", fill, "Ptr*", &pBr)
            DllCall("gdiplus\GdipFillPath", "Ptr", pG, "Ptr", pBr, "Ptr", pPath)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBr)
            DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)
        }
        if (isDisabled)
            col := iconDisabledCol
        else if (name = "close" && (isHov || isPrs))
            col := isDark ? 0xFFF87171 : 0xFFDC2626
        else if (name = "mute" && win.isMuted)
            col := isDark ? 0xFFF87171 : 0xFFDC2626
        else
            col := (isHov || isPrs) ? iconHovCol : iconCol
        iconName := (name = "mute" && win.isMuted) ? "muted" : name
        MiniApp_DrawHeaderButtonIcon(pG, iconName, rc.x, rc.y, rc.w, rc.h, col, dpi)
    }

    ; Vẽ Title Pill ở giữa (gap 6px, max-width 320px giống CSS)
    availL := xL + Round(4 * dpi)
    availR := xR - Round(6 * dpi)
    availW := availR - availL
    if (availW >= Round(60 * dpi)) {
        pillW := Min(availW, Round(320 * dpi))
        pillL := availL + (availW - pillW) / 2.0
        pillH := Round(26 * dpi)
        pillY := (h - pillH) / 2.0
        pPath := 0, pBr := 0, pPen := 0
        DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPath)
        MiniApp_HeaderAddRoundRect(pPath, pillL, pillY, pillW, pillH, pillH / 2.0)
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", isDark ? 0xEB2A303E : 0xEBFFFFFF, "Ptr*", &pBr)
        DllCall("gdiplus\GdipFillPath", "Ptr", pG, "Ptr", pBr, "Ptr", pPath)
        DllCall("gdiplus\GdipCreatePen1", "UInt", isDark ? 0x1AFFFFFF : 0x120F172A, "Float", 1.0, "Int", 2, "Ptr*", &pPen)
        DllCall("gdiplus\GdipDrawPath", "Ptr", pG, "Ptr", pPen, "Ptr", pPath)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBr)
        DllCall("gdiplus\GdipDeletePath", "Ptr", pPath)

        ; Favicon hoặc chữ cái đầu (15x15px, bo góc 4px giống CSS .pill-icon)
        icoSz := Round(15 * dpi)
        icoX := pillL + Round(8 * dpi)
        icoY := pillY + (pillH - icoSz) / 2.0
        if (win.headerFavBmp) {
            pClip := 0
            DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pClip)
            MiniApp_HeaderAddRoundRect(pClip, icoX, icoY, icoSz, icoSz, Round(4 * dpi))
            DllCall("gdiplus\GdipSetClipPath", "Ptr", pG, "Ptr", pClip, "Int", 0)
            DllCall("gdiplus\GdipDrawImageRectI", "Ptr", pG, "Ptr", win.headerFavBmp, "Int", Round(icoX), "Int", Round(icoY), "Int", icoSz, "Int", icoSz)
            DllCall("gdiplus\GdipResetClip", "Ptr", pG)
            DllCall("gdiplus\GdipDeletePath", "Ptr", pClip)
        } else {
            initChar := StrUpper(SubStr(Trim(win.app.name), 1, 1))
            if (initChar = "")
                initChar := "?"
            pPathI := 0, pBrI := 0
            DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &pPathI)
            MiniApp_HeaderAddRoundRect(pPathI, icoX, icoY, icoSz, icoSz, Round(4 * dpi))
            DllCall("gdiplus\GdipCreateSolidFill", "UInt", isDark ? 0x333B82F6 : 0xFFEFF6FF, "Ptr*", &pBrI)
            DllCall("gdiplus\GdipFillPath", "Ptr", pG, "Ptr", pBrI, "Ptr", pPathI)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrI)
            DllCall("gdiplus\GdipDeletePath", "Ptr", pPathI)
            MiniApp_DrawHeaderText(pG, initChar, icoX, icoY, icoSz, icoSz, isDark ? 0xFF60A5FA : 0xFF2563EB, 10.0 * dpi, 1, 1)
        }

        ; Tên app (12px Segoe UI giống CSS .pill-title)
        txtX := icoX + icoSz + Round(6 * dpi)
        txtW := Max(10, pillL + pillW - Round(10 * dpi) - txtX)
        MiniApp_DrawHeaderText(pG, win.app.name, txtX, pillY, txtW, pillH, isDark ? 0xFFE2E8F0 : 0xFF1E293B, 12.0 * dpi, 0, 0)
    }
}

MiniApp_DrawHeaderButtonIcon(pG, name, x, y, w, h, argb, dpi) {
    cx := x + w / 2.0, cy := y + h / 2.0
    pPen := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", argb, "Float", 1.55 * dpi, "Int", 2, "Ptr*", &pPen)
    DllCall("gdiplus\GdipSetPenStartCap", "Ptr", pPen, "Int", 2)
    DllCall("gdiplus\GdipSetPenEndCap", "Ptr", pPen, "Int", 2)
    DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", pPen, "Int", 2)
    s := 14.0 * dpi / 24.0
    switch name {
        case "back":
            pts := Buffer(24, 0)
            NumPut("Float", cx + 3.0 * s, "Float", cy - 6.0 * s, "Float", cx - 3.0 * s, "Float", cy, "Float", cx + 3.0 * s, "Float", cy + 6.0 * s, pts)
            DllCall("gdiplus\GdipDrawLines", "Ptr", pG, "Ptr", pPen, "Ptr", pts.Ptr, "Int", 3)
        case "forward":
            pts := Buffer(24, 0)
            NumPut("Float", cx - 3.0 * s, "Float", cy - 6.0 * s, "Float", cx + 3.0 * s, "Float", cy, "Float", cx - 3.0 * s, "Float", cy + 6.0 * s, pts)
            DllCall("gdiplus\GdipDrawLines", "Ptr", pG, "Ptr", pPen, "Ptr", pts.Ptr, "Int", 3)
        case "reload":
            ; Khớp chính xác SVG: <path d="M21 12a9 9 0 1 1-2.64-6.36"/><polyline points="21 3 21 9 15 9"/>
            sr := 13.0 * dpi / 24.0
            r := 9.0 * sr
            DllCall("gdiplus\GdipDrawArc", "Ptr", pG, "Ptr", pPen, "Float", cx - r, "Float", cy - r, "Float", r * 2, "Float", r * 2, "Float", 0.0, "Float", 315.0)
            pts := Buffer(24, 0)
            NumPut("Float", cx + 9.0 * sr, "Float", cy - 9.0 * sr, "Float", cx + 9.0 * sr, "Float", cy - 3.0 * sr, "Float", cx + 3.0 * sr, "Float", cy - 3.0 * sr, pts)
            DllCall("gdiplus\GdipDrawLines", "Ptr", pG, "Ptr", pPen, "Ptr", pts.Ptr, "Int", 3)
        case "menu":
            pBr := 0
            DllCall("gdiplus\GdipCreateSolidFill", "UInt", argb, "Ptr*", &pBr)
            dr := 1.45 * dpi
            for dx in [-4.5 * dpi, 0.0, 4.5 * dpi]
                DllCall("gdiplus\GdipFillEllipse", "Ptr", pG, "Ptr", pBr, "Float", cx + dx - dr, "Float", cy - dr, "Float", dr * 2, "Float", dr * 2)
            DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBr)
        case "close":
            cs := 3.6 * dpi
            DllCall("gdiplus\GdipDrawLine", "Ptr", pG, "Ptr", pPen, "Float", cx - cs, "Float", cy - cs, "Float", cx + cs, "Float", cy + cs)
            DllCall("gdiplus\GdipDrawLine", "Ptr", pG, "Ptr", pPen, "Float", cx + cs, "Float", cy - cs, "Float", cx - cs, "Float", cy + cs)
        case "mute", "muted":
            ; Biểu tượng loa (nhỏ gọn 14px)
            pts := Buffer(40, 0)
            NumPut("Float", cx - 5.0 * s, "Float", cy - 3.0 * s
                 , "Float", cx - 2.0 * s, "Float", cy - 3.0 * s
                 , "Float", cx + 2.0 * s, "Float", cy - 6.0 * s
                 , "Float", cx + 2.0 * s, "Float", cy + 6.0 * s
                 , "Float", cx - 2.0 * s, "Float", cy + 3.0 * s, pts)
            DllCall("gdiplus\GdipDrawLines", "Ptr", pG, "Ptr", pPen, "Ptr", pts.Ptr, "Int", 5)
            DllCall("gdiplus\GdipDrawLine", "Ptr", pG, "Ptr", pPen, "Float", cx - 5.0 * s, "Float", cy - 3.0 * s, "Float", cx - 5.0 * s, "Float", cy + 3.0 * s)
            DllCall("gdiplus\GdipDrawLine", "Ptr", pG, "Ptr", pPen, "Float", cx - 5.0 * s, "Float", cy + 3.0 * s, "Float", cx - 2.0 * s, "Float", cy + 3.0 * s)
            if (name = "mute") {
                DllCall("gdiplus\GdipDrawArc", "Ptr", pG, "Ptr", pPen, "Float", cx + 2.5 * s, "Float", cy - 3.5 * s, "Float", 5.0 * s, "Float", 7.0 * s, "Float", -60.0, "Float", 120.0)
            } else {
                DllCall("gdiplus\GdipDrawLine", "Ptr", pG, "Ptr", pPen, "Float", cx + 4.0 * s, "Float", cy - 3.0 * s, "Float", cx + 8.0 * s, "Float", cy + 3.0 * s)
                DllCall("gdiplus\GdipDrawLine", "Ptr", pG, "Ptr", pPen, "Float", cx + 8.0 * s, "Float", cy - 3.0 * s, "Float", cx + 4.0 * s, "Float", cy + 3.0 * s)
            }
    }
    DllCall("gdiplus\GdipDeletePen", "Ptr", pPen)
}

MiniApp_DrawHeaderText(pG, text, x, y, w, h, argb, ptSize, bold := 0, center := 0) {
    pFam := 0, pFont := 0, pFmt := 0, pBr := 0
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &pFam)
    if (!pFam)
        DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "Ptr*", &pFam)
    DllCall("gdiplus\GdipCreateFont", "Ptr", pFam, "Float", ptSize, "Int", bold ? 1 : 0, "Int", 2, "Ptr*", &pFont)
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0x1000, "Int", 0, "Ptr*", &pFmt) ; StringFormatFlagsNoWrap
    DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFmt, "Int", center ? 1 : 0)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", pFmt, "Int", 1) ; Vertical center
    DllCall("gdiplus\GdipSetStringFormatTrimming", "Ptr", pFmt, "Int", 3)  ; EllipsisCharacter
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", argb, "Ptr*", &pBr)
    rcF := Buffer(16, 0)
    NumPut("Float", x, "Float", y, "Float", w, "Float", h, rcF)
    DllCall("gdiplus\GdipDrawString", "Ptr", pG, "WStr", text, "Int", -1, "Ptr", pFont, "Ptr", rcF.Ptr, "Ptr", pFmt, "Ptr", pBr)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBr)
    DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFmt)
    DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFam)
}

MiniApp_HeaderHitTest(win, mx, my) {
    for name, rc in win.headerBtns {
        if (mx >= rc.x && mx <= rc.x + rc.w && my >= rc.y && my <= rc.y + rc.h)
            return name
    }
    return "drag"
}

MiniApp_OnHeaderMouseMove(wParam, lParam, msg, hwnd) {
    global MiniApp_HeaderHwndToWin
    if (!MiniApp_HeaderHwndToWin.Has(hwnd))
        return
    win := MiniApp_HeaderHwndToWin[hwnd]
    mx := lParam & 0xFFFF
    my := (lParam >> 16) & 0xFFFF
    if (mx >= 0x8000)
        mx -= 0x10000
    if (my >= 0x8000)
        my -= 0x10000

    tme := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
    NumPut("UInt", tme.Size, "UInt", 2, "Ptr", hwnd, "UInt", 0, tme) ; TME_LEAVE = 2
    DllCall("TrackMouseEvent", "Ptr", tme.Ptr)

    hit := MiniApp_HeaderHitTest(win, mx, my)
    hov := (hit = "drag") ? "" : hit
    if (win.headerHoverBtn != hov) {
        win.headerHoverBtn := hov
        MiniApp_InvalidateHeader(win)
    }
}

MiniApp_OnHeaderMouseLeave(wParam, lParam, msg, hwnd) {
    global MiniApp_HeaderHwndToWin
    if (!MiniApp_HeaderHwndToWin.Has(hwnd))
        return
    win := MiniApp_HeaderHwndToWin[hwnd]
    if (win.headerHoverBtn != "" || win.headerPressedBtn != "") {
        win.headerHoverBtn := ""
        win.headerPressedBtn := ""
        MiniApp_InvalidateHeader(win)
    }
}

MiniApp_OnHeaderLButtonDown(wParam, lParam, msg, hwnd) {
    global MiniApp_HeaderHwndToWin
    if (!MiniApp_HeaderHwndToWin.Has(hwnd))
        return
    win := MiniApp_HeaderHwndToWin[hwnd]
    mx := lParam & 0xFFFF
    my := (lParam >> 16) & 0xFFFF
    if (mx >= 0x8000)
        mx -= 0x10000
    if (my >= 0x8000)
        my -= 0x10000

    hit := MiniApp_HeaderHitTest(win, mx, my)
    if (hit = "drag") {
        MiniApp_StartDragWindow(win)
        return 0
    }
    win.headerPressedBtn := hit
    DllCall("SetCapture", "Ptr", hwnd)
    MiniApp_InvalidateHeader(win)
    return 0
}

MiniApp_OnHeaderLButtonUp(wParam, lParam, msg, hwnd) {
    global MiniApp_HeaderHwndToWin
    if (!MiniApp_HeaderHwndToWin.Has(hwnd))
        return
    win := MiniApp_HeaderHwndToWin[hwnd]
    if (win.headerPressedBtn = "")
        return 0
    pressed := win.headerPressedBtn
    win.headerPressedBtn := ""
    try DllCall("ReleaseCapture")
    mx := lParam & 0xFFFF
    my := (lParam >> 16) & 0xFFFF
    if (mx >= 0x8000)
        mx -= 0x10000
    if (my >= 0x8000)
        my -= 0x10000
    hit := MiniApp_HeaderHitTest(win, mx, my)
    MiniApp_InvalidateHeader(win)
    if (hit = pressed)
        MiniApp_ExecuteHeaderAction(win, pressed)
    return 0
}

MiniApp_UpdateHeaderTitle(win) {
    MiniApp_PushHeaderState(win)
    try win.gui.Title := win.app.name
}

MiniApp_StartDragWindow(win) {
    if (win.isFullscreen)
        return
    try {
        DllCall("ReleaseCapture")
        PostMessage(0x00A1, 2, 0, , "ahk_id " . win.gui.Hwnd) ; WM_NCLBUTTONDOWN HTCAPTION
    }
}

MiniApp_SyncHeaderPosition(win) {
    if (!IsObject(win.headerGui))
        return
    dpi := MiniApp_GetDpiScale(IsObject(win.gui) ? win.gui.Hwnd : 0)
    hh := Round(38 * dpi)
    pad := win.isFullscreen ? 0 : 4
    if (!win.headerVisible && win.headerOffset <= -hh) {
        if (win.isFullscreen) {
            if (IsObject(win.wv)) {
                win.wv.PaddingTop := 0
                win.wv.Resize()
            }
            try win.headerGui.Hide()
            return
        }
        thinH := Round(6 * dpi)
        try {
            rc := Buffer(16, 0)
            if (DllCall("GetClientRect", "Ptr", win.gui.Hwnd, "Ptr", rc.Ptr)) {
                cw := NumGet(rc, 8, "Int")
                hw := Max(200, cw - pad * 2)
                if (IsObject(win.wv)) {
                    win.wv.PaddingTop := pad + thinH
                    win.wv.Resize()
                }
                DllCall("SetWindowPos", "Ptr", win.headerGui.Hwnd, "Ptr", 0, "Int", pad, "Int", pad, "Int", hw, "Int", thinH, "UInt", 0x0050)
                MiniApp_InvalidateHeader(win)
            }
        }
        return
    }
    try {
        rc := Buffer(16, 0)
        if (!DllCall("GetClientRect", "Ptr", win.gui.Hwnd, "Ptr", rc.Ptr))
            return
        cw := NumGet(rc, 8, "Int")
        hw := Max(200, cw - pad * 2)
        yPos := pad + win.headerOffset
        visibleH := Max(0, hh + win.headerOffset)
        ; Đẩy nội dung WebView2 xuống dưới thanh header thay vì phủ đè lên web
        if (IsObject(win.wv)) {
            win.wv.PaddingTop := pad + visibleH
            win.wv.Resize()
        }
        DllCall("SetWindowPos", "Ptr", win.headerGui.Hwnd, "Ptr", 0, "Int", pad, "Int", yPos, "Int", hw, "Int", hh, "UInt", 0x0050) ; SWP_NOACTIVATE | SWP_SHOWWINDOW
        MiniApp_InvalidateHeader(win)
    }
}

MiniApp_AnimateHeaderStep(win) {
    if (!IsObject(win.headerGui)) {
        if (win.headerAnimFn)
            try SetTimer(win.headerAnimFn, 0)
        return
    }
    dpi := MiniApp_GetDpiScale(IsObject(win.gui) ? win.gui.Hwnd : 0)
    hh := Round(38 * dpi)
    pad := win.isFullscreen ? 0 : 4
    target := win.headerTargetOffset
    diff := target - win.headerOffset
    if (Abs(diff) <= 2) {
        win.headerOffset := target
        if (win.headerAnimFn)
            try SetTimer(win.headerAnimFn, 0)
        if (target <= -hh) {
            win.headerVisible := false
            MiniApp_SyncHeaderPosition(win)
            return
        }
    } else {
        step := Round(diff * 0.35)
        if (step = 0)
            step := (diff > 0) ? 2 : -2
        win.headerOffset += step
    }
    MiniApp_SyncHeaderPosition(win)
}

MiniApp_StartHeaderAnim(win, targetOffset) {
    win.headerTargetOffset := targetOffset
    if (!win.headerAnimFn)
        win.headerAnimFn := (*) => MiniApp_AnimateHeaderStep(win)
    SetTimer(win.headerAnimFn, 16)
}

MiniApp_ShowHeaderBar(win) {
    if (win.headerVisible && win.headerTargetOffset = 0)
        return
    win.headerVisible := true
    MiniApp_SyncHeaderPosition(win)
    MiniApp_StartHeaderAnim(win, 0)
}

MiniApp_HideHeaderBar(win) {
    dpi := MiniApp_GetDpiScale(IsObject(win.gui) ? win.gui.Hwnd : 0)
    hh := Round(38 * dpi)
    if (!win.headerVisible && win.headerTargetOffset <= -hh)
        return
    win.headerVisible := false
    MiniApp_StartHeaderAnim(win, -hh)
}

MiniApp_IsCursorInHeader(win) {
    if (!IsObject(win.gui))
        return false
    MouseGetPos(&mx, &my)
    if (!MiniApp_GetWindowRect(win.gui.Hwnd, &wx, &wy, &ww, &wh))
        return false
    hdrH := Round(44 * MiniApp_GetDpiScale(win.gui.Hwnd))
    return (mx >= wx && mx <= wx + ww && my >= wy && my <= wy + hdrH)
}

MiniApp_PollHeaderHover(win) {
    if (!IsObject(win.gui) || !DllCall("IsWindowVisible", "Ptr", win.gui.Hwnd)) {
        MiniApp_HideHeaderBar(win)
        return
    }
    if (win.menuOpen)
        return

    MouseGetPos(&mx, &my)
    if (!MiniApp_GetWindowRect(win.gui.Hwnd, &wx, &wy, &ww, &wh))
        return
    dpi := MiniApp_GetDpiScale(win.gui.Hwnd)
    trigH := Round(12 * dpi)
    hdrH := Round(44 * dpi)

    ; Fallback: rê chuột sát mép trên cùng (12px) để mở header khi trang không cuộn được
    inTopTrigger := (mx >= wx + Round(12 * dpi) && mx <= wx + ww - Round(12 * dpi) && my >= wy && my <= wy + trigH)
    inHeaderBar := (mx >= wx && mx <= wx + ww && my >= wy && my <= wy + hdrH)

    if (inTopTrigger) {
        win.leaveTicks := 0
        MiniApp_ShowHeaderBar(win)
    } else if (win.headerVisible && inHeaderBar) {
        win.leaveTicks := 0
    } else if (win.isFullscreen && win.headerVisible) {
        win.leaveTicks += 1
        if (win.leaveTicks >= 8) {
            win.leaveTicks := 0
            MiniApp_HideHeaderBar(win)
        }
    }
}

MiniApp_IsDarkTheme() {
    try return ResolveSettingsIsDark(LoadSettingsTheme())
    catch
        return false
}

MiniApp_BuildMenuStateJson(win) {
    app := win.app
    sizePreset := ""
    if (!win.isFullscreen) {
        if (Abs(app.width - 320) <= 15 && Abs(app.height - 580) <= 25)
            sizePreset := "small"
        else if (Abs(app.width - 390) <= 15 && Abs(app.height - 700) <= 25)
            sizePreset := "medium"
        else if (Abs(app.width - 450) <= 20 && Abs(app.height - 800) <= 30)
            sizePreset := "large"
    }
    viewMode := (!app.HasOwnProp("autoUA") || app.autoUA) ? "auto" : (app.mobileUA ? "mobile" : "desktop")
    strs := '{"small":"' . EscapeJsonStr(L("MA_MenuSizeSmall")) . '"'
        . ',"medium":"' . EscapeJsonStr(L("MA_MenuSizeMedium")) . '"'
        . ',"large":"' . EscapeJsonStr(L("MA_MenuSizeLandscape")) . '"'
        . ',"viewMode":"' . EscapeJsonStr(L("MA_MenuViewMode")) . '"'
        . ',"viewAuto":"' . EscapeJsonStr(L("MA_MenuViewAuto")) . '"'
        . ',"viewMobile":"' . EscapeJsonStr(L("MA_MenuViewMobile")) . '"'
        . ',"viewDesktop":"' . EscapeJsonStr(L("MA_MenuViewDesktop")) . '"'
        . ',"fullscreen":"' . EscapeJsonStr(L("MA_MenuFullscreen")) . '"'
        . ',"alwaysOnTop":"' . EscapeJsonStr(L("MA_MenuAlwaysOnTop")) . '"'
        . ',"pinTray":"' . EscapeJsonStr(L("MA_MenuPinTray")) . '"'
        . ',"openBrowser":"' . EscapeJsonStr(L("MA_MenuOpenBrowser")) . '"'
        . ',"copyUrl":"' . EscapeJsonStr(L("MA_MenuCopyUrl")) . '"'
        . ',"close":"' . EscapeJsonStr(L("MA_MenuClose")) . '"}'
    return '{"type":"menuState","theme":"' . (MiniApp_IsDarkTheme() ? "dark" : "light") . '","sizePreset":"' . sizePreset . '","viewMode":"' . viewMode . '"'
        . ',"isFullscreen":' . (win.isFullscreen ? "true" : "false")
        . ',"alwaysOnTop":' . (app.alwaysOnTop ? "true" : "false")
        . ',"pinTray":' . (app.pinTray ? "true" : "false")
        . ',"strings":' . strs . '}'
}

MiniApp_PushMenuState() {
    global MiniApp_MenuWV, MiniApp_MenuReady, MiniApp_MenuWin
    if (!MiniApp_MenuWV || !MiniApp_MenuReady || !IsObject(MiniApp_MenuWin))
        return
    try MiniApp_MenuWV.PostWebMessageAsJson(MiniApp_BuildMenuStateJson(MiniApp_MenuWin))
}

MiniApp_ShowHeaderMenu(win) {
    global MiniApp_MenuGui, MiniApp_MenuWV, MiniApp_MenuReady, MiniApp_MenuVisible, MiniApp_MenuWin
    MiniApp_MenuWin := win
    win.menuOpen := true

    dpi := MiniApp_GetDpiScale(IsObject(win.gui) ? win.gui.Hwnd : 0)
    w := 232
    h := 304
    physW := Round(w * dpi)
    physH := Round(h * dpi)
    waL := 0, waT := 0, waR := A_ScreenWidth, waB := A_ScreenHeight
    gotWa := false
    if (IsObject(win.gui)) {
        hMon := DllCall("MonitorFromWindow", "Ptr", win.gui.Hwnd, "UInt", 2, "Ptr")
        mi := Buffer(40, 0)
        NumPut("UInt", 40, mi, 0)
        if (hMon && DllCall("GetMonitorInfoW", "Ptr", hMon, "Ptr", mi.Ptr, "Int")) {
            waL := NumGet(mi, 20, "Int"), waT := NumGet(mi, 24, "Int")
            waR := NumGet(mi, 28, "Int"), waB := NumGet(mi, 32, "Int")
            gotWa := true
        }
    }
    if (!gotWa)
        MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    try {
        if (MiniApp_GetWindowRect(win.headerGui.Hwnd, &hx, &hy, &hw, &hh)) {
            x := Max(waL + 8, Min(waR - physW - 8, hx + hw - physW))
            y := Max(waT + 8, Min(waB - physH - 8, hy + hh + Round(4 * dpi)))
        } else {
            x := waL + 100
            y := waT + 100
        }
    } catch {
        x := waL + 100
        y := waT + 100
    }

    isDark := MiniApp_IsDarkTheme()
    if (!MiniApp_MenuGui) {
        g := Gui("-Caption +ToolWindow +AlwaysOnTop", "MiniAppMenu")
        g.BackColor := isDark ? "222631" : "FFFFFF"
        g.MarginX := 0
        g.MarginY := 0
        g.Show("Hide w" . w . " h" . h)
        DllCall("SetWindowPos", "Ptr", g.Hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", physW, "Int", physH, "UInt", 0x0044)
        MiniApp_ApplyDwmStyling(g.Hwnd, isDark)
        MiniApp_MenuGui := g
        MiniApp_MenuVisible := true
        wv := WebView2Host(g, "", MiniApp_OnMenuReady, isDark ? 0xFF222631 : 0xFFFFFFFF, false)
        wv.OnMessage := MiniApp_OnMenuMessage
        MiniApp_MenuWV := wv
        try WinActivate("ahk_id " . g.Hwnd)
        return
    }

    MiniApp_MenuVisible := true
    MiniApp_MenuGui.BackColor := isDark ? "222631" : "FFFFFF"
    DllCall("SetWindowPos", "Ptr", MiniApp_MenuGui.Hwnd, "Ptr", 0, "Int", x, "Int", y, "Int", physW, "Int", physH, "UInt", 0x0044)
    if (MiniApp_MenuWV) {
        MiniApp_MenuWV.Resize()
        MiniApp_MenuWV.SetBackgroundColor(isDark ? 0xFF222631 : 0xFFFFFFFF)
        MiniApp_MenuWV.SetVisible(true)
    }
    MiniApp_ApplyDwmStyling(MiniApp_MenuGui.Hwnd, isDark)
    MiniApp_PushMenuState()
    try WinActivate("ahk_id " . MiniApp_MenuGui.Hwnd)
    if (MiniApp_MenuWV)
        MiniApp_MenuWV.Focus()
}

MiniApp_HideHeaderMenu() {
    global MiniApp_MenuGui, MiniApp_MenuWV, MiniApp_MenuVisible, MiniApp_MenuLastHideTick, MiniApp_MenuWin
    MiniApp_MenuVisible := false
    MiniApp_MenuLastHideTick := A_TickCount
    if (IsObject(MiniApp_MenuWin))
        MiniApp_MenuWin.menuOpen := false
    if (MiniApp_MenuWV)
        MiniApp_MenuWV.SetVisible(false)
    if (MiniApp_MenuGui)
        MiniApp_MenuGui.Hide()
}

MiniApp_OnMenuReady(wv) {
    global MiniApp_MenuReady
    MiniApp_MenuReady := true
    uiDir := A_ScriptDir . "\ui"
    if (wv.SetVirtualHostNameToFolderMapping("miniapp.gm.local", uiDir, 1)) {
        wv.Navigate("https://miniapp.gm.local/miniapp-menu.html")
    } else {
        htmlPath := uiDir . "\miniapp-menu.html"
        if (FileExist(htmlPath))
            wv.Navigate("file:///" . StrReplace(htmlPath, "\", "/"))
    }
}

MiniApp_OnMenuMessage(jsonStr) {
    global MiniApp_MenuGui, MiniApp_MenuWV, MiniApp_MenuWin
    action := JsonGetStr(jsonStr, "action")
    win := MiniApp_MenuWin
    switch action {
        case "ready":
            MiniApp_PushMenuState()
        case "dismiss":
            MiniApp_HideHeaderMenu()
        case "resizeMenu":
            h := JsonGetInt(jsonStr, "height", 0)
            if (h > 100 && MiniApp_MenuGui) {
                try {
                    dpi := MiniApp_GetDpiScale(MiniApp_MenuGui.Hwnd)
                    logicalH := Max(180, Integer(h) + 2)
                    physW := Round(232 * dpi)
                    physH := Round(logicalH * dpi)
                    DllCall("SetWindowPos", "Ptr", MiniApp_MenuGui.Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", physW, "Int", physH, "UInt", 0x0016)
                    if (MiniApp_MenuWV) {
                        MiniApp_MenuWV.Resize()
                        SetTimer(() => (MiniApp_MenuWV ? MiniApp_MenuWV.Resize() : 0), -25)
                    }
                }
            }
        case "presetSize":
            if (!IsObject(win))
                return
            sz := JsonGetStr(jsonStr, "size")
            MiniApp_HideHeaderMenu()
            if (sz = "small")
                SetTimer(() => MiniApp_ApplySizePreset(win, 320, 580), -10)
            else if (sz = "medium")
                SetTimer(() => MiniApp_ApplySizePreset(win, 390, 700), -10)
            else if (sz = "large")
                SetTimer(() => MiniApp_ApplySizePreset(win, 450, 800), -10)
        case "viewMode":
            if (!IsObject(win))
                return
            mode := JsonGetStr(jsonStr, "mode")
            MiniApp_HideHeaderMenu()
            SetTimer(() => MiniApp_SetViewMode(win, mode), -10)
        case "fullscreen":
            if (!IsObject(win))
                return
            MiniApp_HideHeaderMenu()
            SetTimer(() => MiniApp_ToggleFullscreen(win), -10)
        case "alwaysOnTop":
            if (!IsObject(win))
                return
            MiniApp_HideHeaderMenu()
            SetTimer(() => MiniApp_ToggleAlwaysOnTop(win), -10)
        case "pinTray":
            if (!IsObject(win))
                return
            MiniApp_HideHeaderMenu()
            SetTimer(() => MiniApp_TogglePinTray(win.app.id), -10)
        case "openBrowser":
            if (!IsObject(win))
                return
            url := win.app.url
            MiniApp_HideHeaderMenu()
            try Run(url)
        case "copyUrl":
            if (!IsObject(win))
                return
            A_Clipboard := win.app.url
            MiniApp_HideHeaderMenu()
        case "closeApp":
            if (!IsObject(win))
                return
            id := win.app.id
            MiniApp_HideHeaderMenu()
            SetTimer(() => MiniApp_CloseWindow(id), -10)
    }
}

MiniApp_SetViewMode(win, mode) {
    if (mode = "auto") {
        win.app.autoUA := true
    } else if (mode = "mobile") {
        win.app.autoUA := false
        win.app.mobileUA := true
    } else {
        win.app.autoUA := false
        win.app.mobileUA := false
    }
    eff := MiniApp_GetEffectiveMobileUA(win)
    win.lastAutoMobile := eff
    MiniApp_SaveData()
    if (IsObject(win.wv) && win.wv._ready) {
        MiniApp_ApplyUserAgent(win.wv, eff, win.app.url)
        win.wv.Navigate(win.app.url)
    }
    MiniApp_PushDashboardState()
}

MiniApp_ToggleMobileUA(win) {
    eff := MiniApp_GetEffectiveMobileUA(win)
    win.app.autoUA := false
    win.app.mobileUA := !eff
    win.lastAutoMobile := win.app.mobileUA
    MiniApp_SaveData()
    if (IsObject(win.wv) && win.wv._ready) {
        MiniApp_ApplyUserAgent(win.wv, win.app.mobileUA, win.app.url)
        win.wv.Navigate(win.app.url)
    }
    MiniApp_PushDashboardState()
}

MiniApp_ToggleAlwaysOnTop(win) {
    win.app.alwaysOnTop := !win.app.alwaysOnTop
    MiniApp_SaveData()
    MiniApp_ApplyPinState(win)
    MiniApp_PushHeaderState(win)
    MiniApp_PushDashboardState()
}

MiniApp_ApplyPinState(win) {
    hwnd := win.gui.Hwnd
    try {
        if (win.app.alwaysOnTop) {
            WinSetAlwaysOnTop(1, "ahk_id " . hwnd)
        } else {
            WinSetAlwaysOnTop(0, "ahk_id " . hwnd)
            DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", -2, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013) ; HWND_NOTOPMOST
        }
    }
}

; ========================================================
; SYSTEM TRAY RIÊNG CHO TỪNG MINI APP (Shell_NotifyIconW)
; ========================================================
MiniApp_EnsureTrayMsgGui() {
    global MiniApp_TrayMsgGui, MiniApp_WM_TRAY
    if (MiniApp_TrayMsgGui)
        return
    MiniApp_TrayMsgGui := Gui("-Caption +ToolWindow")
    OnMessage(MiniApp_WM_TRAY, MiniApp_OnTrayCallback)
}

MiniApp_TogglePinTray(id) {
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    app.pinTray := !app.pinTray
    MiniApp_SaveData()
    if (app.pinTray)
        MiniApp_AddTrayIcon(id)
    else
        MiniApp_RemoveTrayIcon(id)
    MiniApp_PushDashboardState()
}

MiniApp_RemoveAllAppTrayIcons() {
    global MiniApp_IdToTray
    trayIds := []
    for id, _ in MiniApp_IdToTray
        trayIds.Push(id)
    for id in trayIds
        MiniApp_RemoveTrayIcon(id)
}

MiniApp_SyncAllTrayIcons() {
    global MiniApp_List, MiniApp_Settings
    if (!MiniApp_Settings.enabled) {
        MiniApp_RemoveDashboardTrayIcon()
        MiniApp_RemoveAllAppTrayIcons()
        return
    }
    if (MiniApp_Settings.showDashTray)
        MiniApp_AddDashboardTrayIcon()
    else
        MiniApp_RemoveDashboardTrayIcon()
    for app in MiniApp_List {
        if (app.pinTray)
            MiniApp_AddTrayIcon(app.id)
    }
}

MiniApp_CreateDashboardTrayHIcon() {
    if (MiniApp_EnsureGdip()) {
        pBmp := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 16, "Int", 16, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &pBmp)
        if (pBmp) {
            pGfx := 0
            DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pBmp, "Ptr*", &pGfx)
            if (pGfx) {
                DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pGfx, "Int", 4)
                pBrush := 0
                DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF2563EB, "Ptr*", &pBrush)
                if (pBrush) {
                    ; Vẽ 4 ô lưới 2x2 biểu tượng Dashboard Mini Apps
                    DllCall("gdiplus\GdipFillRectangle", "Ptr", pGfx, "Ptr", pBrush, "Float", 1.5, "Float", 1.5, "Float", 5.5, "Float", 5.5)
                    DllCall("gdiplus\GdipFillRectangle", "Ptr", pGfx, "Ptr", pBrush, "Float", 9.0, "Float", 1.5, "Float", 5.5, "Float", 5.5)
                    DllCall("gdiplus\GdipFillRectangle", "Ptr", pGfx, "Ptr", pBrush, "Float", 1.5, "Float", 9.0, "Float", 5.5, "Float", 5.5)
                    DllCall("gdiplus\GdipFillRectangle", "Ptr", pGfx, "Ptr", pBrush, "Float", 9.0, "Float", 9.0, "Float", 5.5, "Float", 5.5)
                    DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBrush)
                }
                DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pGfx)
            }
            hIcon := 0
            DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", pBmp, "Ptr*", &hIcon)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
            if (hIcon)
                return hIcon
        }
    }
    icoPath := A_IsCompiled ? A_ScriptFullPath : (A_ScriptDir . "\image\logo.ico")
    if (FileExist(icoPath)) {
        hIcon := DllCall("LoadImageW", "Ptr", 0, "WStr", icoPath, "UInt", 1, "Int", 16, "Int", 16, "UInt", 0x0010, "Ptr")
        if (hIcon)
            return hIcon
    }
    return DllCall("LoadIconW", "Ptr", 0, "Ptr", 32512, "Ptr")
}

MiniApp_AddDashboardTrayIcon() {
    global MiniApp_TrayMsgGui, MiniApp_DASH_TRAY_UID, MiniApp_DashTrayAdded
    if (MiniApp_DashTrayAdded)
        return
    MiniApp_EnsureTrayMsgGui()
    hIcon := MiniApp_CreateDashboardTrayHIcon()
    nid := MiniApp_BuildNotifyIconData(MiniApp_TrayMsgGui.Hwnd, MiniApp_DASH_TRAY_UID, 0x07, hIcon, L("MA_TrayDashTip"))
    if (DllCall("shell32\Shell_NotifyIconW", "UInt", 0, "Ptr", nid.Ptr, "Int"))
        MiniApp_DashTrayAdded := true
    if (hIcon)
        try DllCall("DestroyIcon", "Ptr", hIcon)
}

MiniApp_RemoveDashboardTrayIcon() {
    global MiniApp_TrayMsgGui, MiniApp_DASH_TRAY_UID, MiniApp_DashTrayAdded
    if (!MiniApp_DashTrayAdded || !MiniApp_TrayMsgGui)
        return
    nid := MiniApp_BuildNotifyIconData(MiniApp_TrayMsgGui.Hwnd, MiniApp_DASH_TRAY_UID, 0)
    try DllCall("shell32\Shell_NotifyIconW", "UInt", 2, "Ptr", nid.Ptr, "Int")
    MiniApp_DashTrayAdded := false
}

MiniApp_SyncDashboardTrayTip() {
    global MiniApp_TrayMsgGui, MiniApp_DASH_TRAY_UID, MiniApp_DashTrayAdded
    if (!MiniApp_DashTrayAdded || !MiniApp_TrayMsgGui)
        return
    nid := MiniApp_BuildNotifyIconData(MiniApp_TrayMsgGui.Hwnd, MiniApp_DASH_TRAY_UID, 0x04, 0, L("MA_TrayDashTip"))
    try DllCall("shell32\Shell_NotifyIconW", "UInt", 1, "Ptr", nid.Ptr, "Int") ; NIM_MODIFY
}

MiniApp_OnLanguageChanged() {
    MiniApp_SyncDashboardTrayTip()
    MiniApp_PushDashboardState()
    MiniApp_PushMenuState()
}

MiniApp_OnThemeChanged() {
    global MiniApp_DashGui, MiniApp_DashWV, MiniApp_MenuGui, MiniApp_MenuWV, MiniApp_Windows
    isDark := MiniApp_IsDarkTheme()
    if (IsSet(MiniApp_DashGui) && MiniApp_DashGui) {
        MiniApp_DashGui.BackColor := isDark ? "181A20" : "F3F6FB"
        MiniApp_ApplyDwmStyling(MiniApp_DashGui.Hwnd, isDark)
        if (IsSet(MiniApp_DashWV) && MiniApp_DashWV)
            MiniApp_DashWV.SetBackgroundColor(isDark ? 0xFF181A20 : 0xFFF3F6FB)
    }
    if (IsSet(MiniApp_MenuGui) && MiniApp_MenuGui) {
        MiniApp_MenuGui.BackColor := isDark ? "222631" : "FFFFFF"
        MiniApp_ApplyDwmStyling(MiniApp_MenuGui.Hwnd, isDark)
        if (IsSet(MiniApp_MenuWV) && MiniApp_MenuWV)
            MiniApp_MenuWV.SetBackgroundColor(isDark ? 0xFF222631 : 0xFFFFFFFF)
    }
    if (IsSet(MiniApp_Windows) && IsObject(MiniApp_Windows)) {
        for _, win in MiniApp_Windows {
            if (IsObject(win.gui))
                MiniApp_ApplyDwmStyling(win.gui.Hwnd, isDark)
            if (IsObject(win.headerGui))
                win.headerGui.BackColor := isDark ? "1E222D" : "E3E9F4"
            MiniApp_InvalidateHeader(win)
        }
    }
    MiniApp_PushDashboardState()
    MiniApp_PushMenuState()
}

MiniApp_ShowDashTrayContextMenu() {
    global MiniApp_List, MiniApp_Windows, MiniApp_ActiveTrayMenu
    m := Menu()
    m.Add(L("MA_TrayOpenDash"), (*) => ShowMiniAppDashboard())
    if (MiniApp_List.Length > 0) {
        m.Add()
        for app in MiniApp_List {
            appId := app.id
            m.Add(app.name, ((id, *) => MiniApp_OpenOrFocusWindow(id)).Bind(appId))
        }
    }
    if (MiniApp_Windows.Count > 0) {
        m.Add()
        m.Add(L("MA_TrayCloseAll"), (*) => MiniApp_CloseAllWindows())
    }
    ; Giữ Menu ở biến toàn cục để không bị hủy trước khi WM_COMMAND được xử lý
    MiniApp_ActiveTrayMenu := m
    DllCall("SetForegroundWindow", "Ptr", A_ScriptHwnd)
    m.Show()
    PostMessage(0x0000, 0, 0, A_ScriptHwnd)
}

MiniApp_CloseAllWindows() {
    global MiniApp_Windows
    winIds := []
    for id, _ in MiniApp_Windows
        winIds.Push(id)
    for id in winIds
        MiniApp_CloseWindow(id)
}

MiniApp_CreateTrayHIcon(app) {
    favPath := MiniApp_GetCachedFaviconPath(app.url, app.id)
    if (favPath != "" && FileExist(favPath) && MiniApp_EnsureGdip()) {
        pBmp := MiniApp_LoadGdipBitmapFromFileNoLock(favPath)
        if (pBmp) {
            hIcon := 0
            DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", pBmp, "Ptr*", &hIcon)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pBmp)
            if (hIcon)
                return hIcon
        }
    }
    ; Fallback: lấy icon mặc định của app
    icoPath := A_IsCompiled ? A_ScriptFullPath : (A_ScriptDir . "\image\logo.ico")
    if (FileExist(icoPath)) {
        hIcon := DllCall("LoadImageW", "Ptr", 0, "WStr", icoPath, "UInt", 1, "Int", 16, "Int", 16, "UInt", 0x0010, "Ptr")
        if (hIcon)
            return hIcon
    }
    return DllCall("LoadIconW", "Ptr", 0, "Ptr", 32512, "Ptr") ; IDI_APPLICATION
}

MiniApp_BuildNotifyIconData(hwnd, uID, uFlags, hIcon := 0, tip := "") {
    global MiniApp_WM_TRAY
    cbSize := (A_PtrSize = 8) ? 976 : 956
    nid := Buffer(cbSize, 0)
    NumPut("UInt", cbSize, nid, 0)
    if (A_PtrSize = 8) {
        NumPut("Ptr", hwnd, nid, 8)
        NumPut("UInt", uID, nid, 16)
        NumPut("UInt", uFlags, nid, 20)
        NumPut("UInt", MiniApp_WM_TRAY, nid, 24)
        NumPut("Ptr", hIcon, nid, 32)
        if (tip != "")
            StrPut(SubStr(tip, 1, 127), nid.Ptr + 40, 128, "UTF-16")
    } else {
        NumPut("Ptr", hwnd, nid, 4)
        NumPut("UInt", uID, nid, 8)
        NumPut("UInt", uFlags, nid, 12)
        NumPut("UInt", MiniApp_WM_TRAY, nid, 16)
        NumPut("Ptr", hIcon, nid, 20)
        if (tip != "")
            StrPut(SubStr(tip, 1, 127), nid.Ptr + 24, 128, "UTF-16")
    }
    return nid
}

MiniApp_AddTrayIcon(id) {
    global MiniApp_TrayMap, MiniApp_IdToTray, MiniApp_NextTrayId, MiniApp_TrayMsgGui
    if (MiniApp_IdToTray.Has(id))
        return
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    MiniApp_EnsureTrayMsgGui()
    uID := MiniApp_NextTrayId++
    hIcon := MiniApp_CreateTrayHIcon(app)
    nid := MiniApp_BuildNotifyIconData(MiniApp_TrayMsgGui.Hwnd, uID, 0x07, hIcon, app.name . " (Mini App)") ; NIF_MESSAGE|NIF_ICON|NIF_TIP
    if (DllCall("shell32\Shell_NotifyIconW", "UInt", 0, "Ptr", nid.Ptr, "Int")) { ; NIM_ADD
        MiniApp_TrayMap[uID] := id
        MiniApp_IdToTray[id] := uID
    }
    if (hIcon)
        try DllCall("DestroyIcon", "Ptr", hIcon)
}

MiniApp_SyncTrayTip(id) {
    global MiniApp_IdToTray, MiniApp_TrayMsgGui
    if (!MiniApp_IdToTray.Has(id) || !MiniApp_TrayMsgGui)
        return
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    uID := MiniApp_IdToTray[id]
    nid := MiniApp_BuildNotifyIconData(MiniApp_TrayMsgGui.Hwnd, uID, 0x04, 0, app.name . " (Mini App)")
    try DllCall("shell32\Shell_NotifyIconW", "UInt", 1, "Ptr", nid.Ptr, "Int") ; NIM_MODIFY
}

MiniApp_SyncTrayIcon(id) {
    global MiniApp_IdToTray, MiniApp_TrayMsgGui
    if (!MiniApp_IdToTray.Has(id) || !MiniApp_TrayMsgGui)
        return
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    uID := MiniApp_IdToTray[id]
    hIcon := MiniApp_CreateTrayHIcon(app)
    nid := MiniApp_BuildNotifyIconData(MiniApp_TrayMsgGui.Hwnd, uID, 0x06, hIcon, app.name . " (Mini App)") ; NIF_ICON | NIF_TIP
    try DllCall("shell32\Shell_NotifyIconW", "UInt", 1, "Ptr", nid.Ptr, "Int") ; NIM_MODIFY
    if (hIcon)
        try DllCall("DestroyIcon", "Ptr", hIcon)
}

MiniApp_RemoveTrayIcon(id) {
    global MiniApp_TrayMap, MiniApp_IdToTray, MiniApp_TrayMsgGui
    if (!MiniApp_IdToTray.Has(id) || !MiniApp_TrayMsgGui)
        return
    uID := MiniApp_IdToTray[id]
    nid := MiniApp_BuildNotifyIconData(MiniApp_TrayMsgGui.Hwnd, uID, 0)
    try DllCall("shell32\Shell_NotifyIconW", "UInt", 2, "Ptr", nid.Ptr, "Int") ; NIM_DELETE
    MiniApp_TrayMap.Delete(uID)
    MiniApp_IdToTray.Delete(id)
}

MiniApp_OnTrayCallback(wParam, lParam, msg, hwnd) {
    global MiniApp_TrayMsgGui, MiniApp_TrayMap, MiniApp_DASH_TRAY_UID
    if (!MiniApp_TrayMsgGui || hwnd != MiniApp_TrayMsgGui.Hwnd)
        return
    uID := wParam & 0xFFFFFFFF
    eventId := lParam & 0xFFFF
    if (uID = MiniApp_DASH_TRAY_UID) {
        if (eventId = 0x0202) { ; WM_LBUTTONUP
            SetTimer(() => ToggleMiniAppDashboard(), -10)
            return 0
        } else if (eventId = 0x0205) { ; WM_RBUTTONUP
            DllCall("SetForegroundWindow", "Ptr", A_ScriptHwnd)
            SetTimer(() => MiniApp_ShowDashTrayContextMenu(), -10)
            return 0
        }
        return
    }
    if (!MiniApp_TrayMap.Has(uID))
        return
    id := MiniApp_TrayMap[uID]
    if (eventId = 0x0202) { ; WM_LBUTTONUP
        SetTimer(() => MiniApp_ToggleWindow(id), -10)
        return 0
    } else if (eventId = 0x0205) { ; WM_RBUTTONUP
        DllCall("SetForegroundWindow", "Ptr", A_ScriptHwnd)
        SetTimer(((appId, *) => MiniApp_ShowTrayContextMenu(appId)).Bind(id), -10)
        return 0
    }
}

MiniApp_ShowTrayContextMenu(id) {
    global MiniApp_Windows, MiniApp_ActiveTrayMenu
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    isOpen := (MiniApp_Windows.Has(id) && DllCall("IsWindowVisible", "Ptr", MiniApp_Windows[id].gui.Hwnd))
    m := Menu()
    if (isOpen)
        m.Add(L("MA_MenuHide"), ((appId, *) => MiniApp_HideWindow(appId)).Bind(id))
    else
        m.Add(L("MA_MenuOpen"), ((appId, *) => MiniApp_OpenOrFocusWindow(appId)).Bind(id))
    if (MiniApp_Windows.Has(id))
        m.Add(L("MA_MenuReload"), ((appId, *) => (MiniApp_Windows.Has(appId) && IsObject(MiniApp_Windows[appId].wv) ? MiniApp_Windows[appId].wv.ExecuteScript("location.reload()") : 0)).Bind(id))
    m.Add()
    m.Add(L("MA_MenuUnpinTray"), ((appId, *) => MiniApp_TogglePinTray(appId)).Bind(id))
    if (MiniApp_Windows.Has(id))
        m.Add(L("MA_MenuClose"), ((appId, *) => MiniApp_CloseWindow(appId)).Bind(id))
    ; Giữ Menu ở biến toàn cục để không bị hủy trước khi WM_COMMAND được xử lý
    MiniApp_ActiveTrayMenu := m
    DllCall("SetForegroundWindow", "Ptr", A_ScriptHwnd)
    m.Show()
    PostMessage(0x0000, 0, 0, A_ScriptHwnd)
}

MiniApp_OnExit(exitReason, exitCode) {
    global MiniApp_IdToTray, MiniApp_Windows
    MiniApp_RemoveDashboardTrayIcon()
    ids := []
    for id, _ in MiniApp_IdToTray
        ids.Push(id)
    for id in ids
        MiniApp_RemoveTrayIcon(id)

    winIds := []
    for id, _ in MiniApp_Windows
        winIds.Push(id)
    for id in winIds
        MiniApp_CloseWindow(id)
}

; ========================================================
; DASHBOARD POPOUT (GÓC PHẢI DƯỚI MÀN HÌNH)
; ========================================================
ToggleMiniAppDashboard() {
    global MiniApp_DashVisible, MiniApp_DashLastHideTick, MiniApp_Settings
    InitMiniApp()
    if (!MiniApp_Settings.enabled)
        return
    if (MiniApp_DashVisible)
        MiniApp_HideDashboard()
    else if (!IsSet(MiniApp_DashLastHideTick) || (A_TickCount - MiniApp_DashLastHideTick) > 300)
        ShowMiniAppDashboard()
}

ShowMiniAppDashboard() {
    global MiniApp_DashGui, MiniApp_DashWV, MiniApp_DashReady, MiniApp_DashVisible, MiniApp_Settings
    InitMiniApp()
    if (!MiniApp_Settings.enabled)
        return

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    dpi := MiniApp_GetDpiScale(MiniApp_DashGui ? MiniApp_DashGui.Hwnd : 0)
    w := 360
    h := 500
    physW := Round(w * dpi)
    physH := Round(h * dpi)
    x := waR - physW - Round(24 * dpi)
    y := waB - physH - Round(16 * dpi)

    isDark := MiniApp_IsDarkTheme()
    if (!MiniApp_DashGui) {
        g := Gui("-Caption +ToolWindow +AlwaysOnTop", "GestureMouse Mini Apps")
        g.BackColor := isDark ? "181A20" : "F3F6FB"
        g.MarginX := 0
        g.MarginY := 0
        g.Show("x" . x . " y" . y . " w" . w . " h" . h)
        MiniApp_ApplyDwmStyling(g.Hwnd, isDark)
        MiniApp_DashGui := g
        MiniApp_DashVisible := true

        wv := WebView2Host(g, "", MiniApp_OnDashReady, isDark ? 0xFF181A20 : 0xFFF3F6FB, false)
        wv.OnMessage := MiniApp_OnDashMessage
        MiniApp_DashWV := wv
        return
    }

    MiniApp_DashVisible := true
    MiniApp_DashGui.BackColor := isDark ? "181A20" : "F3F6FB"
    MiniApp_DashGui.Show("x" . x . " y" . y . " w" . w . " h" . h)
    if (MiniApp_DashWV)
        MiniApp_DashWV.SetBackgroundColor(isDark ? 0xFF181A20 : 0xFFF3F6FB)
    MiniApp_ApplyDwmStyling(MiniApp_DashGui.Hwnd, isDark)
    if (MiniApp_DashWV)
        MiniApp_DashWV.SetVisible(true)
    MiniApp_PushDashboardState()
    try WinActivate("ahk_id " . MiniApp_DashGui.Hwnd)
    if (MiniApp_DashWV)
        MiniApp_DashWV.Focus()
}

MiniApp_HideDashboard() {
    global MiniApp_DashGui, MiniApp_DashWV, MiniApp_DashVisible, MiniApp_DashReady, MiniApp_DashLastHideTick
    MiniApp_DashVisible := false
    MiniApp_DashLastHideTick := A_TickCount
    if (MiniApp_DashWV && MiniApp_DashReady)
        try MiniApp_DashWV.PostWebMessageAsJson('{"type":"dashHidden"}')
    if (MiniApp_DashWV)
        MiniApp_DashWV.SetVisible(false)
    if (MiniApp_DashGui)
        MiniApp_DashGui.Hide()
}

MiniApp_OnDashReady(wv) {
    global MiniApp_DashReady
    MiniApp_DashReady := true
    uiDir := A_ScriptDir . "\ui"
    wv.SetVirtualHostNameToFolderMapping("miniapp-fav.gm.local", MiniApp_GetFaviconDir(), 1)
    if (wv.SetVirtualHostNameToFolderMapping("miniapp.gm.local", uiDir, 1)) {
        wv.Navigate("https://miniapp.gm.local/miniapp-dashboard.html")
    } else {
        htmlPath := uiDir . "\miniapp-dashboard.html"
        if (FileExist(htmlPath))
            wv.Navigate("file:///" . StrReplace(htmlPath, "\", "/"))
    }
}

MiniApp_BuildDashboardStateJson() {
    global MiniApp_List, MiniApp_Windows, CurrentLang, MiniApp_Settings
    arr := "["
    for idx, app in MiniApp_List {
        if (idx > 1)
            arr .= ","
        isCreated := MiniApp_Windows.Has(app.id)
        isVisible := isCreated && DllCall("IsWindowVisible", "Ptr", MiniApp_Windows[app.id].gui.Hwnd)
        arr .= '{"id":"' . EscapeJsonStr(app.id) . '"'
            . ',"name":"' . EscapeJsonStr(app.name) . '"'
            . ',"url":"' . EscapeJsonStr(app.url) . '"'
            . ',"host":"' . EscapeJsonStr(MiniApp_ExtractHost(app.url)) . '"'
            . ',"favicon":"' . EscapeJsonStr(MiniApp_GetFaviconDashboardSrc(app)) . '"'
            . ',"mobileUA":' . (app.mobileUA ? "true" : "false")
            . ',"pinTray":' . (app.pinTray ? "true" : "false")
            . ',"alwaysOnTop":' . (app.alwaysOnTop ? "true" : "false")
            . ',"lastOpened":"' . EscapeJsonStr(app.HasOwnProp("lastOpened") ? app.lastOpened : "") . '"'
            . ',"isOpen":' . (isVisible ? "true" : "false") . "}"
    }
    arr .= "]"
    settJson := '{"enabled":' . (MiniApp_Settings.enabled ? "true" : "false")
        . ',"autoPinTray":' . (MiniApp_Settings.autoPinTray ? "true" : "false")
        . ',"defaultMobileUA":' . (MiniApp_Settings.defaultMobileUA ? "true" : "false")
        . ',"autoHideHeader":' . (MiniApp_Settings.autoHideHeader ? "true" : "false")
        . ',"showHeaderOnOpen":' . (MiniApp_Settings.showHeaderOnOpen ? "true" : "false")
        . ',"blockPopups":' . (MiniApp_Settings.blockPopups ? "true" : "false")
        . ',"blockAds":' . (MiniApp_Settings.blockAds ? "true" : "false")
        . ',"autoSuspend":' . (MiniApp_Settings.autoSuspend ? "true" : "false")
        . ',"closeOnX":' . (MiniApp_Settings.closeOnX ? "true" : "false")
        . ',"showDashTray":' . (MiniApp_Settings.showDashTray ? "true" : "false") . "}"
    return '{"type":"state","theme":"' . (MiniApp_IsDarkTheme() ? "dark" : "light") . '","lang":"' . EscapeJsonStr(CurrentLang) . '","apps":' . arr . ',"settings":' . settJson . ',"strings":' . GetLangJson() . '}'
}

MiniApp_PushDashboardState() {
    global MiniApp_DashWV, MiniApp_DashReady
    if (!MiniApp_DashWV || !MiniApp_DashReady)
        return
    try MiniApp_DashWV.PostWebMessageAsJson(MiniApp_BuildDashboardStateJson())
}

MiniApp_OnDashMessage(jsonStr) {
    global MiniApp_DashSuppressBlur
    action := JsonGetStr(jsonStr, "action")
    switch action {
        case "ready":
            MiniApp_PushDashboardState()
        case "hide":
            MiniApp_HideDashboard()
        case "open":
            id := JsonGetStr(jsonStr, "id")
            if (id != "") {
                MiniApp_HideDashboard()
                SetTimer(() => MiniApp_OpenOrFocusWindow(id), -20)
            }
        case "save":
            id := JsonGetStr(jsonStr, "id")
            name := JsonGetStr(jsonStr, "name")
            url := JsonGetStr(jsonStr, "url")
            mobileUA := JsonGetBool(jsonStr, "mobileUA")
            app := MiniApp_AddOrUpdate(id, name, url, mobileUA)
            if (id = "" && IsObject(app)) {
                ; Mở luôn nếu vừa thêm mới và người dùng chọn mở
                if (JsonGetBool(jsonStr, "openAfter")) {
                    MiniApp_HideDashboard()
                    SetTimer(() => MiniApp_OpenWindow(app.id), -20)
                }
            }
        case "delete":
            id := JsonGetStr(jsonStr, "id")
            if (id != "")
                MiniApp_Delete(id)
        case "toggleTray":
            id := JsonGetStr(jsonStr, "id")
            if (id != "")
                MiniApp_TogglePinTray(id)
        case "saveSettings":
            if (RegExMatch(jsonStr, '"enabled"\s*:'))
                MiniApp_Settings.enabled := JsonGetBool(jsonStr, "enabled")
            if (RegExMatch(jsonStr, '"autoPinTray"\s*:'))
                MiniApp_Settings.autoPinTray := JsonGetBool(jsonStr, "autoPinTray")
            if (RegExMatch(jsonStr, '"defaultMobileUA"\s*:'))
                MiniApp_Settings.defaultMobileUA := JsonGetBool(jsonStr, "defaultMobileUA")
            if (RegExMatch(jsonStr, '"autoHideHeader"\s*:'))
                MiniApp_Settings.autoHideHeader := JsonGetBool(jsonStr, "autoHideHeader")
            if (RegExMatch(jsonStr, '"showHeaderOnOpen"\s*:'))
                MiniApp_Settings.showHeaderOnOpen := JsonGetBool(jsonStr, "showHeaderOnOpen")
            if (RegExMatch(jsonStr, '"blockPopups"\s*:'))
                MiniApp_Settings.blockPopups := JsonGetBool(jsonStr, "blockPopups")
            if (RegExMatch(jsonStr, '"blockAds"\s*:'))
                MiniApp_Settings.blockAds := JsonGetBool(jsonStr, "blockAds")
            if (RegExMatch(jsonStr, '"autoSuspend"\s*:'))
                MiniApp_Settings.autoSuspend := JsonGetBool(jsonStr, "autoSuspend")
            if (RegExMatch(jsonStr, '"closeOnX"\s*:'))
                MiniApp_Settings.closeOnX := JsonGetBool(jsonStr, "closeOnX")
            if (RegExMatch(jsonStr, '"showDashTray"\s*:'))
                MiniApp_Settings.showDashTray := JsonGetBool(jsonStr, "showDashTray")
            MiniApp_ApplySettingsToWindows()
            MiniApp_PushDashboardState()
            if (IsSet(SyncSettingsWebViewState))
                SyncSettingsWebViewState()
        case "suppressBlur":
            MiniApp_DashSuppressBlur := JsonGetBool(jsonStr, "value")
    }
}

MiniApp_OnHotkeyEsc() {
    global MiniApp_HwndToId, MiniApp_Windows
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (MiniApp_HwndToId.Has(fg)) {
        id := MiniApp_HwndToId[fg]
        if (MiniApp_Windows.Has(id)) {
            win := MiniApp_Windows[id]
            if (win.isFullscreen)
                MiniApp_ToggleFullscreen(win)
            else
                MiniApp_HideWindow(id)
        }
        return
    }
    for _, win in MiniApp_Windows {
        if (IsObject(win.headerGui) && win.headerGui.Hwnd = fg) {
            if (win.isFullscreen)
                MiniApp_ToggleFullscreen(win)
            else
                MiniApp_HideWindow(win.id)
            return
        }
    }
}

MiniApp_GetActiveWindow() {
    global MiniApp_HwndToId, MiniApp_Windows
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (MiniApp_HwndToId.Has(fg)) {
        id := MiniApp_HwndToId[fg]
        return MiniApp_Windows.Has(id) ? MiniApp_Windows[id] : ""
    }
    for _, win in MiniApp_Windows {
        if (IsObject(win.headerGui) && win.headerGui.Hwnd = fg)
            return win
    }
    return ""
}

MiniApp_OnHotkeyZoom(delta) {
    win := MiniApp_GetActiveWindow()
    if (!IsObject(win))
        return
    if (delta = 0)
        MiniApp_SetZoom(win, 0.0)
    else
        MiniApp_AdjustZoom(win, delta)
}

MiniApp_ApplySettingsToWindows() {
    global MiniApp_Settings, MiniApp_Windows
    MiniApp_SaveSettings()
    if (!MiniApp_Settings.enabled) {
        MiniApp_CloseAllWindows()
        MiniApp_HideDashboard()
        MiniApp_HideHeaderMenu()
        MiniApp_SyncAllTrayIcons()
        ApplyMiniAppDashHotkey()
        return
    }
    MiniApp_SyncAllTrayIcons()
    ApplyMiniAppDashHotkey()
    for _, win in MiniApp_Windows {
        if (IsObject(win.wv)) {
            win.wv.BlockPopups := MiniApp_Settings.blockPopups
            win.wv.SetBlockAds(MiniApp_Settings.blockAds)
        }
        if (!MiniApp_Settings.autoHideHeader)
            MiniApp_ShowHeaderBar(win)
    }
}

ApplyMiniAppDashHotkey() {
    global MiniAppDashHotkey, MiniAppDashRegHk, AllHotkeysEnabled, MiniApp_Settings
    if (MiniAppDashRegHk != "") {
        try Hotkey(MiniAppDashRegHk, "Off")
        MiniAppDashRegHk := ""
    }
    if (!AllHotkeysEnabled || !MiniApp_Settings.enabled || MiniAppDashHotkey = "")
        return
    try {
        Hotkey(MiniAppDashHotkey, (*) => ToggleMiniAppDashboard(), "On")
        MiniAppDashRegHk := MiniAppDashHotkey
    }
}

SaveMiniAppDashHotkey(newHk) {
    global MiniAppDashHotkey
    MiniAppDashHotkey := newHk
    try RegWrite(MiniAppDashHotkey, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "MiniAppDashHotkey")
    ApplyMiniAppDashHotkey()
}

MiniApp_OnHotkeyPreset(sz) {
    win := MiniApp_GetActiveWindow()
    if (!IsObject(win))
        return
    if (sz = "small")
        MiniApp_ApplySizePreset(win, 320, 580)
    else if (sz = "medium")
        MiniApp_ApplySizePreset(win, 390, 700)
    else if (sz = "large")
        MiniApp_ApplySizePreset(win, 450, 800)
}

#HotIf MiniApp_IsActiveWindow()
F11::MiniApp_OnHotkeyF11()
Esc::MiniApp_OnHotkeyEsc()
^1::MiniApp_OnHotkeyPreset("small")
^2::MiniApp_OnHotkeyPreset("medium")
^3::MiniApp_OnHotkeyPreset("large")
^=::MiniApp_OnHotkeyZoom(0.1)
^+::MiniApp_OnHotkeyZoom(0.1)
^NumpadAdd::MiniApp_OnHotkeyZoom(0.1)
^-::MiniApp_OnHotkeyZoom(-0.1)
^NumpadSub::MiniApp_OnHotkeyZoom(-0.1)
^0::MiniApp_OnHotkeyZoom(0)
^Numpad0::MiniApp_OnHotkeyZoom(0)
#HotIf
