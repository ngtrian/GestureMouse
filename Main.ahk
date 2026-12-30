#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
CoordMode("Mouse", "Screen")
SendMode("Input")
SetWorkingDir(A_ScriptDir)
; Tạm khóa toàn bộ hotkey/#HotIf trong lúc khởi tạo để tránh đánh giá biến toàn cục khi SendMessage/pumping
Suspend(true)

; IPC để mở Quick Note trên tiến trình đang chạy (không khởi động lại app chính)
WM_GM_IPC := DllCall("RegisterWindowMessageW", "WStr", "GestureMouse_IPC", "UInt")
isQuickNoteLaunch := (A_Args.Length > 0 && A_Args[1] = "/quicknote")
isCliTool := (A_Args.Length > 0 && (A_Args[1] = "/install" || A_Args[1] = "/uninstall" || A_Args[1] = "/uninstall_confirmed"))
isWorkerUI := (A_Args.Length >= 2 && A_Args[1] = "/worker_ui")

if (!isCliTool && !isWorkerUI) {
    prevDHW := DetectHiddenWindows(true)
    for hwnd in WinGetList("ahk_class AutoHotkey") {
        if (hwnd = A_ScriptHwnd)
            continue
        try {
            res := SendMessage(WM_GM_IPC, isQuickNoteLaunch ? 1 : 2, 0, , "ahk_id " . hwnd, , , , 400)
            if (res = 0x474D514E) {
                if (isQuickNoteLaunch)
                    ExitApp()
                pid := WinGetPID("ahk_id " . hwnd)
                if (pid && pid != ProcessExist()) {
                    ProcessWaitClose(pid, 1.0)
                    if (ProcessExist(pid)) {
                        try ProcessClose(pid)
                        Sleep(150)
                    }
                }
            }
        }
    }
    DetectHiddenWindows(prevDHW)
    OnMessage(WM_GM_IPC, GM_HandleIpcMessage)
    A_IconHidden := false
}

GM_HandleIpcMessage(wParam, lParam, msg, hwnd) {
    if (wParam = 1)
        SetTimer(() => ShowStickyNote(), -10)
    else if (wParam = 2)
        SetTimer(() => ExitApp(), -10)
    return 0x474D514E
}

; Xử lý các tham số dòng lệnh cài đặt, gỡ cài đặt và thông báo
if (A_Args.Length > 0) {
    arg := A_Args[1]
    if (arg = "/install") {
        PerformInstallation()
        ExitApp()
    } else if (arg = "/uninstall" || arg = "/uninstall_confirmed") {
        PerformUninstallationCLI(arg = "/uninstall_confirmed")
        ExitApp()
    } else if (arg = "/installed_notify") {
        SetTimer(ShowInstallSuccessNotify, -800)
    } else if (arg = "/quicknote") {
        SetTimer(() => ShowStickyNote(), -50)
    }
}

if (!isCliTool && !isWorkerUI) {
    InstallMouseHook()
    InstallKeybdHook()
    A_MenuMaskKey := "vkE8"
}

;@Ahk2Exe-ExeName bin\GestureMouse.exe
;@Ahk2Exe-SetName GestureMouse
;@Ahk2Exe-SetInternalName GestureMouse
;@Ahk2Exe-SetOrigFilename GestureMouse.exe
;@Ahk2Exe-SetDescription Ứng dụng hỗ trợ cử chỉ chuột
;@Ahk2Exe-SetCompanyName NGUYENTRIAN
;@Ahk2Exe-SetVersion 1.2.0
;@Ahk2Exe-SetCopyright © 2026 NGUYENTRIAN. All rights reserved.

;@Ahk2Exe-SetMainIcon image\logo.ico
;@Ahk2Exe-AddResource image\L.ico, 301
;@Ahk2Exe-AddResource image\LD.ico, 302
;@Ahk2Exe-AddResource image\LU.ico, 303
;@Ahk2Exe-AddResource image\R.ico, 304
;@Ahk2Exe-AddResource image\RD.ico, 305
;@Ahk2Exe-AddResource image\RU.ico, 306
;@Ahk2Exe-AddResource image\flag_vn.ico, 312
;@Ahk2Exe-AddResource image\flag_en.ico, 313
;@Ahk2Exe-AddResource image\scroll_manual.ico, 314
;@Ahk2Exe-AddResource image\scroll_auto.ico, 315
;@Ahk2Exe-AddResource image\scroll_page.ico, 316
;@Ahk2Exe-AddResource image\mouse_volume.ico, 317

; Khai báo phiên bản ứng dụng (Nguồn chân lý duy nhất cho toàn bộ hệ thống)
global AppVersion := "1.2.0"
global AppReleaseDate := "30/11/2026"
global AppGitHubRepo := "ngtrian/GestureMouse"

; Khai báo biến toàn cục
global MousePath := ""
global GestureActive := 0
global Direction := ""
global StartX := 0
global StartY := 0
global LastY := 0
global VelocityY := 0
global AutoScrollActive := 0
global MouseStopThreshold := 5
global LastMouseX := 0
global LastMouseY := 0
global AutoScrollStartTime := 0
global LastMoveTime := 0
global positionsY := []
global positionsTime := []
global scrollInterval := 16
global PixelsPerScrollStep := 22
global ScrollAccumulatorY := 0
global FlingVelocityY := 0
global FlingAccumulator := 0
global LastFlingTick := 0
global TargetHwnd := 0
global TargetControl := 0
global TargetStartX := 0
global TargetStartY := 0
global AutoScrollStartX := 0
global AutoScrollStartY := 0
global LastAutoScrollMouseX := 0
global LastAutoScrollMouseY := 0
global totalDeltaY := 0
global ScrollTriggered := 0
global IsGestureHintVisible := 0
global Brightness := 0
global GuiOn := false
global MainHwnd := 0
global GestureHintGui := ""
global GestureIconCtrl := ""
global GestureTextCtrl := ""
global isReleasingRButton := 0
global isGestureTracking := 0
global wasBrakingFling := 0
global ScrollStyle := 1
global AllHotkeysEnabled := 1
global ExplorerHasSelection := false

; Đọc giá trị ScrollStyle và AllHotkeysEnabled đã lưu từ registry khi script khởi động
try {
    val := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "ScrollStyle")
    if (val != "")
        ScrollStyle := Integer(val)
}
try {
    val := RegRead("HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", "AllHotkeysEnabled")
    if (val != "")
        AllHotkeysEnabled := val ? 1 : 0
}

; Lấy handle module một lần để tái sử dụng
global hModule := DllCall("GetModuleHandle", "Ptr", 0, "Ptr")
global IconHandles := Map()

; ========================================================
; INCLUDE CÁC MODULE CHỈ CHỨA HÀM / CLASS (TRƯỚC InitMenu)
; ========================================================
#Include %A_ScriptDir%\Lib\Language.ahk
#Include %A_ScriptDir%\Lib\Menu.ahk
#Include %A_ScriptDir%\Lib\SettingsIcons.ahk
#Include %A_ScriptDir%\Lib\HotkeyPicker.ahk
#Include %A_ScriptDir%\Lib\WebView2.ahk
#Include %A_ScriptDir%\Lib\WorkerIPC.ahk
#Include %A_ScriptDir%\Lib\Settings.ahk
#Include %A_ScriptDir%\Lib\About.ahk
#Include %A_ScriptDir%\Lib\ToggleGesture.ahk
#Include %A_ScriptDir%\Lib\ExcludedApps.ahk
#Include %A_ScriptDir%\Lib\ScreenOff.ahk
#Include %A_ScriptDir%\Lib\AlwaysOnTop.ahk
#Include %A_ScriptDir%\Lib\AppWindowSwitcher.ahk
#Include %A_ScriptDir%\Lib\MicMute.ahk
#Include %A_ScriptDir%\Lib\PopupBlocker.ahk
#Include %A_ScriptDir%\Lib\LockManager.ahk
#Include %A_ScriptDir%\Lib\MoveResize.ahk
#Include %A_ScriptDir%\Lib\MinimizeRestore.ahk
#Include %A_ScriptDir%\Lib\AudioSwitcher.ahk
#Include %A_ScriptDir%\Lib\QuickTextTransform.ahk
#Include %A_ScriptDir%\Lib\QuickTranslate.ahk
#Include %A_ScriptDir%\Lib\QuickNoteStorage.ahk
#Include %A_ScriptDir%\Lib\QuickNoteBackup.ahk
#Include %A_ScriptDir%\Lib\QuickNoteAssets.ahk
#Include %A_ScriptDir%\Lib\QuickNote.ahk
#Include %A_ScriptDir%\Lib\QuickNotePopout.ahk
#Include %A_ScriptDir%\Lib\EyeCare.ahk
#Include %A_ScriptDir%\Lib\MiniAppFavicon.ahk
#Include %A_ScriptDir%\Lib\MiniApp.ahk

; Khởi tạo hệ thống
if (isWorkerUI) {
    Suspend(true)
    RunWorkerUI(Integer(A_Args[2]))
    return
}
LoadIcons()
OnExit(CleanupIcons)
InitMenu()
InitPowerAndSessionWatch()
SetTimer(UpdateExplorerSelectionState, 500)
WorkerIPC_InitCore()
WorkerUI_EnsureStarted()
Suspend(false)

; ========================================================
; INCLUDE CÁC MODULE CÓ #HotIf / HOTKEY Ở TOP-LEVEL
; ========================================================
#Include %A_ScriptDir%\Lib\Hotkey.ahk
#Include %A_ScriptDir%\Lib\Brightness.ahk
#Include %A_ScriptDir%\Lib\AutoScroll.ahk
#Include %A_ScriptDir%\Lib\Volume.ahk

; ========================================================
; MOVE & RESIZE WINDOWS (GIỮ ALT/WIN + KÉO CHUỘT)
; ========================================================
#HotIf CanMoveResize("Alt")
!LButton::StartMoveResize("Move")
!RButton::StartMoveResize("Resize")

#HotIf CanMoveResize("Win")
#LButton::StartMoveResize("Move")
#RButton::StartMoveResize("Resize")

#HotIf (isMoveResizing)
*LButton Up::
*RButton Up::StopMoveResize()

#HotIf (MoveResizeEnabled && MoveResizeModifier = "Alt" && GetKeyState("Alt", "P"))
~*Tab:: {
    global MR_AltTabSession
    MR_AltTabSession := true
}

#HotIf (MR_AltTabSession)
~*LAlt Up::
~*RAlt Up:: {
    global MR_AltTabSession
    MR_AltTabSession := false
}

; ========================================================
; APP WINDOW SWITCHER (KHI OVERLAY ĐANG HIỂN THỊ)
; ========================================================
#HotIf (AppWinSwitchActive)
*Esc::CancelAppWindowSwitcher()
*Tab::MoveAppWinSwitchSelection(1)
*+Tab::MoveAppWinSwitchSelection(-1)
*Left::MoveAppWinSwitchSelection(-1)
*Right::MoveAppWinSwitchSelection(1)
*Up::MoveAppWinSwitchRow(-1)
*Down::MoveAppWinSwitchRow(1)
*Enter::CommitAppWindowSwitcher()
~*LButton::CheckAppWinSwitchOutsideClick()

; ========================================================
; HOTKEYS CỬ CHỈ & CUỘN CHUỘT PHẢI (TRONG MAIN)
; ========================================================
#HotIf (!isGestureTracking && !isMoveResizing && !IsMoveResizeKeyHeld() && GestureScrollEnabled && !IsAppExcluded() && IsMouseInActiveWindow())
RButton:: {
    global isReleasingRButton, wasBrakingFling, AutoScrollActive, isGestureTracking
    global MousePath, GestureActive, Direction, VelocityY, ScrollAccumulatorY, totalDeltaY, ScrollTriggered
    global StartX, StartY, TargetHwnd, TargetControl, TargetStartX, TargetStartY, LastY, LastMoveTime
    global positionsY, positionsTime

    if (isReleasingRButton || GetKeyState("LButton", "P"))
        return

    wasBrakingFling := AutoScrollActive
    if (AutoScrollActive)
        StopAutoScroll()

    isGestureTracking := 1
    MousePath := ""
    GestureActive := 0
    Direction := ""
    VelocityY := 0
    ScrollAccumulatorY := 0
    AutoScrollActive := 0
    totalDeltaY := 0
    ScrollTriggered := 0

    MouseGetPos(&StartX, &StartY, &TargetHwnd, &TargetControl, 2)
    if (!TargetHwnd)
        TargetHwnd := WinExist("A")
    TargetStartX := StartX
    TargetStartY := StartY
    LastY := StartY
    LastMoveTime := A_TickCount
    positionsY := []
    positionsTime := []
    SetTimer(CheckGesture, 15)
}

#HotIf (isGestureTracking)
RButton Up:: {
    EndGestureTracking()
}

#HotIf (GestureScrollEnabled && GetKeyState("RButton", "P"))
WheelUp:: {
    global ScrollTriggered
    Send("{PgUp}")
    ScrollTriggered := 1
}

WheelDown:: {
    global ScrollTriggered
    Send("{PgDn}")
    ScrollTriggered := 1
}

#HotIf (!isGestureTracking && !isMoveResizing && !IsMoveResizeKeyHeld() && (!GestureScrollEnabled || IsAppExcluded() || !IsMouseInActiveWindow()))
~RButton:: {
    global AutoScrollActive
    if (AutoScrollActive)
        StopAutoScroll()
}

#HotIf

; ========================================================
; HÀM TẢI & GIẢI PHÓNG ICON
; ========================================================
LoadIcons() {
    global hModule, IconHandles
    iconData := Map(
        "L",  Map("id", 301, "path", "image\L.ico"),
        "LD", Map("id", 302, "path", "image\LD.ico"),
        "LU", Map("id", 303, "path", "image\LU.ico"),
        "R",  Map("id", 304, "path", "image\R.ico"),
        "RD", Map("id", 305, "path", "image\RD.ico"),
        "RU", Map("id", 306, "path", "image\RU.ico")
    )

    for gesture, data in iconData {
        if (A_IsCompiled) {
            hIcon := DllCall("LoadImage", "Ptr", hModule, "UInt", data["id"], "UInt", 1, "Int", 64, "Int", 64, "UInt", 0, "Ptr")
            IconHandles[gesture] := hIcon
        } else {
            IconHandles[gesture] := ResolveAssetPath(data["path"])
        }
    }
}

CleanupIcons(*) {
    global IconHandles
    if (A_IsCompiled) {
        for _, hIcon in IconHandles {
            if (hIcon)
                DllCall("DestroyIcon", "Ptr", hIcon)
        }
    }
    if (IsSet(CleanupSettingsIcons))
        CleanupSettingsIcons()
    if (IsSet(CleanupSettingsWebView))
        CleanupSettingsWebView()
}

; ========================================================
; KIỂM TRA CỬA SỔ & EXPLORER
; ========================================================
IsMouseInActiveWindow() {
    global ExplorerHasSelection
    MouseGetPos(&MouseX, &MouseY, &HoverWindow)
    if (!WinExist("A"))
        return false
    WinGetPos(&WinX, &WinY, &WinWidth, &WinHeight, "A")
    HoverClass := ""
    ActiveClass := ""
    try HoverClass := WinGetClass("ahk_id " . HoverWindow)
    try ActiveClass := WinGetClass("A")

    if (HoverClass ~= "^(Progman|WorkerW|Shell_TrayWnd|DV2ControlHost|Windows\.UI\.Core\.CoreWindow)$")
        return false
    if (ActiveClass ~= "^(Progman|WorkerW|Shell_TrayWnd|DV2ControlHost|Windows\.UI\.Core\.CoreWindow)$")
        return false

    if (MouseX >= WinX && MouseX <= (WinX + WinWidth) && MouseY >= WinY && MouseY <= (WinY + WinHeight)) {
        if (ExplorerHasSelection && (HoverClass ~= "^(CabinetWClass|ExploreWClass)$" || ActiveClass = "ShellTabWindowClass1"))
            return false
        return true
    }
    return false
}

IsDrawGestureSupportedWindow() {
    pName := ""
    cls := ""
    try pName := WinGetProcessName("A")
    try cls := WinGetClass("A")

    if (cls ~= "^(Progman|WorkerW|Shell_TrayWnd|DV2ControlHost)$")
        return false
    if (cls ~= "^(CabinetWClass|ExploreWClass)$" || (pName = "explorer.exe" && cls != "Progman" && cls != "WorkerW"))
        return true
    if (pName ~= "i)^(chrome|msedge|firefox|coccoc|brave|opera|vivaldi|arc|zen|waterfox)\.exe$")
        return true
    return false
}

IsElevatedOrTaskManager(hwnd) {
    if (!hwnd)
        return false
    cls := ""
    pName := ""
    pid := 0
    try cls := WinGetClass("ahk_id " . hwnd)
    if (cls = "TaskManagerWindow")
        return true
    try pName := WinGetProcessName("ahk_id " . hwnd)
    if (pName = "Taskmgr.exe")
        return true
    try pid := WinGetPID("ahk_id " . hwnd)
    if (!pid)
        return false
    hProc := DllCall("OpenProcess", "UInt", 0x0400, "Int", 0, "UInt", pid, "Ptr")
    if (!hProc) {
        if (DllCall("GetLastError", "UInt") == 5)
            return true
        return false
    }
    DllCall("CloseHandle", "Ptr", hProc)
    return false
}

HasUIAccessOrAdmin() {
    if (A_IsAdmin)
        return true
    static hasUIA := -1
    if (hasUIA != -1)
        return hasUIA
    hToken := 0
    hProcess := DllCall("GetCurrentProcess", "Ptr")
    if DllCall("Advapi32\OpenProcessToken", "Ptr", hProcess, "UInt", 0x0008, "Ptr*", &hToken) {
        uiAccess := Buffer(4, 0)
        retLen := 0
        if DllCall("Advapi32\GetTokenInformation", "Ptr", hToken, "Int", 26, "Ptr", uiAccess.Ptr, "UInt", 4, "UInt*", &retLen) {
            hasUIA := NumGet(uiAccess, 0, "UInt") ? 1 : 0
        } else {
            hasUIA := 0
        }
        DllCall("CloseHandle", "Ptr", hToken)
    } else {
        hasUIA := 0
    }
    return hasUIA
}

UpdateExplorerSelectionState() {
    global ExplorerHasSelection, GestureActive, AutoScrollActive
    if (GestureActive || AutoScrollActive)
        return
    if (WinActive("ahk_class CabinetWClass") || WinActive("ahk_class ExploreWClass")) {
        MouseGetPos(,, &hoverExplorerHwnd)
        hoverExplorerClass := ""
        try hoverExplorerClass := WinGetClass("ahk_id " . hoverExplorerHwnd)
        if (hoverExplorerClass ~= "^(CabinetWClass|ExploreWClass)$")
            ExplorerHasSelection := CheckExplorerHasSelectedItems()
        else
            ExplorerHasSelection := false
    } else {
        ExplorerHasSelection := false
    }
}

CheckExplorerHasSelectedItems() {
    static shellApp := ""
    hwnd := WinExist("A")
    if (!hwnd)
        return false
    activeTab := 0
    try activeTab := ControlGetHwnd("ShellTabWindowClass1", "ahk_id " . hwnd)
    catch
        activeTab := 0

    try {
        if (!IsObject(shellApp))
            shellApp := ComObject("Shell.Application")
        for w in shellApp.Windows {
            if (w.hwnd != hwnd)
                continue
            if (activeTab) {
                shellBrowser := ComObjQuery(w, "{000214E2-0000-0000-C000-000000000046}", "{000214E2-0000-0000-C000-000000000046}")
                if (shellBrowser) {
                    thisTab := 0
                    ComCall(3, shellBrowser, "UInt*", &thisTab)
                    if (thisTab != activeTab)
                        continue
                }
            }
            if (w.Document.SelectedItems.Count > 0)
                return true
        }
    } catch {
        shellApp := ""
        return false
    }
    return false
}

; ========================================================
; XỬ LÝ CỬ CHỈ CHUỘT PHẢI & QUÁN TÍNH
; ========================================================
EndGestureTracking() {
    global isGestureTracking, isReleasingRButton, Direction, GestureActive, totalDeltaY
    global MousePath, StartX, StartY, LastMoveTime, VelocityY, FlingVelocityY, FlingAccumulator
    global LastFlingTick, AutoScrollStartTime, AutoScrollStartX, AutoScrollStartY
    global LastAutoScrollMouseX, LastAutoScrollMouseY, AutoScrollActive, scrollInterval
    global ScrollTriggered, wasBrakingFling

    if (!isGestureTracking)
        return

    isReleasingRButton := 1
    SetTimer(CheckGesture, 0)
    ToolTip()

    MouseGetPos(&EndX, &EndY)
    ReleaseDistance := Sqrt((EndX - StartX)**2 + (EndY - StartY)**2)

    if (GestureActive && (Direction = "Horizontal" || Direction = "Diagonal")) {
        PerformGesture(MousePath)
        MousePath := ""
        GestureActive := 0
    } else if (wasBrakingFling && !GestureActive && Direction != "Vertical" && totalDeltaY < 6 && ReleaseDistance < 6) {
        wasBrakingFling := 0
        isGestureTracking := 0
        isReleasingRButton := 0
        HideGestureHint()
        return
    } else if (!ScrollTriggered && !GestureActive && Direction != "Vertical" && totalDeltaY < 6 && ReleaseDistance < 6) {
        wasBrakingFling := 0
        isGestureTracking := 0
        Click("Right")
        isReleasingRButton := 0
        HideGestureHint()
        return
    }

    wasBrakingFling := 0
    ScrollTriggered := 0
    HideGestureHint()
    SetTimer(HideGestureHint, -50)

    if (Direction = "Vertical" || (!GestureActive && totalDeltaY > 15)) {
        TimeSinceLastMove := (A_TickCount - LastMoveTime) / 1000.0
        if (TimeSinceLastMove <= 0.15 && Abs(VelocityY) >= 120 && totalDeltaY >= 15) {
            rawSpeed := Abs(VelocityY)
            speedMultiplier := 1.1 + (rawSpeed / 1000.0)
            FlingVelocityY := Clamp(VelocityY * speedMultiplier, -25000, 25000)

            FlingAccumulator := 0
            LastFlingTick := A_TickCount
            AutoScrollStartTime := A_TickCount
            MouseGetPos(&AutoScrollStartX, &AutoScrollStartY)
            LastAutoScrollMouseX := AutoScrollStartX
            LastAutoScrollMouseY := AutoScrollStartY
            AutoScrollActive := 1
            SetTimer(AutoScroll, scrollInterval)
        }
    }

    DllCall("mouse_event", "UInt", 0x0010, "UInt", 0, "UInt", 0, "UInt", 0, "UPtr", 0)
    isGestureTracking := 0
    isReleasingRButton := 0
}

Clamp(val, minVal, maxVal) {
    return val < minVal ? minVal : (val > maxVal ? maxVal : val)
}

CheckGesture() {
    global isReleasingRButton, ScrollStyle, isGestureTracking, TargetHwnd
    global StartX, StartY, Direction, GestureActive, MousePath
    global ScrollTriggered, ScrollAccumulatorY, PixelsPerScrollStep
    global positionsY, positionsTime, VelocityY, LastY, LastMoveTime, totalDeltaY

    if (!GetKeyState("RButton", "P") || isReleasingRButton) {
        EndGestureTracking()
        return
    }

    MouseGetPos(&X, &Y, &HoverWindow)

    isInsideTarget := false
    if (TargetHwnd) {
        if (HoverWindow == TargetHwnd || DllCall("IsChild", "Ptr", TargetHwnd, "Ptr", HoverWindow)) {
            isInsideTarget := true
        } else {
            try {
                WinGetPos(&tX, &tY, &tW, &tH, "ahk_id " . TargetHwnd)
                if (X >= tX && X <= (tX + tW) && Y >= tY && Y <= (tY + tH))
                    isInsideTarget := true
            }
        }
    }

    if (!HasUIAccessOrAdmin() && IsElevatedOrTaskManager(HoverWindow)) {
        if (Direction != "Vertical") {
            if (GestureActive && (Direction = "Horizontal" || Direction = "Diagonal"))
                PerformGesture(MousePath)
            MousePath := ""
            GestureActive := 0
            Direction := ""
            isGestureTracking := 0
            HideGestureHint()
            SetTimer(CheckGesture, 0)
            return
        }
    }

    DX := X - StartX
    DY := Y - StartY
    MinMove := 10
    DiagonalAngleMin := 30
    DiagonalAngleMax := 65
    Distance := Sqrt(DX*DX + DY*DY)

    if (Distance > MinMove) {
        if (Direction = "") {
            if (!IsDrawGestureSupportedWindow()) {
                Direction := "Vertical"
            } else {
                Angle := Abs(ATan(DY / (DX ? DX : 0.0001))) * 180 / 3.14159
                if (Angle >= DiagonalAngleMin && Angle <= DiagonalAngleMax)
                    Direction := "Diagonal"
                else if (Angle < DiagonalAngleMin)
                    Direction := "Horizontal"
                else
                    Direction := "Vertical"
            }
        }

        if (Direction = "Horizontal" && ScrollTriggered = 0) {
            GestureActive := 1
            Dir := (Abs(DX) > Abs(DY)) ? (DX > 0 ? "R" : "L") : (DY > 0 ? "D" : "U")
            OldMousePath := MousePath
            if (StrLen(MousePath) = 0 || SubStr(MousePath, -1) != Dir) {
                MousePath .= Dir
                CleanedMousePath := CleanGesture(MousePath)
                if (CleanedMousePath != CleanGesture(OldMousePath) && !isReleasingRButton)
                    ShowGestureHint(CleanedMousePath)
                MousePath := CleanedMousePath
            }
            StartX := X
            StartY := Y
        } else if (Direction = "Diagonal" && ScrollTriggered = 0) {
            GestureActive := 1
            if (DX > 0)
                Dir := (DY < 0) ? "2h" : "4h"
            else
                Dir := (DY < 0) ? "10h" : "8h"
            OldMousePath := MousePath
            if (StrLen(MousePath) = 0 || SubStr(MousePath, -1) != Dir) {
                MousePath .= Dir
                CleanedMousePath := CleanGesture(MousePath)
                if (CleanedMousePath != CleanGesture(OldMousePath) && !isReleasingRButton)
                    ShowGestureHint(CleanedMousePath)
                MousePath := CleanedMousePath
            }
            StartX := X
            StartY := Y
        } else if ((Direction = "Vertical" || !GestureActive) && !ScrollTriggered) {
            if (DY != 0) {
                CurrentTime := A_TickCount
                positionsY.Push(Y)
                positionsTime.Push(CurrentTime)
                if (positionsY.Length > 5) {
                    positionsY.RemoveAt(1)
                    positionsTime.RemoveAt(1)
                }

                if (isInsideTarget) {
                    ScrollAccumulatorY += DY
                    if (Abs(ScrollAccumulatorY) >= PixelsPerScrollStep) {
                        scrollSteps := Floor(Abs(ScrollAccumulatorY) / PixelsPerScrollStep)
                        if (scrollSteps > 6)
                            scrollSteps := 6

                        key := (ScrollStyle = 1)
                            ? (ScrollAccumulatorY < 0 ? "WheelDown" : "WheelUp")
                            : (ScrollAccumulatorY < 0 ? "WheelUp" : "WheelDown")

                        Loop scrollSteps
                            Send("{Blind}{" . key . "}")

                        ScrollAccumulatorY -= (ScrollAccumulatorY > 0 ? 1 : -1) * (scrollSteps * PixelsPerScrollStep)
                    }
                } else {
                    ScrollAccumulatorY := 0
                }

                if (positionsY.Length >= 2) {
                    totalDeltaYForVelocity := positionsY[positionsY.Length] - positionsY[1]
                    totalTimeDelta := (positionsTime[positionsTime.Length] - positionsTime[1]) / 1000.0
                    if (totalTimeDelta > 0)
                        VelocityY := totalDeltaYForVelocity / totalTimeDelta
                }

                LastY := Y
                LastMoveTime := CurrentTime
                totalDeltaY += Abs(DY)
            }
            StartX := X
            StartY := Y
        }
    }
    Sleep(1)
}

CleanGesture(Gesture) {
    CleanedGesture := ""
    LastChar := ""
    Loop Parse, Gesture {
        if (A_LoopField != LastChar) {
            CleanedGesture .= A_LoopField
            LastChar := A_LoopField
        }
    }
    return CleanedGesture
}

PerformGesture(Gesture) {
    if (!IsDrawGestureSupportedWindow()) {
        HideGestureHint()
        return
    }
    Gesture := CleanGesture(Gesture)
    if (Gesture = "RU")
        Send("^w")
    else if (Gesture = "RD")
        Send("^r")
    else if (Gesture = "LU")
        Send("^+{Tab}")
    else if (Gesture = "LD")
        Send("^{Tab}")
    else if (Gesture = "L")
        Send("!{Left}")
    else if (Gesture = "R")
        Send("!{Right}")

    HideGestureHint()
}

GetGestureHintText(Gesture) {
    if (Gesture = "RU")
        return L("Hint_CloseTab")
    if (Gesture = "RD")
        return L("Hint_Refresh")
    if (Gesture = "LU")
        return L("Hint_PrevTab")
    if (Gesture = "LD")
        return L("Hint_NextTab")
    if (Gesture = "L")
        return L("Hint_Back")
    if (Gesture = "R")
        return L("Hint_Forward")
    return ""
}

ShowGestureHint(Gesture) {
    global IconHandles, IsGestureHintVisible, MainHwnd, GestureHintGui, GestureIconCtrl, GestureTextCtrl
    SetTimer(HideGestureHint, 0)
    Gesture := CleanGesture(Gesture)

    static hintImages := Map("L", "L", "LD", "LD", "LU", "LU", "R", "R", "RD", "RD", "RU", "RU")
    static lastRegionW := 0, lastRegionH := 0, lastRegionR := 0
    scale := A_ScreenDPI / 96.0
    GuiWidth := Round(160 * scale)
    GuiHeight := Round(140 * scale)
    iconSize := Round(64 * scale)
    iconX := Round((GuiWidth - iconSize) / 2)
    iconY := Round(12 * scale)
    textX := Round(10 * scale)
    textW := GuiWidth - Round(20 * scale)
    textH := Round(48 * scale)
    textYValid := Round(80 * scale)
    textYInvalid := Round((GuiHeight - textH) / 2)
    cornerR := Round(40 * scale)

    ImageKey := hintImages.Has(Gesture) ? hintImages[Gesture] : ""
    hIcon := (ImageKey != "" && IconHandles.Has(ImageKey)) ? IconHandles[ImageKey] : ""
    CurrentText := GetGestureHintText(Gesture)

    if (!IsObject(GestureHintGui) || !MainHwnd || !DllCall("IsWindow", "Ptr", MainHwnd)) {
        GestureHintGui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000000")
        MainHwnd := GestureHintGui.Hwnd
        GestureHintGui.BackColor := "010101"
        GestureHintGui.SetFont("s12 Bold", "Arial")
        WinSetTransparent(220, MainHwnd)

        GestureIconCtrl := GestureHintGui.AddPicture("w" . iconSize . " h" . iconSize . " x" . iconX . " y" . iconY . " Hidden")
        GestureTextCtrl := GestureHintGui.AddText("cFFFFFF x" . textX . " y" . textYValid . " w" . textW . " h" . textH . " Center", "")
        lastRegionW := 0
        IsGestureHintVisible := 0
    }

    if (lastRegionW != GuiWidth || lastRegionH != GuiHeight || lastRegionR != cornerR) {
        WinSetRegion("0-0 w" . GuiWidth . " h" . GuiHeight . " R" . cornerR . "-" . cornerR, MainHwnd)
        lastRegionW := GuiWidth
        lastRegionH := GuiHeight
        lastRegionR := cornerR
    }

    if (ImageKey != "" && CurrentText != "" && hIcon) {
        try GestureIconCtrl.Value := A_IsCompiled ? ("HICON:*" . hIcon) : hIcon
        GestureIconCtrl.Move(iconX, iconY, iconSize, iconSize)
        GestureIconCtrl.Visible := true
        GestureTextCtrl.Move(textX, textYValid, textW, textH)
        GestureTextCtrl.Value := CurrentText
    } else {
        GestureIconCtrl.Visible := false
        GestureTextCtrl.Move(textX, textYInvalid, textW, textH)
        GestureTextCtrl.Value := L("Hint_Invalid")
    }

    if (!IsGestureHintVisible || !DllCall("IsWindowVisible", "Ptr", MainHwnd)) {
        CenterX := Round((A_ScreenWidth - GuiWidth) / 2)
        CenterY := Round((A_ScreenHeight - GuiHeight) / 2)
        GestureHintGui.Show("x" . CenterX . " y" . CenterY . " w" . GuiWidth . " h" . GuiHeight . " NoActivate")
        ; Đảm bảo luôn nổi trên cùng (tránh mất WS_EX_TOPMOST sau khi chạy lâu hoặc qua cửa sổ toàn màn hình)
        GestureHintGui.Opt("+AlwaysOnTop")
        DllCall("SetWindowPos", "Ptr", MainHwnd, "Ptr", -1, "Int", CenterX, "Int", CenterY, "Int", GuiWidth, "Int", GuiHeight, "UInt", 0x0010 | 0x0040)
        IsGestureHintVisible := 1
    }
}

HideGestureHint(*) {
    global IsGestureHintVisible, GestureHintGui
    if (IsObject(GestureHintGui))
        GestureHintGui.Hide()
    IsGestureHintVisible := 0
}

; ========================================================
; QUẢN LÝ NGUỒN & SESSION (CHỐNG LỖI MẤT CHUỘT SAU SLEEP)
; ========================================================
InitPowerAndSessionWatch() {
    EnsureHooksTimeout()
    OnMessage(0x0218, OnPowerBroadcast)
    DllCall("Wtsapi32.dll\WTSRegisterSessionNotification", "Ptr", A_ScriptHwnd, "UInt", 0)
    OnMessage(0x02B1, OnSessionChange)
}

EnsureHooksTimeout() {
    try {
        currentTimeout := RegRead("HKEY_CURRENT_USER\Control Panel\Desktop", "LowLevelHooksTimeout")
        if (currentTimeout = "" || Integer(currentTimeout) < 2000)
            RegWrite("2000", "REG_SZ", "HKEY_CURRENT_USER\Control Panel\Desktop", "LowLevelHooksTimeout")
    } catch {
        try RegWrite("2000", "REG_SZ", "HKEY_CURRENT_USER\Control Panel\Desktop", "LowLevelHooksTimeout")
    }
}

OnPowerBroadcast(wParam, lParam, msg, hwnd) {
    if (wParam = 0x4) {
        SetTimer(CheckGesture, 0)
        HideGestureHint()
    } else if (wParam = 0x7 || wParam = 0x12) {
        SetTimer(RecoverFromSleep, -1000)
    }
    return true
}

OnSessionChange(wParam, lParam, msg, hwnd) {
    global isLocked, hKeyboardHook, hMouseHook

    if (wParam = 0x7) {
        if (IsSet(OnWindowsSessionLocked))
            OnWindowsSessionLocked()
        if (hKeyboardHook) {
            DllCall("UnhookWindowsHookEx", "Ptr", hKeyboardHook)
            hKeyboardHook := 0
        }
        if (hMouseHook) {
            DllCall("UnhookWindowsHookEx", "Ptr", hMouseHook)
            hMouseHook := 0
        }
        DllCall("ClipCursor", "Ptr", 0)
        if (IsSet(DestroyFocusShield))
            DestroyFocusShield(false)
        if (IsSet(ClearLockPowerPolicy))
            ClearLockPowerPolicy()
        else
            DllCall("SetThreadExecutionState", "UInt", 0x80000000)
    } else if (wParam = 0x8) {
        if (IsSet(OnWindowsSessionUnlocked))
            OnWindowsSessionUnlocked()
        SetTimer(RecoverFromSleep, -1000)
    }
}

RecoverFromSleep() {
    global isLocked
    if (A_TickCount < 6000 || isLocked)
        return
    SafeReloadApp()
}

SafeReloadApp() {
    ; Không dùng Reload() hoặc /restart để tránh hộp thoại "Could not close the previous instance" của AHK runtime
    if (HasUIAccessOrAdmin() && !A_IsAdmin) {
        target := A_IsCompiled ? A_ScriptFullPath : A_AhkPath
        args := A_IsCompiled ? "" : ('"' . A_ScriptFullPath . '"')
        try {
            sw := ComObject("Shell.Application").Windows
            _hwnd := Buffer(4, 0)
            desktop := sw.FindWindowSW(0, 0, 8, ComValue(0x4003, _hwnd.Ptr), 1)
            if (desktop) {
                desktop.Document.Application.ShellExecute(target, args, A_ScriptDir, "open", 1)
                ExitApp()
                return
            }
        }
    }
    try {
        if (A_IsCompiled)
            Run('"' . A_ScriptFullPath . '"')
        else
            Run('"' . A_AhkPath . '" "' . A_ScriptFullPath . '"')
    }
    ExitApp()
}

ShowInstallSuccessNotify() {
    MsgBox(L("Install_Success"), "GestureMouse", "Iconi")
}
