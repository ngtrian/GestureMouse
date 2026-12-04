; WebView2.ahk - Lightweight WebView2 COM wrapper for AutoHotkey v2
#Requires AutoHotkey v2.0

class WebView2Host {
    __New(guiObj, userDataFolder := "", onReady := "", bgColor := 0xFFFFFFFF, allowBrowserFeatures := false) {
        this.Gui := guiObj
        this.Hwnd := guiObj.Hwnd
        this.OnReady := onReady
        this.OnMessage := ""
        this.OnFullScreenChanged := ""
        this.OnHistoryChanged := ""
        this.OnDocumentTitleChanged := ""
        this.OnAudioStateChanged := ""
        this.BlockPopups := false
        this.BgColor := bgColor
        this.AllowBrowserFeatures := allowBrowserFeatures
        this.Padding := 0
        this.PaddingTop := -1
        this.Env := 0
        this.Controller := 0
        this.Core := 0
        this.MsgToken := 0
        this.NewWinToken := 0
        this.FsToken := 0
        this.WebResToken := 0
        this.HistToken := 0
        this.TitleToken := 0
        this.MutedToken := 0
        this.AudioToken := 0
        this.BlockAds := false
        this._adBlockHosts := ""
        this._defaultUA := ""
        this._handlers := []
        this._ready := false

        if (userDataFolder = "") {
            localApp := EnvGet("LOCALAPPDATA")
            userDataFolder := (localApp != "" ? localApp : A_AppData) . "\GestureMouse\WebView2"
        }
        try DirCreate(userDataFolder)

        this._CreateEnvironment(userDataFolder)
    }

    _CreateEnvironment(userDataFolder) {
        envHandler := this._MakeComHandler((thisPtr, hr, envPtr) => this._OnEnvCreated(hr, envPtr))
        dllPath := WebView2Host._FindWebView2Dll(&isInternal)
        if (dllPath = "")
            throw Error("WebView2 Runtime not found on this system.")

        hMod := DllCall("LoadLibrary", "Str", dllPath, "Ptr")
        if (!hMod)
            throw Error("Failed to load WebView2 DLL: " . dllPath)

        if (isInternal) {
            fn := DllCall("GetProcAddress", "Ptr", hMod, "AStr", "CreateWebViewEnvironmentWithOptionsInternal", "Ptr")
            if (!fn)
                throw Error("CreateWebViewEnvironmentWithOptionsInternal not found.")
            hr := DllCall(fn, "Int", true, "Int", 0, "Str", userDataFolder, "Ptr", 0, "Ptr", envHandler, "Int")
        } else {
            fn := DllCall("GetProcAddress", "Ptr", hMod, "AStr", "CreateCoreWebView2EnvironmentWithOptions", "Ptr")
            if (!fn)
                throw Error("CreateCoreWebView2EnvironmentWithOptions not found.")
            hr := DllCall(fn, "Ptr", 0, "Str", userDataFolder, "Ptr", 0, "Ptr", envHandler, "Int")
        }
        if (hr < 0)
            throw Error("WebView2 environment creation failed: " . Format("0x{:08X}", hr & 0xFFFFFFFF))
    }

    _OnEnvCreated(hr, envPtr) {
        if (hr < 0 || !envPtr)
            return 0
        ObjAddRef(envPtr)
        this.Env := envPtr
        ctrlHandler := this._MakeComHandler((thisPtr, hr2, ctrlPtr) => this._OnCtrlCreated(hr2, ctrlPtr))
        ; ICoreWebView2Environment::CreateCoreWebView2Controller (vtable index 3)
        ComCall(3, this.Env, "Ptr", this.Hwnd, "Ptr", ctrlHandler)
        return 0
    }

    _OnCtrlCreated(hr, ctrlPtr) {
        if (hr < 0 || !ctrlPtr)
            return 0
        ObjAddRef(ctrlPtr)
        this.Controller := ctrlPtr

        corePtr := 0
        ; ICoreWebView2Controller::get_CoreWebView2 (vtable index 25)
        ComCall(25, this.Controller, "Ptr*", &corePtr)
        this.Core := corePtr

        ; Khóa các tính năng trình duyệt mặc định (trừ khi allowBrowserFeatures = true cho Mini App)
        if (!this.AllowBrowserFeatures) {
            try {
                settingsPtr := 0
                ComCall(3, this.Core, "Ptr*", &settingsPtr) ; get_Settings
                if (settingsPtr) {
                    try ComCall(8, settingsPtr, "Int", 0)  ; put_AreDefaultScriptDialogsEnabled = false (chặn alert/confirm/prompt/beforeunload)
                    try ComCall(10, settingsPtr, "Int", 0) ; put_IsStatusBarEnabled = false
                    try ComCall(12, settingsPtr, "Int", 0) ; put_AreDevToolsEnabled = false (chặn F12 / DevTools)
                    try ComCall(14, settingsPtr, "Int", 0) ; put_AreDefaultContextMenusEnabled = false
                    try ComCall(18, settingsPtr, "Int", 0) ; put_IsZoomControlEnabled = false (chặn Ctrl+Plus/Minus/Wheel)
                    try ComCall(20, settingsPtr, "Int", 0) ; put_IsBuiltInErrorPageEnabled = false

                    if (settings3 := this._QueryInterface(settingsPtr, "{FDB5AB74-AF33-4854-84F0-0A631DEB5EBA}")) { ; ICoreWebView2Settings3
                        try ComCall(24, settings3, "Int", 0) ; put_AreBrowserAcceleratorKeysEnabled = false (chặn Ctrl+P, Ctrl+Shift+C, F5, Ctrl+U...)
                        ObjRelease(settings3)
                    }
                    if (settings5 := this._QueryInterface(settingsPtr, "{183E7052-1D03-43A0-AB99-98E043B66B39}")) { ; ICoreWebView2Settings5
                        try ComCall(30, settings5, "Int", 0) ; put_IsPinchZoomEnabled = false
                        ObjRelease(settings5)
                    }
                    if (settings6 := this._QueryInterface(settingsPtr, "{11CB3ACD-9BC8-43B8-83BF-F40753714F87}")) { ; ICoreWebView2Settings6
                        try ComCall(32, settings6, "Int", 0) ; put_IsSwipeNavigationEnabled = false
                        ObjRelease(settings6)
                    }
                    ObjRelease(settingsPtr)
                }
            }
            try {
                if (ctrl4 := this._QueryInterface(this.Controller, "{97D418D5-A426-4E49-A151-E1A10F327D9E}")) { ; ICoreWebView2Controller4
                    try ComCall(37, ctrl4, "Int", 0) ; put_AllowExternalDrop = false (chặn kéo thả file/URL vào cửa sổ)
                    ObjRelease(ctrl4)
                }
            }
        } else {
            try {
                settingsPtr := 0
                ComCall(3, this.Core, "Ptr*", &settingsPtr) ; get_Settings
                if (settingsPtr) {
                    try ComCall(10, settingsPtr, "Int", 0) ; put_IsStatusBarEnabled = false
                    try ComCall(12, settingsPtr, "Int", 0) ; put_AreDevToolsEnabled = false
                    ObjRelease(settingsPtr)
                }
            }
        }

        ; Đăng ký WebMessageReceived (ICoreWebView2::add_WebMessageReceived = vtable index 34)
        msgHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnWebMessageReceived(argsPtr))
        token := 0
        ComCall(34, this.Core, "Ptr", msgHandler, "Int64*", &token)
        this.MsgToken := token

        ; Đăng ký ContainsFullScreenElementChanged (vtable index 52) để đồng bộ fullscreen video (YouTube...)
        fsHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnFullScreenElementChanged())
        fsTok := 0
        try {
            ComCall(52, this.Core, "Ptr", fsHandler, "Int64*", &fsTok)
            this.FsToken := fsTok
        }

        ; Đăng ký NewWindowRequested (vtable index 44) để chặn popup khi bật BlockPopups
        newWinHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnNewWindowRequested(argsPtr))
        nwToken := 0
        try {
            ComCall(44, this.Core, "Ptr", newWinHandler, "Int64*", &nwToken)
            this.NewWinToken := nwToken
        }

        ; Đăng ký HistoryChanged (vtable index 13) để cập nhật trạng thái nút Back/Forward
        histHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnHistoryChanged())
        hTok := 0
        try {
            ComCall(13, this.Core, "Ptr", histHandler, "Int64*", &hTok)
            this.HistToken := hTok
        }

        ; Đăng ký DocumentTitleChanged (vtable index 46) để nhận tiêu đề trang trực tiếp từ COM
        titleHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnDocumentTitleChanged())
        tTok := 0
        try {
            ComCall(46, this.Core, "Ptr", titleHandler, "Int64*", &tTok)
            this.TitleToken := tTok
        }

        ; Đăng ký IsMutedChanged (81) & IsDocumentPlayingAudioChanged (85) trên ICoreWebView2_8
        try {
            if (core8 := this._QueryInterface(this.Core, "{E9632730-6E1E-43AB-B7B8-7B2C9E62E094}")) {
                mutedHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnAudioStateChanged())
                mTok := 0
                try {
                    ComCall(81, core8, "Ptr", mutedHandler, "Int64*", &mTok)
                    this.MutedToken := mTok
                }
                audioHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnAudioStateChanged())
                aTok := 0
                try {
                    ComCall(85, core8, "Ptr", audioHandler, "Int64*", &aTok)
                    this.AudioToken := aTok
                }
                ObjRelease(core8)
            }
        }

        if (this.BlockAds)
            this.SetBlockAds(true)

        this._ready := true
        this._defaultUA := this.GetUserAgent()
        this.SetBackgroundColor(this.BgColor)
        this.Resize()

        if (this.OnReady)
            (this.OnReady)(this)
        return 0
    }

    _QueryInterface(ptr, iidStr) {
        if (!ptr)
            return 0
        guid := Buffer(16, 0)
        if (DllCall("Ole32\CLSIDFromString", "WStr", iidStr, "Ptr", guid.Ptr, "Int") < 0)
            return 0
        outPtr := 0
        if (ComCall(0, ptr, "Ptr", guid.Ptr, "Ptr*", &outPtr) >= 0 && outPtr)
            return outPtr
        return 0
    }

    SetBackgroundColor(argb) {
        if (!this.Controller)
            return
        try {
            if (ctrl2 := this._QueryInterface(this.Controller, "{c979903e-d4ca-4228-92eb-47ee3fa96eab}")) {
                a := (argb >> 24) & 0xFF
                r := (argb >> 16) & 0xFF
                g := (argb >> 8) & 0xFF
                b := argb & 0xFF
                colorVal := (b << 24) | (g << 16) | (r << 8) | a
                try ComCall(27, ctrl2, "UInt", colorVal)
                ObjRelease(ctrl2)
            }
        }
    }

    _OnWebMessageReceived(argsPtr) {
        if (!argsPtr || !this.OnMessage)
            return 0
        strPtr := 0
        ; ICoreWebView2WebMessageReceivedEventArgs::get_WebMessageAsJson (vtable index 4)
        hr := ComCall(4, argsPtr, "Ptr*", &strPtr)
        if (hr >= 0 && strPtr) {
            jsonStr := StrGet(strPtr, "UTF-16")
            DllCall("Ole32\CoTaskMemFree", "Ptr", strPtr)
            (this.OnMessage)(jsonStr)
        }
        return 0
    }

    SetBlockAds(enabled) {
        this.BlockAds := !!enabled
        if (!this.Core)
            return
        if (this.BlockAds && !this.WebResToken) {
            webResHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnWebResourceRequested(argsPtr))
            wrToken := 0
            try {
                ComCall(57, this.Core, "WStr", "*", "Int", 0) ; AddWebResourceRequestedFilter("*", ALL)
                ComCall(55, this.Core, "Ptr", webResHandler, "Int64*", &wrToken) ; add_WebResourceRequested
                this.WebResToken := wrToken
            }
        } else if (!this.BlockAds && this.WebResToken) {
            try ComCall(56, this.Core, "Int64", this.WebResToken) ; remove_WebResourceRequested
            try ComCall(58, this.Core, "WStr", "*", "Int", 0)    ; RemoveWebResourceRequestedFilter
            this.WebResToken := 0
        }
    }

    _OnNewWindowRequested(argsPtr) {
        if (this.BlockPopups && argsPtr) {
            if (this._IsAuthPopupArgs(argsPtr))
                return 0
            try ComCall(6, argsPtr, "Int", 1) ; ICoreWebView2NewWindowRequestedEventArgs::put_Handled(true)
        }
        return 0
    }

    _IsAuthPopupArgs(argsPtr) {
        static authDomains := [
            "tiktok.com", "accounts.google.com", "facebook.com",
            "appleid.apple.com", "twitter.com", "x.com",
            "access.line.me", "kauth.kakao.com", "login.microsoftonline.com", "github.com"
        ]
        try {
            uriPtr := 0
            if (ComCall(3, argsPtr, "Ptr*", &uriPtr) < 0 || !uriPtr) ; get_Uri
                return false
            url := StrGet(uriPtr, "UTF-16")
            DllCall("Ole32\CoTaskMemFree", "Ptr", uriPtr)
            if (!RegExMatch(url, "i)^https?://([^/:?#]+)", &m))
                return false
            return this._HostMatchesDomains(StrLower(m[1]), authDomains)
        }
        return false
    }

    _HostMatchesDomains(host, domains) {
        for dom in domains {
            if (host = dom || SubStr(host, -StrLen(dom) - 1) = "." . dom)
                return true
        }
        return false
    }

    _OnWebResourceRequested(argsPtr) {
        if (!this.BlockAds || !argsPtr || !this.Env)
            return 0
        try {
            reqPtr := 0
            if (ComCall(3, argsPtr, "Ptr*", &reqPtr) < 0 || !reqPtr) ; get_Request
                return 0
            uriPtr := 0
            hrUri := ComCall(3, reqPtr, "Ptr*", &uriPtr) ; get_Uri
            ObjRelease(reqPtr)
            if (hrUri < 0 || !uriPtr)
                return 0
            url := StrGet(uriPtr, "UTF-16")
            DllCall("Ole32\CoTaskMemFree", "Ptr", uriPtr)
            if (this._IsBlockedAdUrl(url)) {
                respPtr := 0
                ; CreateWebResourceResponse(0, 403, "Blocked", "Content-Type: text/plain", &respPtr)
                if (ComCall(4, this.Env, "Ptr", 0, "Int", 403, "WStr", "Blocked", "WStr", "Content-Type: text/plain", "Ptr*", &respPtr) >= 0 && respPtr) {
                    try ComCall(5, argsPtr, "Ptr", respPtr) ; ICoreWebView2WebResourceRequestedEventArgs::put_Response
                    ObjRelease(respPtr)
                }
            }
        }
        return 0
    }

    _IsBlockedAdUrl(url) {
        if (!RegExMatch(url, "i)^https?://([^/:?#]+)", &m))
            return false
        host := StrLower(m[1])
        static adDomains := [
            "doubleclick.net", "googlesyndication.com", "googleadservices.com",
            "google-analytics.com", "googletagmanager.com", "googletagservices.com",
            "pagead2.googlesyndication.com", "adservice.google.com", "ads.youtube.com",
            "pixel.facebook.com", "an.facebook.com",
            "ads-twitter.com", "analytics.tiktok.com", "bat.bing.com",
            "criteo.com", "criteo.net", "outbrain.com", "taboola.com",
            "adnxs.com", "rubiconproject.com", "pubmatic.com", "openx.net",
            "casalemedia.com", "amazon-adsystem.com", "scorecardresearch.com",
            "quantserve.com", "hotjar.com", "mixpanel.com", "segment.io", "segment.com",
            "sentry.io", "clarity.ms", "mc.yandex.ru", "adform.net", "adsrvr.org",
            "mgid.com", "propellerads.com", "popads.net", "exoclick.com"
        ]
        if (this._HostMatchesDomains(host, adDomains))
            return true
        ; Chặn telemetry / logging / ad endpoints của YouTube & Google (giữ lại /api/stats/watchtime để lưu lịch sử)
        if (host = "play.google.com" && InStr(url, "/log"))
            return true
        if (InStr(host, "youtube.com") || InStr(host, "googlevideo.com")) {
            if (InStr(url, "/youtubei/v1/log_event") || InStr(url, "/api/stats/qoe") || InStr(url, "/api/stats/atr") || InStr(url, "/pagead/") || InStr(url, "/ptracking") || InStr(url, "/get_midroll_info"))
                return true
        }
        return false
    }

    _OnFullScreenElementChanged() {
        if (!this.OnFullScreenChanged || !this.Core)
            return 0
        isFs := 0
        try {
            if (ComCall(54, this.Core, "Int*", &isFs) >= 0) ; ICoreWebView2::get_ContainsFullScreenElement
                (this.OnFullScreenChanged)(isFs != 0)
        }
        return 0
    }

    _OnHistoryChanged() {
        if (this.OnHistoryChanged && this.Core) {
            try (this.OnHistoryChanged)(this.CanGoBack(), this.CanGoForward())
        }
        return 0
    }

    _OnDocumentTitleChanged() {
        if (this.OnDocumentTitleChanged && this.Core) {
            try (this.OnDocumentTitleChanged)(this.GetDocumentTitle())
        }
        return 0
    }

    _OnAudioStateChanged() {
        if (this.OnAudioStateChanged && this.Core) {
            try (this.OnAudioStateChanged)(this.IsDocumentPlayingAudio(), this.IsMuted())
        }
        return 0
    }

    CanGoBack() {
        if (!this.Core)
            return false
        val := 0
        try {
            if (ComCall(38, this.Core, "Int*", &val) >= 0)
                return val != 0
        }
        return false
    }

    CanGoForward() {
        if (!this.Core)
            return false
        val := 0
        try {
            if (ComCall(39, this.Core, "Int*", &val) >= 0)
                return val != 0
        }
        return false
    }

    GoBack() {
        if (this.Core)
            try ComCall(40, this.Core)
    }

    GoForward() {
        if (this.Core)
            try ComCall(41, this.Core)
    }

    GetDocumentTitle() {
        if (!this.Core)
            return ""
        strPtr := 0
        try {
            if (ComCall(48, this.Core, "Ptr*", &strPtr) >= 0 && strPtr) {
                t := StrGet(strPtr, "UTF-16")
                DllCall("Ole32\CoTaskMemFree", "Ptr", strPtr)
                return t
            }
        }
        return ""
    }

    IsMuted() {
        if (!this.Core)
            return false
        try {
            if (core8 := this._QueryInterface(this.Core, "{E9632730-6E1E-43AB-B7B8-7B2C9E62E094}")) {
                val := 0
                ok := (ComCall(83, core8, "Int*", &val) >= 0 && val != 0)
                ObjRelease(core8)
                return ok
            }
        }
        return false
    }

    SetMuted(muted) {
        if (!this.Core)
            return false
        try {
            if (core8 := this._QueryInterface(this.Core, "{E9632730-6E1E-43AB-B7B8-7B2C9E62E094}")) {
                hr := ComCall(84, core8, "Int", muted ? 1 : 0, "Int")
                ObjRelease(core8)
                return hr >= 0
            }
        }
        return false
    }

    IsDocumentPlayingAudio() {
        if (!this.Core)
            return false
        try {
            if (core8 := this._QueryInterface(this.Core, "{E9632730-6E1E-43AB-B7B8-7B2C9E62E094}")) {
                val := 0
                ok := (ComCall(87, core8, "Int*", &val) >= 0 && val != 0)
                ObjRelease(core8)
                return ok
            }
        }
        return false
    }

    Resize() {
        if (!this.Controller || !this.Hwnd)
            return
        rc := Buffer(16, 0)
        DllCall("GetClientRect", "Ptr", this.Hwnd, "Ptr", rc.Ptr)
        pad := this.Padding
        padTop := (this.PaddingTop >= 0) ? this.PaddingTop : pad
        if (pad > 0 || padTop > 0) {
            r := NumGet(rc, 8, "Int")
            b := NumGet(rc, 12, "Int")
            NumPut("Int", pad, "Int", padTop, "Int", Max(pad, r - pad), "Int", Max(padTop, b - pad), rc, 0)
        }
        if (A_PtrSize = 8) {
            ; x64: struct RECT (16 bytes) passed by pointer
            ComCall(6, this.Controller, "Ptr", rc.Ptr)
        } else {
            l := NumGet(rc, 0, "Int"), t := NumGet(rc, 4, "Int")
            r := NumGet(rc, 8, "Int"), b := NumGet(rc, 12, "Int")
            ComCall(6, this.Controller, "Int", l, "Int", t, "Int", r, "Int", b)
        }
    }

    SetZoomFactor(factor) {
        if (!this.Controller)
            return false
        try {
            f := Float(factor)
            if (f < 0.25)
                f := 0.25
            else if (f > 5.0)
                f := 5.0
            hr := ComCall(8, this.Controller, "Double", f, "Int") ; ICoreWebView2Controller::put_ZoomFactor
            return (hr >= 0)
        }
        return false
    }

    GetZoomFactor() {
        if (!this.Controller)
            return 1.0
        try {
            f := 1.0
            if (ComCall(7, this.Controller, "Double*", &f) >= 0) ; ICoreWebView2Controller::get_ZoomFactor
                return f
        }
        return 1.0
    }

    GetUserAgent() {
        if (!this.Core)
            return ""
        try {
            settingsPtr := 0
            ComCall(3, this.Core, "Ptr*", &settingsPtr) ; get_Settings
            if (settingsPtr) {
                ua := ""
                if (settings2 := this._QueryInterface(settingsPtr, "{EE9A0F68-F46C-4E32-AC23-EF8CAC224D2A}")) { ; ICoreWebView2Settings2
                    uaPtr := 0
                    if (ComCall(21, settings2, "Ptr*", &uaPtr) >= 0 && uaPtr) { ; get_UserAgent
                        ua := StrGet(uaPtr, "UTF-16")
                        DllCall("Ole32\CoTaskMemFree", "Ptr", uaPtr)
                    }
                    ObjRelease(settings2)
                }
                ObjRelease(settingsPtr)
                return ua
            }
        }
        return ""
    }

    ResetUserAgent() {
        if (this._defaultUA != "")
            return this.SetUserAgent(this._defaultUA)
        return false
    }

    SetUserAgent(ua) {
        if (!this.Core || ua = "")
            return false
        try {
            settingsPtr := 0
            ComCall(3, this.Core, "Ptr*", &settingsPtr) ; get_Settings
            if (settingsPtr) {
                ok := false
                if (settings2 := this._QueryInterface(settingsPtr, "{EE9A0F68-F46C-4E32-AC23-EF8CAC224D2A}")) { ; ICoreWebView2Settings2
                    hr := ComCall(22, settings2, "WStr", ua, "Int") ; put_UserAgent
                    ok := (hr >= 0)
                    ObjRelease(settings2)
                }
                ObjRelease(settingsPtr)
                return ok
            }
        }
        return false
    }

    Navigate(url) {
        if (this.Core)
            ComCall(5, this.Core, "WStr", url)
    }

    NavigateToString(html) {
        if (this.Core)
            ComCall(6, this.Core, "WStr", html)
    }

    SetVirtualHostNameToFolderMapping(hostName, folderPath, accessKind := 1) {
        if (!this.Core)
            return false
        try {
            if (core3 := this._QueryInterface(this.Core, "{A0D6DF20-3B92-416D-AA0C-437A9C727857}")) { ; ICoreWebView2_3
                hr := ComCall(71, core3, "WStr", hostName, "WStr", folderPath, "Int", accessKind, "Int")
                ObjRelease(core3)
                return hr >= 0
            }
        }
        return false
    }

    PostWebMessageAsJson(jsonStr) {
        if (this.Core)
            ComCall(32, this.Core, "WStr", jsonStr)
    }

    ExecuteScript(js) {
        if (this.Core)
            ComCall(29, this.Core, "WStr", js, "Ptr", 0)
    }

    AddScriptToExecuteOnDocumentCreated(js) {
        if (this.Core)
            ComCall(27, this.Core, "WStr", js, "Ptr", 0)
    }

    CallDevToolsProtocolMethod(methodName, paramsJson := "{}") {
        if (!this.Core)
            return false
        try {
            hr := ComCall(36, this.Core, "WStr", methodName, "WStr", paramsJson, "Ptr", 0, "Int")
            return hr >= 0
        }
        return false
    }

    Reload() {
        if (this.Core)
            ComCall(31, this.Core)
    }

    SetVisible(visible) {
        if (this.Controller)
            ComCall(4, this.Controller, "Int", visible ? 1 : 0)
    }

    SetMemoryUsageTargetLevel(level := 0) {
        ; 0 = NORMAL, 1 = LOW (ICoreWebView2_19::put_MemoryUsageTargetLevel = vtable 120)
        if (!this.Core)
            return false
        try {
            if (core19 := this._QueryInterface(this.Core, "{6921F954-79B0-437F-A997-C85811897C68}")) {
                hr := ComCall(120, core19, "Int", level ? 1 : 0, "Int")
                ObjRelease(core19)
                return hr >= 0
            }
        }
        return false
    }

    TrySuspend(onDone := "") {
        ; Yêu cầu Controller.IsVisible = false trước khi gọi TrySuspend (ICoreWebView2_3::TrySuspend = vtable 73)
        if (!this.Core)
            return false
        try {
            if (core3 := this._QueryInterface(this.Core, "{A0D6DF20-3B92-416D-AA0C-437A9C727857}")) {
                cb := this._MakeComHandler((thisPtr, hr, isSuccessful) => (onDone ? (onDone)(hr >= 0 && isSuccessful != 0) : 0, 0))
                hr := ComCall(73, core3, "Ptr", cb, "Int")
                ObjRelease(core3)
                return hr >= 0
            }
        }
        return false
    }

    Resume() {
        ; ICoreWebView2_3::Resume = vtable 74
        if (!this.Core)
            return false
        try {
            if (core3 := this._QueryInterface(this.Core, "{A0D6DF20-3B92-416D-AA0C-437A9C727857}")) {
                hr := ComCall(74, core3, "Int")
                ObjRelease(core3)
                return hr >= 0
            }
        }
        return false
    }

    IsSuspended() {
        ; ICoreWebView2_3::get_IsSuspended = vtable 75
        if (!this.Core)
            return false
        try {
            if (core3 := this._QueryInterface(this.Core, "{A0D6DF20-3B92-416D-AA0C-437A9C727857}")) {
                val := 0
                ok := (ComCall(75, core3, "Int*", &val) >= 0 && val != 0)
                ObjRelease(core3)
                return ok
            }
        }
        return false
    }

    Focus() {
        if (this.Controller) {
            try ComCall(13, this.Controller, "Int", 0) ; MoveFocus(COREWEBVIEW2_MOVE_FOCUS_REASON_PROGRAMMATIC)
        }
    }

    Close() {
        if (this.Core && this.MsgToken) {
            try ComCall(35, this.Core, "Int64", this.MsgToken)
            this.MsgToken := 0
        }
        if (this.Core && this.FsToken) {
            try ComCall(53, this.Core, "Int64", this.FsToken) ; remove_ContainsFullScreenElementChanged
            this.FsToken := 0
        }
        if (this.Core && this.NewWinToken) {
            try ComCall(45, this.Core, "Int64", this.NewWinToken) ; remove_NewWindowRequested
            this.NewWinToken := 0
        }
        if (this.Core && this.HistToken) {
            try ComCall(14, this.Core, "Int64", this.HistToken) ; remove_HistoryChanged
            this.HistToken := 0
        }
        if (this.Core && this.TitleToken) {
            try ComCall(47, this.Core, "Int64", this.TitleToken) ; remove_DocumentTitleChanged
            this.TitleToken := 0
        }
        if (this.Core && (this.MutedToken || this.AudioToken)) {
            try {
                if (core8 := this._QueryInterface(this.Core, "{E9632730-6E1E-43AB-B7B8-7B2C9E62E094}")) {
                    if (this.MutedToken) {
                        try ComCall(82, core8, "Int64", this.MutedToken)
                        this.MutedToken := 0
                    }
                    if (this.AudioToken) {
                        try ComCall(86, core8, "Int64", this.AudioToken)
                        this.AudioToken := 0
                    }
                    ObjRelease(core8)
                }
            }
        }
        if (this.Core && this.WebResToken) {
            try ComCall(56, this.Core, "Int64", this.WebResToken) ; remove_WebResourceRequested
            this.WebResToken := 0
        }
        if (this.Controller) {
            try ComCall(24, this.Controller) ; Close
            try ObjRelease(this.Controller)
            this.Controller := 0
        }
        if (this.Core) {
            try ObjRelease(this.Core)
            this.Core := 0
        }
        if (this.Env) {
            try ObjRelease(this.Env)
            this.Env := 0
        }
        handlers := this._handlers
        this._handlers := []
        if (handlers.Length > 0)
            SetTimer(() => WebView2Host._FreeHandlers(handlers), -100)
        this._ready := false
    }

    static _FreeHandlers(handlers) {
        for h in handlers {
            if (h.Has("cb"))
                try CallbackFree(h["cb"])
        }
    }

    _MakeComHandler(fn) {
        ; Minimal IUnknown + Invoke(this, arg1, arg2) COM callback object
        cbQuery := CallbackCreate((thisPtr, riid, ppv) => (NumPut("Ptr", thisPtr, ppv), 0), "Fast", 3)
        cbAddRef := CallbackCreate((thisPtr) => 1, "Fast", 1)
        cbRelease := CallbackCreate((thisPtr) => 1, "Fast", 1)
        cbInvoke := CallbackCreate(fn, "Fast", 3)

        vtable := Buffer(4 * A_PtrSize, 0)
        NumPut("Ptr", cbQuery, "Ptr", cbAddRef, "Ptr", cbRelease, "Ptr", cbInvoke, vtable)

        obj := Buffer(A_PtrSize, 0)
        NumPut("Ptr", vtable.Ptr, obj)

        this._handlers.Push(Map("obj", obj, "vt", vtable, "cb", cbQuery))
        this._handlers.Push(Map("cb", cbAddRef))
        this._handlers.Push(Map("cb", cbRelease))
        this._handlers.Push(Map("cb", cbInvoke))
        return obj.Ptr
    }

    static _FindWebView2Dll(&isInternal := false) {
        isInternal := false
        arch := (A_PtrSize = 8) ? "x64" : "x86"

        ; 1. Kiểm tra WebView2Loader.dll đi kèm ứng dụng
        for dir in [A_ScriptDir, A_ScriptDir . "\bin", A_ScriptDir . "\..\bin"] {
            loader := dir . "\WebView2Loader.dll"
            if (FileExist(loader))
                return loader
        }

        ; 2. Tìm trực tiếp EmbeddedBrowserWebView.dll từ Edge WebView2 Runtime đã cài trên Windows
        regKeys := [
            "HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}",
            "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}",
            "HKEY_CURRENT_USER\Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}"
        ]
        for key in regKeys {
            try {
                ver := RegRead(key, "pv")
                loc := RegRead(key, "location")
                if (ver != "" && loc != "") {
                    dll := loc . "\" . ver . "\EBWebView\" . arch . "\EmbeddedBrowserWebView.dll"
                    if (FileExist(dll)) {
                        isInternal := true
                        return dll
                    }
                }
            }
        }
        return ""
    }
}
