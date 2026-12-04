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
global MiniApp_DashGui := 0
global MiniApp_DashWV := 0
global MiniApp_DashReady := false
global MiniApp_DashVisible := false
global MiniApp_DashSuppressBlur := false
global MiniApp_Initialized := false
global MiniApp_HooksInstalled := false
global MiniApp_MobileUA := "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36"
global MiniApp_WM_TRAY := 0x8101

InitMiniApp() {
    global MiniApp_Initialized, MiniApp_HooksInstalled
    if (MiniApp_Initialized)
        return
    MiniApp_Initialized := true
    MiniApp_LoadData()
    if (!MiniApp_HooksInstalled) {
        MiniApp_HooksInstalled := true
        OnMessage(0x0083, MiniApp_OnNcCalcSize)        ; WM_NCCALCSIZE
        OnMessage(0x0084, MiniApp_OnNcHitTest)         ; WM_NCHITTEST
        OnMessage(0x0046, MiniApp_OnWindowPosChanging) ; WM_WINDOWPOSCHANGING
        OnMessage(0x0006, MiniApp_OnActivate)          ; WM_ACTIVATE
        OnExit(MiniApp_OnExit)
    }
    MiniApp_SyncAllTrayIcons()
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
    return "https://www.google.com/s2/favicons?domain=" . host . "&sz=64"
}

MiniApp_GetCachedFaviconPath(url) {
    host := MiniApp_ExtractHost(url)
    if (host = "")
        return ""
    return MiniApp_GetFaviconDir() . "\" . MiniApp_SanitizeFileName(host) . ".png"
}

MiniApp_EnsureFaviconAsync(url, onDone := "") {
    cachePath := MiniApp_GetCachedFaviconPath(url)
    if (cachePath = "")
        return
    if (FileExist(cachePath)) {
        if (onDone)
            (onDone)(cachePath)
        return
    }
    favUrl := MiniApp_GetFaviconUrl(url)
    if (favUrl = "")
        return
    ; Tải nhẹ qua PowerShell ẩn để không chặn luồng UI chính
    q := Chr(39)
    psCmd := 'powershell.exe -NoProfile -WindowStyle Hidden -Command "try { Invoke-WebRequest -Uri ' . q . StrReplace(favUrl, q, q . q) . q . ' -OutFile ' . q . StrReplace(cachePath, q, q . q) . q . ' -TimeoutSec 5 } catch {}"'
    try Run(psCmd, , "Hide")
    if (onDone) {
        SetTimer(() => (FileExist(cachePath) ? (onDone)(cachePath) : 0), -1800)
    }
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
        item := {
            id: id,
            name: name,
            url: url,
            width: Max(280, JsonGetInt(objStr, "width", 390)),
            height: Max(360, JsonGetInt(objStr, "height", 844)),
            x: JsonGetInt(objStr, "x", -1),
            y: JsonGetInt(objStr, "y", -1),
            mobileUA: RegExMatch(objStr, '"mobileUA"\s*:') ? JsonGetBool(objStr, "mobileUA") : true,
            alwaysOnTop: JsonGetBool(objStr, "alwaysOnTop"),
            pinDesktop: JsonGetBool(objStr, "pinDesktop"),
            pinTray: JsonGetBool(objStr, "pinTray")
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
            . ',"url":"' . EscapeJsonStr(app.url) . '"'
            . ',"width":' . Integer(app.width)
            . ',"height":' . Integer(app.height)
            . ',"x":' . Integer(app.x)
            . ',"y":' . Integer(app.y)
            . ',"mobileUA":' . (app.mobileUA ? "true" : "false")
            . ',"alwaysOnTop":' . (app.alwaysOnTop ? "true" : "false")
            . ',"pinDesktop":' . (app.pinDesktop ? "true" : "false")
            . ',"pinTray":' . (app.pinTray ? "true" : "false") . "}"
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
    if (cleanName = "")
        cleanName := MiniApp_ExtractHost(normUrl)

    if (id != "") {
        app := MiniApp_FindById(id)
        if (IsObject(app)) {
            urlChanged := (app.url != normUrl)
            uaChanged := (app.mobileUA != mobileUA)
            app.name := cleanName
            app.url := normUrl
            app.mobileUA := mobileUA
            MiniApp_SaveData()
            MiniApp_EnsureFaviconAsync(normUrl)
            if (MiniApp_Windows.Has(id)) {
                win := MiniApp_Windows[id]
                MiniApp_UpdateHeaderTitle(win)
                if (IsObject(win.wv) && win.wv._ready) {
                    if (uaChanged)
                        MiniApp_ApplyUserAgent(win.wv, app.mobileUA)
                    if (urlChanged || uaChanged)
                        win.wv.Navigate(app.url)
                }
            }
            MiniApp_SyncTrayTip(id)
            MiniApp_PushDashboardState()
            return app
        }
    }

    static seq := 0
    seq += 1
    newId := "ma_" . A_TickCount . "_" . seq
    app := {
        id: newId,
        name: cleanName,
        url: normUrl,
        width: 390,
        height: 844,
        x: -1,
        y: -1,
        mobileUA: mobileUA,
        alwaysOnTop: false,
        pinDesktop: false,
        pinTray: false
    }
    MiniApp_List.Push(app)
    MiniApp_SaveData()
    MiniApp_EnsureFaviconAsync(normUrl)
    MiniApp_PushDashboardState()
    return app
}

MiniApp_Delete(id) {
    global MiniApp_List
    MiniApp_CloseWindow(id)
    MiniApp_RemoveTrayIcon(id)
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
MiniApp_ApplyRoundedCorners(hwnd, cornerPref := 2) {
    ; DWMWA_WINDOW_CORNER_PREFERENCE = 33, DWMWCP_ROUND = 2
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "UInt", 33, "Int*", cornerPref, "UInt", 4)
}

MiniApp_OnNcCalcSize(wParam, lParam, msg, hwnd) {
    global MiniApp_HwndToId
    if (MiniApp_HwndToId.Has(hwnd) && wParam != 0)
        return 0
}

MiniApp_OnNcHitTest(wParam, lParam, msg, hwnd) {
    global MiniApp_HwndToId
    if (!MiniApp_HwndToId.Has(hwnd))
        return
    x := (lParam << 48) >> 48
    y := (lParam << 32) >> 48
    rc := Buffer(16, 0)
    if (!DllCall("GetWindowRect", "Ptr", hwnd, "Ptr", rc.Ptr))
        return
    left := NumGet(rc, 0, "Int"), top := NumGet(rc, 4, "Int")
    right := NumGet(rc, 8, "Int"), bottom := NumGet(rc, 12, "Int")
    grip := 7
    onLeft := (x >= left && x < left + grip)
    onRight := (x <= right && x > right - grip)
    onTop := (y >= top && y < top + grip)
    onBottom := (y <= bottom && y > bottom - grip)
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

MiniApp_OnWindowPosChanging(wParam, lParam, msg, hwnd) {
    global MiniApp_HwndToId, MiniApp_Windows
    if (!MiniApp_HwndToId.Has(hwnd))
        return
    id := MiniApp_HwndToId[hwnd]
    if (!MiniApp_Windows.Has(id))
        return
    win := MiniApp_Windows[id]
    if (win.app.pinDesktop) {
        ; Giữ cửa sổ ở lớp đáy (HWND_BOTTOM = 1)
        NumPut("Ptr", 1, lParam, A_PtrSize)
    }
}

MiniApp_OnActivate(wParam, lParam, msg, hwnd) {
    global MiniApp_DashGui, MiniApp_DashVisible, MiniApp_DashSuppressBlur
    if (MiniApp_DashGui && hwnd = MiniApp_DashGui.Hwnd) {
        state := wParam & 0xFFFF
        if (state = 0 && MiniApp_DashVisible && !MiniApp_DashSuppressBlur) {
            SetTimer(() => MiniApp_CheckDashBlurHide(), -60)
        }
    }
}

MiniApp_CheckDashBlurHide() {
    global MiniApp_DashGui, MiniApp_DashVisible, MiniApp_DashSuppressBlur
    if (!MiniApp_DashVisible || MiniApp_DashSuppressBlur || !MiniApp_DashGui)
        return
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg = MiniApp_DashGui.Hwnd)
        return
    MiniApp_HideDashboard()
}

; ========================================================
; CỬA SỔ MINI APP (PHONE VIEWPORT + AUTO-HIDE HEADER)
; ========================================================
MiniApp_ApplyUserAgent(wv, isMobile) {
    global MiniApp_MobileUA
    if (!IsObject(wv) || !wv.Core)
        return
    if (isMobile) {
        wv.SetUserAgent(MiniApp_MobileUA)
    } else {
        wv.SetUserAgent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36")
    }
}

MiniApp_ToggleWindow(id) {
    global MiniApp_Windows
    InitMiniApp()
    if (MiniApp_Windows.Has(id)) {
        win := MiniApp_Windows[id]
        if (DllCall("IsWindowVisible", "Ptr", win.gui.Hwnd)) {
            MiniApp_HideWindow(id)
        } else {
            MiniApp_ShowWindow(id)
        }
        return
    }
    MiniApp_OpenWindow(id)
}

MiniApp_OpenWindow(id) {
    global MiniApp_List, MiniApp_Windows, MiniApp_HwndToId
    InitMiniApp()
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    if (MiniApp_Windows.Has(id)) {
        MiniApp_ShowWindow(id)
        return
    }

    ; Tính vị trí mặc định nếu chưa lưu
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    w := Max(280, Integer(app.width))
    h := Max(360, Integer(app.height))
    if (app.x >= waL - 100 && app.x <= waR - 80 && app.y >= waT - 40 && app.y <= waB - 80) {
        x := Integer(app.x)
        y := Integer(app.y)
    } else {
        offset := (MiniApp_Windows.Count * 28)
        x := Max(waL + 16, waR - w - 36 - offset)
        y := Max(waT + 16, waT + Round((waB - waT - h) / 2) + offset)
    }

    g := Gui("+Resize -Caption +MinSize280x360", app.name)
    g.BackColor := "18181B"
    g.MarginX := 0
    g.MarginY := 0

    win := {
        id: id,
        app: app,
        gui: g,
        wv: "",
        headerGui: "",
        iconCtrl: "",
        titleCtrl: "",
        moreBtn: "",
        headerVisible: false,
        menuOpen: false,
        leaveTicks: 0,
        saveTimerFn: "",
        hoverTimerFn: ""
    }

    MiniApp_Windows[id] := win
    MiniApp_HwndToId[g.Hwnd] := id

    g.OnEvent("Size", (guiObj, minMax, nw, nh) => MiniApp_OnWindowSize(win, minMax, nw, nh))
    g.OnEvent("Close", (*) => MiniApp_CloseWindow(id))

    ; Tạo thanh tiêu đề overlay (ẩn mặc định, hiện khi rê chuột vào vùng header)
    MiniApp_CreateHeaderBar(win)

    g.Show("x" . x . " y" . y . " w" . w . " h" . h)
    MiniApp_ApplyRoundedCorners(g.Hwnd, 2)
    MiniApp_ApplyPinState(win)

    ; Khởi tạo WebView2 với allowBrowserFeatures = true và padding = 4px cho viền resize
    wv := WebView2Host(g, "", (host) => MiniApp_OnWebViewReady(win, host), 0xFF18181B, true)
    wv.Padding := 4
    win.wv := wv

    hoverFn := (*) => MiniApp_PollHeaderHover(win)
    win.hoverTimerFn := hoverFn
    SetTimer(hoverFn, 90)

    MiniApp_EnsureFaviconAsync(app.url, (favPath) => MiniApp_TryUpdateHeaderIcon(win, favPath))
    MiniApp_PushDashboardState()
}

MiniApp_OnWebViewReady(win, host) {
    MiniApp_ApplyUserAgent(host, win.app.mobileUA)
    host.Navigate(win.app.url)
    host.Resize()
}

MiniApp_ShowWindow(id) {
    global MiniApp_Windows
    if (!MiniApp_Windows.Has(id)) {
        MiniApp_OpenWindow(id)
        return
    }
    win := MiniApp_Windows[id]
    win.gui.Show()
    MiniApp_ApplyPinState(win)
    MiniApp_PushDashboardState()
}

MiniApp_HideWindow(id) {
    global MiniApp_Windows
    if (!MiniApp_Windows.Has(id))
        return
    win := MiniApp_Windows[id]
    MiniApp_SaveWindowBounds(win)
    MiniApp_HideHeaderBar(win)
    win.gui.Hide()
    MiniApp_PushDashboardState()
}

MiniApp_CloseWindow(id) {
    global MiniApp_Windows, MiniApp_HwndToId
    if (!MiniApp_Windows.Has(id))
        return
    win := MiniApp_Windows[id]
    MiniApp_SaveWindowBounds(win)
    if (win.hoverTimerFn)
        try SetTimer(win.hoverTimerFn, 0)
    if (win.saveTimerFn)
        try SetTimer(win.saveTimerFn, 0)
    if (IsObject(win.headerGui))
        try win.headerGui.Destroy()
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
    if (!win.saveTimerFn)
        win.saveTimerFn := (*) => MiniApp_SaveWindowBounds(win)
    SetTimer(win.saveTimerFn, -350)
}

MiniApp_SaveWindowBounds(win) {
    try {
        win.gui.GetPos(&x, &y, &w, &h)
        if (w >= 280 && h >= 360) {
            win.app.x := x
            win.app.y := y
            win.app.width := w
            win.app.height := h
            MiniApp_SaveData()
        }
    }
}

; ========================================================
; THANH TIÊU ĐỀ NHỎ GỌN (ẨN MẶC ĐỊNH, HIỆN KHI HOVER HEADER)
; ========================================================
MiniApp_CreateHeaderBar(win) {
    hg := Gui("-Caption +ToolWindow +Owner" . win.gui.Hwnd)
    hg.BackColor := "202024"
    hg.MarginX := 0
    hg.MarginY := 0
    hg.SetFont("s9 cF4F4F5", "Segoe UI")

    favPath := MiniApp_GetCachedFaviconPath(win.app.url)
    if (favPath != "" && FileExist(favPath)) {
        iconCtrl := hg.AddPicture("x10 y9 w16 h16 BackgroundTrans", favPath)
    } else {
        iconCtrl := hg.AddText("x10 y8 w16 h18 Center BackgroundTrans cA1A1AA", "●")
    }
    titleCtrl := hg.AddText("x32 y8 w200 h18 +0x8000 BackgroundTrans cF4F4F5", win.app.name) ; SS_ENDELLIPSIS = 0x8000
    moreBtn := hg.AddText("x240 y5 w28 h24 Center +0x200 BackgroundTrans cE4E4E7", "⋯")
    moreBtn.SetFont("s12 Bold", "Segoe UI")

    iconCtrl.OnEvent("Click", (*) => MiniApp_StartDragWindow(win))
    titleCtrl.OnEvent("Click", (*) => MiniApp_StartDragWindow(win))
    moreBtn.OnEvent("Click", (*) => MiniApp_ShowHeaderMenu(win))

    win.headerGui := hg
    win.iconCtrl := iconCtrl
    win.titleCtrl := titleCtrl
    win.moreBtn := moreBtn
}

MiniApp_TryUpdateHeaderIcon(win, favPath) {
    if (!IsObject(win.headerGui) || !FileExist(favPath))
        return
    try {
        if (win.iconCtrl is Gui.Pic) {
            win.iconCtrl.Value := favPath
        } else {
            win.iconCtrl.Visible := false
            newPic := win.headerGui.AddPicture("x10 y9 w16 h16 BackgroundTrans", favPath)
            newPic.OnEvent("Click", (*) => MiniApp_StartDragWindow(win))
            win.iconCtrl := newPic
        }
    }
}

MiniApp_UpdateHeaderTitle(win) {
    if (IsObject(win.titleCtrl)) {
        try win.titleCtrl.Text := win.app.name
    }
    try win.gui.Title := win.app.name
}

MiniApp_StartDragWindow(win) {
    try {
        PostMessage(0x00A1, 2, 0, , "ahk_id " . win.gui.Hwnd) ; WM_NCLBUTTONDOWN HTCAPTION
        SetTimer(() => MiniApp_SyncHeaderPosition(win), -30)
    }
}

MiniApp_SyncHeaderPosition(win) {
    if (!IsObject(win.headerGui) || !win.headerVisible)
        return
    try {
        win.gui.GetPos(&wx, &wy, &ww, &wh)
        hw := Max(120, ww - 8)
        win.headerGui.Show("NoActivate x" . (wx + 4) . " y" . (wy + 4) . " w" . hw . " h34")
        win.titleCtrl.Move(32, 8, Max(60, hw - 70), 18)
        win.moreBtn.Move(hw - 34, 5, 28, 24)
        MiniApp_ApplyRoundedCorners(win.headerGui.Hwnd, 3) ; DWMWCP_ROUNDSMALL = 3
    }
}

MiniApp_ShowHeaderBar(win) {
    if (win.headerVisible) {
        MiniApp_SyncHeaderPosition(win)
        return
    }
    win.headerVisible := true
    MiniApp_SyncHeaderPosition(win)
}

MiniApp_HideHeaderBar(win) {
    if (!win.headerVisible)
        return
    win.headerVisible := false
    try win.headerGui.Hide()
}

MiniApp_PollHeaderHover(win) {
    if (!IsObject(win.gui) || !DllCall("IsWindowVisible", "Ptr", win.gui.Hwnd)) {
        MiniApp_HideHeaderBar(win)
        return
    }
    if (win.menuOpen)
        return

    MouseGetPos(&mx, &my)
    win.gui.GetPos(&wx, &wy, &ww, &wh)

    ; Nếu đang kéo cửa sổ thì đồng bộ vị trí header
    if (win.headerVisible && GetKeyState("LButton", "P")) {
        MiniApp_SyncHeaderPosition(win)
    }

    inHeaderZone := (mx >= wx + 4 && mx <= wx + ww - 4 && my >= wy && my <= wy + 38)
    if (inHeaderZone) {
        win.leaveTicks := 0
        MiniApp_ShowHeaderBar(win)
    } else if (win.headerVisible) {
        win.leaveTicks += 1
        if (win.leaveTicks >= 4) { ; ~360ms sau khi rời chuột
            win.leaveTicks := 0
            MiniApp_HideHeaderBar(win)
        }
    }
}

MiniApp_ShowHeaderMenu(win) {
    app := win.app
    m := Menu()
    m.Add(L("MA_MenuBack"), (*) => (IsObject(win.wv) ? win.wv.ExecuteScript("history.back()") : 0))
    m.Add(L("MA_MenuReload"), (*) => (IsObject(win.wv) ? win.wv.ExecuteScript("location.reload()") : 0))
    m.Add()
    m.Add(L("MA_MenuMobileUA"), (*) => MiniApp_ToggleMobileUA(win))
    if (app.mobileUA)
        m.Check(L("MA_MenuMobileUA"))
    m.Add(L("MA_MenuAlwaysOnTop"), (*) => MiniApp_ToggleAlwaysOnTop(win))
    if (app.alwaysOnTop)
        m.Check(L("MA_MenuAlwaysOnTop"))
    m.Add(L("MA_MenuPinDesktop"), (*) => MiniApp_TogglePinDesktop(win))
    if (app.pinDesktop)
        m.Check(L("MA_MenuPinDesktop"))
    m.Add(L("MA_MenuPinTray"), (*) => MiniApp_TogglePinTray(app.id))
    if (app.pinTray)
        m.Check(L("MA_MenuPinTray"))
    m.Add()
    m.Add(L("MA_MenuHide"), (*) => MiniApp_HideWindow(app.id))
    m.Add(L("MA_MenuClose"), (*) => MiniApp_CloseWindow(app.id))

    win.menuOpen := true
    try {
        win.headerGui.GetPos(&hx, &hy, &hw, &hh)
        m.Show(hx + hw - 150, hy + hh)
    }
    win.menuOpen := false
}

MiniApp_ToggleMobileUA(win) {
    win.app.mobileUA := !win.app.mobileUA
    MiniApp_SaveData()
    if (IsObject(win.wv) && win.wv._ready) {
        MiniApp_ApplyUserAgent(win.wv, win.app.mobileUA)
        win.wv.Navigate(win.app.url)
    }
    MiniApp_PushDashboardState()
}

MiniApp_ToggleAlwaysOnTop(win) {
    win.app.alwaysOnTop := !win.app.alwaysOnTop
    if (win.app.alwaysOnTop)
        win.app.pinDesktop := false
    MiniApp_SaveData()
    MiniApp_ApplyPinState(win)
    MiniApp_PushDashboardState()
}

MiniApp_TogglePinDesktop(win) {
    win.app.pinDesktop := !win.app.pinDesktop
    if (win.app.pinDesktop)
        win.app.alwaysOnTop := false
    MiniApp_SaveData()
    MiniApp_ApplyPinState(win)
    MiniApp_PushDashboardState()
}

MiniApp_ApplyPinState(win) {
    hwnd := win.gui.Hwnd
    if (win.app.alwaysOnTop) {
        WinSetAlwaysOnTop(1, "ahk_id " . hwnd)
        if (IsObject(win.headerGui))
            WinSetAlwaysOnTop(1, "ahk_id " . win.headerGui.Hwnd)
    } else if (win.app.pinDesktop) {
        WinSetAlwaysOnTop(0, "ahk_id " . hwnd)
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013) ; HWND_BOTTOM
    } else {
        WinSetAlwaysOnTop(0, "ahk_id " . hwnd)
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", -2, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013) ; HWND_NOTOPMOST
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

MiniApp_SyncAllTrayIcons() {
    global MiniApp_List
    for app in MiniApp_List {
        if (app.pinTray)
            MiniApp_AddTrayIcon(app.id)
    }
}

MiniApp_CreateTrayHIcon(app) {
    favPath := MiniApp_GetCachedFaviconPath(app.url)
    if (favPath != "" && FileExist(favPath) && SN_EnsureGdiplus()) {
        pBmp := 0
        if (DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", favPath, "Ptr*", &pBmp) = 0 && pBmp) {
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
    global MiniApp_TrayMsgGui, MiniApp_TrayMap
    if (!MiniApp_TrayMsgGui || hwnd != MiniApp_TrayMsgGui.Hwnd)
        return
    uID := wParam & 0xFFFFFFFF
    if (!MiniApp_TrayMap.Has(uID))
        return
    id := MiniApp_TrayMap[uID]
    eventId := lParam & 0xFFFF
    if (eventId = 0x0202) { ; WM_LBUTTONUP
        SetTimer(() => MiniApp_ToggleWindow(id), -10)
        return 0
    } else if (eventId = 0x0205) { ; WM_RBUTTONUP
        SetTimer(() => MiniApp_ShowTrayContextMenu(id), -10)
        return 0
    }
}

MiniApp_ShowTrayContextMenu(id) {
    global MiniApp_Windows
    app := MiniApp_FindById(id)
    if (!IsObject(app))
        return
    isOpen := (MiniApp_Windows.Has(id) && DllCall("IsWindowVisible", "Ptr", MiniApp_Windows[id].gui.Hwnd))
    m := Menu()
    m.Add(isOpen ? L("MA_MenuHide") : L("MA_MenuOpen"), (*) => MiniApp_ToggleWindow(id))
    if (MiniApp_Windows.Has(id))
        m.Add(L("MA_MenuReload"), (*) => (IsObject(MiniApp_Windows[id].wv) ? MiniApp_Windows[id].wv.ExecuteScript("location.reload()") : 0))
    m.Add()
    m.Add(L("MA_MenuUnpinTray"), (*) => MiniApp_TogglePinTray(id))
    if (MiniApp_Windows.Has(id))
        m.Add(L("MA_MenuClose"), (*) => MiniApp_CloseWindow(id))
    DllCall("SetForegroundWindow", "Ptr", A_ScriptHwnd)
    m.Show()
}

MiniApp_OnExit(exitReason, exitCode) {
    global MiniApp_IdToTray, MiniApp_Windows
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
    global MiniApp_DashVisible
    InitMiniApp()
    if (MiniApp_DashVisible)
        MiniApp_HideDashboard()
    else
        ShowMiniAppDashboard()
}

ShowMiniAppDashboard() {
    global MiniApp_DashGui, MiniApp_DashWV, MiniApp_DashReady, MiniApp_DashVisible
    InitMiniApp()

    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    w := 360
    h := 500
    x := waR - w - 14
    y := waB - h - 14

    if (!MiniApp_DashGui) {
        g := Gui("-Caption +ToolWindow +AlwaysOnTop", "GestureMouse Mini Apps")
        g.BackColor := "111827"
        g.MarginX := 0
        g.MarginY := 0
        g.Show("x" . x . " y" . y . " w" . w . " h" . h)
        MiniApp_ApplyRoundedCorners(g.Hwnd, 2)
        MiniApp_DashGui := g
        MiniApp_DashVisible := true

        wv := WebView2Host(g, "", MiniApp_OnDashReady, 0xFF111827, false)
        wv.OnMessage := MiniApp_OnDashMessage
        MiniApp_DashWV := wv
        return
    }

    MiniApp_DashVisible := true
    MiniApp_DashGui.Show("x" . x . " y" . y . " w" . w . " h" . h)
    MiniApp_ApplyRoundedCorners(MiniApp_DashGui.Hwnd, 2)
    if (MiniApp_DashWV)
        MiniApp_DashWV.SetVisible(true)
    MiniApp_PushDashboardState()
    if (MiniApp_DashWV)
        MiniApp_DashWV.Focus()
}

MiniApp_HideDashboard() {
    global MiniApp_DashGui, MiniApp_DashWV, MiniApp_DashVisible
    MiniApp_DashVisible := false
    if (MiniApp_DashWV)
        MiniApp_DashWV.SetVisible(false)
    if (MiniApp_DashGui)
        MiniApp_DashGui.Hide()
}

MiniApp_OnDashReady(wv) {
    global MiniApp_DashReady
    MiniApp_DashReady := true
    uiDir := A_ScriptDir . "\ui"
    if (wv.SetVirtualHostNameToFolderMapping("miniapp.gm.local", uiDir, 1)) {
        wv.Navigate("https://miniapp.gm.local/miniapp-dashboard.html")
    } else {
        htmlPath := uiDir . "\miniapp-dashboard.html"
        if (FileExist(htmlPath))
            wv.Navigate("file:///" . StrReplace(htmlPath, "\", "/"))
    }
}

MiniApp_BuildDashboardStateJson() {
    global MiniApp_List, MiniApp_Windows, CurrentLang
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
            . ',"favicon":"' . EscapeJsonStr(MiniApp_GetFaviconUrl(app.url)) . '"'
            . ',"mobileUA":' . (app.mobileUA ? "true" : "false")
            . ',"pinTray":' . (app.pinTray ? "true" : "false")
            . ',"alwaysOnTop":' . (app.alwaysOnTop ? "true" : "false")
            . ',"pinDesktop":' . (app.pinDesktop ? "true" : "false")
            . ',"isOpen":' . (isVisible ? "true" : "false") . "}"
    }
    arr .= "]"
    return '{"type":"state","lang":"' . EscapeJsonStr(CurrentLang) . '","apps":' . arr . ',"strings":' . GetLangJson() . '}'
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
                SetTimer(() => MiniApp_ToggleWindow(id), -20)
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
        case "suppressBlur":
            MiniApp_DashSuppressBlur := JsonGetBool(jsonStr, "value")
    }
}
