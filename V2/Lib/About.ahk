#Requires AutoHotkey v2.0
; About.ahk - Quản lý cửa sổ Giới thiệu và Hướng dẫn sử dụng

global DonateURL := "https://paypal.me/nguyentrian87"
global AboutGuiObj := 0
global hAboutGui := 0
global hAboutEdit3 := 0
global AboutTabCtrl := 0
global AboutTooltips := Map()
global LastHoveredAboutHwnd := 0

ShowAbout(*) {
    global currentSettingsTab, hSettingsGui
    currentSettingsTab := 5
    if (IsSet(hSettingsGui) && hSettingsGui && DllCall("IsWindowVisible", "Ptr", hSettingsGui)) {
        if (IsSet(SwitchSettingsTab) && SwitchSettingsTab is Func)
            SwitchSettingsTab(5)
        WinActivate(hSettingsGui)
    } else if (IsSet(ShowSettingsGui) && ShowSettingsGui is Func) {
        ShowSettingsGui()
    }
}

OldShowAbout(*) {
    global AboutGuiObj, hAboutGui, hAboutEdit3, AboutTabCtrl, AboutTooltips, CurrentLang

    if (hAboutGui && WinExist(hAboutGui)) {
        WinActivate(hAboutGui)
        return
    }

    AboutGuiObj := Gui("-MaximizeBox -MinimizeBox", L("About_Title"))
    hAboutGui := AboutGuiObj.Hwnd
    SetGuiYellowIcon(hAboutGui)

    ; Header: Luôn hiển thị (Logo, Tên ứng dụng, Slogan, Phiên bản, Tác giả và Nút Donate)
    aboutIcon  := A_IsCompiled ? A_ScriptFullPath : ResolveAssetPath("image\unnamed.ico")
    iconManual := ResolveAssetPath("image\scroll_manual.ico")
    iconAuto   := ResolveAssetPath("image\scroll_auto.ico")
    iconPage   := ResolveAssetPath("image\scroll_page.ico")
    iconVol    := ResolveAssetPath("image\mouse_volume.ico")

    AboutGuiObj.AddPicture("x20 y15 w40 h40 Icon1", aboutIcon)

    AboutGuiObj.SetFont("s14 Bold c004499", "Segoe UI")
    AboutGuiObj.AddText("x68 y10 w380", "Gesture Mouse")
    AboutGuiObj.SetFont("s9 Norm c222222", "Segoe UI")
    AboutGuiObj.AddText("x68 y32 w380", L("About_Headline"))
    AboutGuiObj.SetFont("s8.5 Norm c666666", "Segoe UI")
    AboutGuiObj.AddText("x68 y52", L("About_Version") "  •  " L("About_Author"))
    picMail := AboutGuiObj.AddPicture("x+6 yp w15 h15 Icon157", A_WinDir "\System32\shell32.dll")
    picMail.OnEvent("Click", OpenEmailLink)

    ; Nút Donate góc trên bên phải
    AboutGuiObj.SetFont("s9.5 Norm", "Segoe UI")
    btnDonate := AboutGuiObj.AddButton("x470 y16 w90 h28", "❤ " L("About_Donate"))
    btnDonate.OnEvent("Click", OpenDonateLink)

    ; Tab Control: Đặt chiều cao h28 để chỉ hiển thị thanh tiêu đề Tab, loại bỏ hoàn toàn khung viền bao quanh nội dung
    AboutGuiObj.SetFont("s9.5 Norm c222222", "Segoe UI")
    AboutTabCtrl := AboutGuiObj.AddTab2("x15 y76 w545 h28", [L("About_TabGestures"), L("About_TabShortcuts"), L("About_TabSystem")])
    AboutTabCtrl.OnEvent("Change", OnAboutTabChange)

    AboutTooltips := Map()
    tipClickSuffix := (CurrentLang = "en") ? "`n[ Click to test / execute now ]" : "`n[ Nhấp chuột để thử / thực thi ngay ]"

    if (CurrentLang = "en") {
        TabSystemText := '
        ( LTrim Join`n
        [ SYSTEM PERMISSIONS & ELEVATED APPS (UIPI) ]
        Windows User Interface Privilege Isolation (UIPI) blocks standard applications from sending mouse/keyboard input to elevated Administrator windows (e.g., Task Manager, Registry Editor, software installers...).

        To allow GestureMouse to work seamlessly across all windows:
          1. Right-click the system tray icon.
          2. Select "Run as Administrator".
          3. Or choose "Install to System (UIAccess)" to run with UI access on startup without annoying UAC prompts.

        [ QUICK TIPS ]
          • In File Explorer, gestures work when no files are selected. If files are selected, dragging is treated as standard file drag & drop.
          • Double-click the tray icon to quickly open Settings.
          • Single-click the tray icon to quickly toggle gestures off while gaming.
        )'
    } else {
        TabSystemText := '
        ( LTrim Join`n
        [ QUYỀN HỆ THỐNG & ỨNG DỤNG QUẢN TRỊ (UIPI) ]
        Windows có cơ chế bảo mật (UIPI) ngăn ứng dụng quyền thường gửi thao tác chuột/phím vào các cửa sổ chạy quyền Administrator (ví dụ: Task Manager, Registry Editor, cửa sổ cài đặt phần mềm...).

        Để GestureMouse hoạt động trơn tru trên mọi cửa sổ:
          1. Nhấp chuột phải vào biểu tượng khay hệ thống.
          2. Chọn "Chạy với quyền Administrator" (Run as Admin).
          3. Hoặc chọn "Cài đặt vào hệ thống (UIAccess)" để tự động kích hoạt mỗi lần máy tính khởi động mà không bị hộp thoại UAC hỏi phiền phức.

        [ MẸO SỬ DỤNG NHANH ]
        • Trong File Explorer, cử chỉ vẽ hoạt động khi bạn không chọn file nào. Nếu đang chọn file, thao tác kéo chuột sẽ hiểu là kéo thả file bình thường.
        • Nhấp đúp chuột trái vào icon khay hệ thống để mở nhanh cửa sổ Cài đặt.
        • Nhấp chuột trái 1 lần vào icon khay hệ thống để bật/tắt nhanh chức năng cử chỉ khi chơi game.
        )'
    }

    ; ========================================================
    ; TAB 1: CỬ CHỈ CHUỘT & CUỘN
    ; ========================================================
    AboutTabCtrl.UseTab(1)
    AboutGuiObj.SetFont("s9.5 Norm c000000", "Segoe UI")

    if FileExist(iconManual)
        AboutGuiObj.AddPicture("x24 y113 w24 h24", iconManual)
    AboutGuiObj.AddText("x54 y115 w145", L("Set_ManualScroll"))
    c := AboutGuiObj.AddButton("x205 y111 w355 h26 Center", L("Set_ManualScrollBtn"))
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_1")

    if FileExist(iconAuto)
        AboutGuiObj.AddPicture("x24 y143 w24 h24", iconAuto)
    AboutGuiObj.AddText("x54 y145 w145", L("Set_AutoScroll"))
    c := AboutGuiObj.AddButton("x205 y141 w355 h26 Center", L("Set_AutoScrollBtn"))
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_2")

    if FileExist(iconPage)
        AboutGuiObj.AddPicture("x24 y173 w24 h24", iconPage)
    AboutGuiObj.AddText("x54 y175 w145", L("Set_PgScroll"))
    c := AboutGuiObj.AddButton("x205 y171 w355 h26 Center", L("Set_PgScrollBtn"))
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_3")

    if FileExist(iconVol)
        AboutGuiObj.AddPicture("x24 y203 w24 h24", iconVol)
    AboutGuiObj.AddText("x54 y205 w145", L("Set_MouseVolume"))
    c := AboutGuiObj.AddButton("x205 y201 w355 h26 Center", L("Set_MouseVolumeBtn"))
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_MouseVolume")

    AboutGuiObj.SetFont("s9.5 Bold c004499", "Segoe UI")
    AboutGuiObj.AddText("x24 y238", (CurrentLang = "en" ? "Browser && File Explorer Gestures (Hold Right Mouse Button):" : "Cử chỉ trình duyệt && File Explorer (Giữ chuột phải):"))
    AboutGuiObj.SetFont("s9.5 Norm c000000", "Segoe UI")

    AboutGuiObj.AddText("x24 y268 w135", L("Set_Back"))
    c := AboutGuiObj.AddButton("x164 y264 w46 h26 Center", "←")
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_4")

    AboutGuiObj.AddText("x295 y268 w155", L("Set_Forward"))
    c := AboutGuiObj.AddButton("x514 y264 w46 h26 Center", "→")
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_5")

    AboutGuiObj.AddText("x24 y298 w135", L("Set_PrevTab"))
    c := AboutGuiObj.AddButton("x164 y294 w46 h26 Center", "↑__")
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_6")

    AboutGuiObj.AddText("x295 y298 w155", L("Set_NextTab"))
    c := AboutGuiObj.AddButton("x514 y294 w46 h26 Center", "↓¯¯")
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_7")

    AboutGuiObj.AddText("x24 y328 w135", L("Set_CloseTab"))
    c := AboutGuiObj.AddButton("x164 y324 w46 h26 Center", "__↑")
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_8")

    AboutGuiObj.AddText("x295 y328 w155", L("Set_Refresh"))
    c := AboutGuiObj.AddButton("x514 y324 w46 h26 Center", "¯¯↓")
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_9")

    ; ========================================================
    ; TAB 2: PHÍM TẮT & TIỆN ÍCH
    ; ========================================================
    AboutTabCtrl.UseTab(2)
    AboutGuiObj.SetFont("s9.5 Norm c000000", "Segoe UI")

    AboutGuiObj.AddPicture("x24 y115 w22 h22 Icon3", A_WinDir "\System32\SndVol.exe")
    AboutGuiObj.AddText("x54 y117 w180", L("Set_Mute"))
    c := AboutGuiObj.AddButton("x240 y113 w180 h26 Center", "Ctrl + Shift + M")
    c.OnEvent("Click", ActionMute)
    AboutTooltips[c.Hwnd] := L("TT_10") . tipClickSuffix

    AboutGuiObj.AddPicture("x24 y145 w22 h22 Icon48", A_WinDir "\System32\shell32.dll")
    AboutGuiObj.AddText("x54 y147 w180", L("Set_AutoLock"))
    c := AboutGuiObj.AddButton("x240 y143 w180 h26 Center", "Ctrl + Shift + L")
    c.OnEvent("Click", ActionAutoLock)
    AboutTooltips[c.Hwnd] := L("TT_11") . tipClickSuffix

    AboutGuiObj.AddPicture("x24 y175 w22 h22 Icon2", A_WinDir "\System32\SndVol.exe")
    AboutGuiObj.AddText("x54 y177 w180", L("Set_Volume"))
    c := AboutGuiObj.AddButton("x240 y173 w115 h26 Center", (CurrentLang = "en" ? "Win + Scroll ↑" : "Win + Cuộn ↑"))
    c.OnEvent("Click", ActionVolUp)
    AboutTooltips[c.Hwnd] := L("TT_VolUp") . tipClickSuffix
    c := AboutGuiObj.AddButton("x360 y173 w115 h26 Center", (CurrentLang = "en" ? "Win + Scroll ↓" : "Win + Cuộn ↓"))
    c.OnEvent("Click", ActionVolDown)
    AboutTooltips[c.Hwnd] := L("TT_VolDown") . tipClickSuffix

    AboutGuiObj.AddPicture("x24 y205 w22 h22 Icon26", A_WinDir "\System32\shell32.dll")
    AboutGuiObj.AddText("x54 y207 w180", L("Set_Brightness"))
    c := AboutGuiObj.AddButton("x240 y203 w115 h26 Center", (CurrentLang = "en" ? "F9 (Darker)" : "F9 (Tối hơn)"))
    c.OnEvent("Click", ActionBrightDown)
    AboutTooltips[c.Hwnd] := L("TT_BrightDown") . tipClickSuffix
    c := AboutGuiObj.AddButton("x360 y203 w115 h26 Center", (CurrentLang = "en" ? "F10 (Brighter)" : "F10 (Sáng hơn)"))
    c.OnEvent("Click", ActionBrightUp)
    AboutTooltips[c.Hwnd] := L("TT_BrightUp") . tipClickSuffix

    AboutGuiObj.AddPicture("x24 y235 w22 h22 Icon28", A_WinDir "\System32\ddores.dll")
    AboutGuiObj.AddText("x54 y237 w180", L("Set_LockKBAndMouse"))
    c := AboutGuiObj.AddButton("x240 y233 w180 h26 Center", "Ctrl + Alt + L")
    c.OnEvent("Click", ActionLockKeyboard)
    AboutTooltips[c.Hwnd] := L("TT_14") . tipClickSuffix
    c := AboutGuiObj.AddPicture("x428 y239 w14 h14 Icon-200", A_WinDir "\System32\shell32.dll")
    c.OnEvent("Click", ShowAboutTooltip)
    AboutTooltips[c.Hwnd] := L("TT_Info")

    AboutGuiObj.AddPicture("x24 y265 w22 h22 Icon261", A_WinDir "\System32\shell32.dll")
    AboutGuiObj.AddText("x54 y267 w180", L("Set_PastePlain"))
    c := AboutGuiObj.AddButton("x240 y263 w180 h26 Center", "Ctrl + Shift + V")
    c.OnEvent("Click", ActionPastePlain)
    AboutTooltips[c.Hwnd] := L("TT_PastePlain") . tipClickSuffix

    AboutGuiObj.AddPicture("x24 y295 w22 h22 Icon1", aboutIcon)
    AboutGuiObj.AddText("x54 y297 w180", (CurrentLang = "en" ? "Toggle Gestures & Scroll" : "Bật / Tắt Cử chỉ & Cuộn"))
    c := AboutGuiObj.AddButton("x240 y293 w180 h26 Center", (CurrentLang = "en" ? "Click Tray Icon" : "Nhấp icon khay"))
    c.OnEvent("Click", ActionToggleGestures)
    AboutTooltips[c.Hwnd] := ((CurrentLang = "en") ? "Toggle gestures and advanced scroll on/off" : "Bật hoặc tắt nhanh toàn bộ cử chỉ và cuộn chuột (hoặc nhấp chuột vào icon khay)") . tipClickSuffix

    ; ========================================================
    ; TAB 3: HỆ THỐNG & MẸO
    ; ========================================================
    AboutTabCtrl.UseTab(3)
    AboutGuiObj.SetFont("s9.5 Norm c000000", "Segoe UI")
    edit3 := AboutGuiObj.AddEdit("x18 y112 w539 h242 ReadOnly +Border +VScroll", TabSystemText)
    hAboutEdit3 := edit3.Hwnd

    AboutGuiObj.OnEvent("Close", CloseAboutGui)
    AboutGuiObj.OnEvent("Escape", CloseAboutGui)
    OnMessage(0x200, WM_MOUSEMOVE_ABOUT)

    AboutGuiObj.Show("w575 h365 Center")
    SetGuiYellowIcon(hAboutGui)

    if (hAboutEdit3 && WinExist(hAboutEdit3))
        PostMessage(0x00B1, -1, 0, , hAboutEdit3)
    AboutTabCtrl.Focus()
}

ResolveAssetPath(relPath) {
    p1 := A_ScriptDir "\" relPath
    if FileExist(p1)
        return p1
    p2 := A_ScriptDir "\..\" relPath
    if FileExist(p2)
        return p2
    return relPath
}

WM_MOUSEMOVE_ABOUT(wParam, lParam, msg, hwnd) {
    global LastHoveredAboutHwnd, AboutTooltips, hAboutGui
    if (!hAboutGui || !WinExist(hAboutGui))
        return

    MouseGetPos(, , &idUnderMouse, &ctrlUnderMouse, 2)
    if (idUnderMouse != hAboutGui) {
        if (LastHoveredAboutHwnd) {
            ToolTip()
            LastHoveredAboutHwnd := 0
        }
        return
    }

    if (ctrlUnderMouse && AboutTooltips.Has(ctrlUnderMouse)) {
        if (LastHoveredAboutHwnd != ctrlUnderMouse) {
            ToolTip(AboutTooltips[ctrlUnderMouse])
            LastHoveredAboutHwnd := ctrlUnderMouse
        }
    } else if (LastHoveredAboutHwnd) {
        ToolTip()
        LastHoveredAboutHwnd := 0
    }
}

ShowAboutTooltip(*) {
    global LastHoveredAboutHwnd, AboutTooltips
    MouseGetPos(, , , &ctrlUnderMouse, 2)
    if (ctrlUnderMouse && AboutTooltips.Has(ctrlUnderMouse)) {
        ToolTip(AboutTooltips[ctrlUnderMouse])
        LastHoveredAboutHwnd := ctrlUnderMouse
    } else {
        ToolTip()
        LastHoveredAboutHwnd := 0
    }
}

OnAboutTabChange(*) {
    global LastHoveredAboutHwnd, hAboutEdit3, AboutTabCtrl
    ToolTip()
    LastHoveredAboutHwnd := 0
    if (hAboutEdit3 && WinExist(hAboutEdit3))
        PostMessage(0x00B1, -1, 0, , hAboutEdit3)
    if (AboutTabCtrl)
        AboutTabCtrl.Focus()
}

OpenEmailLink(*) {
    Run("mailto:nguyentrian87@gmail.com")
}

OpenDonateLink(*) {
    global DonateURL
    if (DonateURL != "" && !InStr(DonateURL, "your-donation-link"))
        Run(DonateURL)
    else
        Run("https://paypal.me/nguyentrian")
}

CloseAboutGui(*) {
    global AboutGuiObj, hAboutGui, hAboutEdit3, AboutTabCtrl, LastHoveredAboutHwnd
    ToolTip()
    LastHoveredAboutHwnd := 0
    OnMessage(0x200, WM_MOUSEMOVE_ABOUT, 0)
    if (AboutGuiObj) {
        AboutGuiObj.Destroy()
        AboutGuiObj := 0
    }
    hAboutGui := 0
    hAboutEdit3 := 0
    AboutTabCtrl := 0
}

; ========================================================
; HÀNH ĐỘNG KHI NHẤP CHUỘT TRỰC TIẾP VÀO CÁC NÚT PHÍM TẮT TRÊN TAB 2
; ========================================================
ActionMute(*) {
    global CurrentLang
    SoundSetMute(-1)
    isMuted := SoundGetMute()
    tipMsg := isMuted ? (CurrentLang = "en" ? "Audio Muted" : "Đã tắt tiếng hệ thống") : (CurrentLang = "en" ? "Audio Unmuted" : "Đã bật tiếng hệ thống")
    ToolTip(tipMsg)
    SetTimer(() => ToolTip(), -2000)
}

ActionAutoLock(*) {
    ToolTip()
    if (IsSet(OpenLockCenterFromUI) && OpenLockCenterFromUI is Func)
        OpenLockCenterFromUI()
}

ActionVolUp(*) {
    global CurrentLang
    Send("{Blind}{Volume_Up}")
    ToolTip(CurrentLang = "en" ? "Tested: Volume Up (+)" : "Thử nghiệm: Tăng âm lượng (+)")
    SetTimer(() => ToolTip(), -1500)
}

ActionVolDown(*) {
    global CurrentLang
    Send("{Blind}{Volume_Down}")
    ToolTip(CurrentLang = "en" ? "Tested: Volume Down (-)" : "Thử nghiệm: Giảm âm lượng (-)")
    SetTimer(() => ToolTip(), -1500)
}

ActionBrightDown(*) {
    if (IsSet(AdjustBrightness) && AdjustBrightness is Func)
        AdjustBrightness(-5)
}

ActionBrightUp(*) {
    if (IsSet(AdjustBrightness) && AdjustBrightness is Func)
        AdjustBrightness(5)
}

ActionLockKeyboard(*) {
    ToolTip()
    if (IsSet(OpenLockCenterFromUI) && OpenLockCenterFromUI is Func)
        OpenLockCenterFromUI()
}

ActionPastePlain(*) {
    ToolTip()
    if (IsSet(PastePlainText) && PastePlainText is Func)
        PastePlainText()
}

ActionToggleGestures(*) {
    global GestureScrollEnabled, CurrentLang
    if (IsSet(ToggleGestureScroll) && ToggleGestureScroll is Func)
        ToggleGestureScroll()
    tipMsg := GestureScrollEnabled ? (CurrentLang = "en" ? "Gestures: ENABLED" : "Cử chỉ chuột: ĐÃ BẬT") : (CurrentLang = "en" ? "Gestures: DISABLED" : "Cử chỉ chuột: ĐÃ TẮT")
    ToolTip(tipMsg)
    SetTimer(() => ToolTip(), -2000)
}
