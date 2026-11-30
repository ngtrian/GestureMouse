; WebView2.ahk - Lightweight WebView2 COM wrapper for AutoHotkey v2
#Requires AutoHotkey v2.0

class WebView2Host {
    __New(guiObj, userDataFolder := "", onReady := "", bgColor := 0xFFFFFFFF) {
        this.Gui := guiObj
        this.Hwnd := guiObj.Hwnd
        this.OnReady := onReady
        this.OnMessage := ""
        this.BgColor := bgColor
        this.Env := 0
        this.Controller := 0
        this.Core := 0
        this.MsgToken := 0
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

        ; Tắt DevTools mặc định / StatusBar nếu cần qua ICoreWebView2Settings
        try {
            settingsPtr := 0
            ComCall(3, this.Core, "Ptr*", &settingsPtr) ; get_Settings
            if (settingsPtr) {
                ComCall(10, settingsPtr, "Int", 0) ; put_IsStatusBarEnabled = false
                ComCall(14, settingsPtr, "Int", 0) ; put_AreDefaultContextMenusEnabled = false
                ObjRelease(settingsPtr)
            }
        }

        ; Đăng ký WebMessageReceived (ICoreWebView2::add_WebMessageReceived = vtable index 34)
        msgHandler := this._MakeComHandler((thisPtr, sender, argsPtr) => this._OnWebMessageReceived(argsPtr))
        token := 0
        ComCall(34, this.Core, "Ptr", msgHandler, "Int64*", &token)
        this.MsgToken := token

        this._ready := true
        this.SetBackgroundColor(this.BgColor)
        this.Resize()

        if (this.OnReady)
            (this.OnReady)(this)
        return 0
    }

    SetBackgroundColor(argb) {
        if (!this.Controller)
            return
        try {
            guid := Buffer(16, 0)
            if (DllCall("Ole32\CLSIDFromString", "WStr", "{c979903e-d4ca-4228-92eb-47ee3fa96eab}", "Ptr", guid.Ptr, "Int") >= 0) {
                ctrl2 := 0
                if (ComCall(0, this.Controller, "Ptr", guid.Ptr, "Ptr*", &ctrl2) >= 0 && ctrl2) {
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

    Resize() {
        if (!this.Controller || !this.Hwnd)
            return
        rc := Buffer(16, 0)
        DllCall("GetClientRect", "Ptr", this.Hwnd, "Ptr", rc.Ptr)
        if (A_PtrSize = 8) {
            ; x64: struct RECT (16 bytes) passed by pointer
            ComCall(6, this.Controller, "Ptr", rc.Ptr)
        } else {
            l := NumGet(rc, 0, "Int"), t := NumGet(rc, 4, "Int")
            r := NumGet(rc, 8, "Int"), b := NumGet(rc, 12, "Int")
            ComCall(6, this.Controller, "Int", l, "Int", t, "Int", r, "Int", b)
        }
    }

    Navigate(url) {
        if (this.Core)
            ComCall(5, this.Core, "WStr", url)
    }

    NavigateToString(html) {
        if (this.Core)
            ComCall(6, this.Core, "WStr", html)
    }

    PostWebMessageAsJson(jsonStr) {
        if (this.Core)
            ComCall(32, this.Core, "WStr", jsonStr)
    }

    ExecuteScript(js) {
        if (this.Core)
            ComCall(29, this.Core, "WStr", js, "Ptr", 0)
    }

    SetVisible(visible) {
        if (this.Controller)
            ComCall(4, this.Controller, "Int", visible ? 1 : 0)
    }

    Close() {
        if (this.Core && this.MsgToken) {
            try ComCall(35, this.Core, "Int64", this.MsgToken)
            this.MsgToken := 0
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
        for h in this._handlers {
            if (h.Has("cb"))
                CallbackFree(h["cb"])
        }
        this._handlers := []
        this._ready := false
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
