#Requires AutoHotkey v2.0
; ExcludedApps.ahk - Quản lý danh sách ứng dụng loại trừ khỏi cử chỉ chuột và cuộn chuột

global ExcludedStores := Map(
    "Gesture", {list: [], map: Map(), count: 0, regKey: "ExcludedApps"},
    "MoveResize", {list: [], map: Map(), count: 0, regKey: "MoveResizeExcludedApps"}
)
global CurrentExcludedContext := "Gesture"
global ExcludedGuiObj := 0
global hExcludedGui := 0          ; HWND của GUI Quản lý ứng dụng loại trừ
global ExListViewCtrl := 0        ; Control ListView
global hExListView := 0           ; HWND của ListView
global SearchComboCtrl := 0       ; Control DropDownList chọn tiến trình
global hSearchCombo := 0          ; HWND của DropDownList
global AllRunningAppsData := []   ; Danh sách cache toàn bộ ứng dụng đang chạy

; Khởi tạo danh sách ứng dụng loại trừ từ Registry cho tất cả ngữ cảnh
InitExcludedApps() {
    global ExcludedStores
    regKey := "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse"
    for ctx, store in ExcludedStores {
        store.list := []
        store.map := Map()
        store.count := 0

        savedApps := ""
        try savedApps := RegRead(regKey, store.regKey)
        if (savedApps != "") {
            Loop Parse savedApps, "|" {
                item := Trim(A_LoopField)
                if (item != "") {
                    itemLower := StrLower(item)
                    if (!store.map.Has(itemLower)) {
                        store.list.Push(itemLower)
                        store.map[itemLower] := 1
                        store.count++
                    }
                }
            }
        }
    }

    ; Bắt thông điệp khi người dùng chọn một mục từ danh sách sổ xuống của ComboBox
    OnMessage(0x0111, ExcludedApps_WM_COMMAND)
}

; Lưu danh sách ứng dụng loại trừ vào Registry theo ngữ cảnh
SaveExcludedApps(ctx := "") {
    global ExcludedStores, CurrentExcludedContext
    if (ctx = "")
        ctx := CurrentExcludedContext
    if (!ExcludedStores.Has(ctx))
        return
    store := ExcludedStores[ctx]

    savedStr := ""
    for _, proc in store.list {
        if (proc != "")
            savedStr .= (savedStr = "" ? "" : "|") . proc
    }
    RegWrite(savedStr, "REG_SZ", "HKEY_CURRENT_USER\Software\TRIAN\GestureMouse", store.regKey)
}

; Kiểm tra xem cửa sổ hiện tại (dưới chuột hoặc active) có thuộc danh sách loại trừ cử chỉ chuột không
IsAppExcluded() {
    global ExcludedStores
    store := ExcludedStores["Gesture"]
    if (!store.count)
        return false

    MouseGetPos(, , &hoverHwnd)
    if (hoverHwnd) {
        try {
            hoverProc := StrLower(WinGetProcessName(hoverHwnd))
            if (hoverProc != "" && store.map.Has(hoverProc))
                return true
        }
    }

    activeHwnd := WinExist("A")
    if (activeHwnd && activeHwnd != hoverHwnd) {
        try {
            activeProc := StrLower(WinGetProcessName(activeHwnd))
            if (activeProc != "" && store.map.Has(activeProc))
                return true
        }
    }

    return false
}

; Kiểm tra cửa sổ dưới con trỏ chuột có thuộc danh sách loại trừ Move & Resize Windows không
IsMoveResizeAppExcluded() {
    global ExcludedStores
    store := ExcludedStores["MoveResize"]
    if (!store.count)
        return false

    MouseGetPos(, , &hoverHwnd)
    if (hoverHwnd) {
        try {
            hoverProc := StrLower(WinGetProcessName(hoverHwnd))
            if (hoverProc != "" && store.map.Has(hoverProc))
                return true
        }
    }
    return false
}

; Hiển thị tooltip thông báo nhẹ nhàng không cần MsgBox
ShowNoticeToolTip(msg) {
    MouseGetPos(&mX, &mY)
    ToolTip(msg, mX + 15, mY + 15)
    SetTimer(() => ToolTip(), -1200)
}

; Gán icon vàng đồng bộ cho cửa sổ GUI
SetExcludedGuiIcon(guiHwnd) {
    if (!guiHwnd)
        return
    if (IsSet(SetGuiYellowIcon) && SetGuiYellowIcon is Func)
        SetGuiYellowIcon(guiHwnd)
}

; Lấy tên ứng dụng thân thiện từ tiêu đề cửa sổ (VD: "Inbox - Google Chrome" -> "Google Chrome")
GetCleanAppName(winTitle, procName) {
    clean := RegExReplace(winTitle, "[\r\n\t|]+", " ")
    clean := Trim(clean)

    lastDash := InStr(clean, " - ", false, -1)
    if (lastDash) {
        candidate := Trim(SubStr(clean, lastDash + 3))
        if (candidate != "" && StrLen(candidate) <= 35)
            return candidate
    }

    if (StrLen(clean) > 35)
        clean := SubStr(clean, 1, 32) . "..."

    if (clean = "") {
        base := RegExReplace(procName, "i)\.exe$", "")
        return Format("{:U}{:L}", SubStr(base, 1, 1), SubStr(base, 2))
    }
    return clean
}

; Quét danh sách các ứng dụng đang chạy
ScanAllRunningApps() {
    global AllRunningAppsData
    AllRunningAppsData := []
    seenProcs := Map()

    for hwnd in WinGetList() {
        try {
            style := WinGetStyle(hwnd)
            if !(style & 0x10000000) ; Chỉ lấy cửa sổ có WS_VISIBLE
                continue

            winTitle := WinGetTitle(hwnd)
            if (winTitle = "")
                continue

            winClass := WinGetClass(hwnd)
            if (winClass ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd|DV2ControlHost|Windows\.UI\.Core\.CoreWindow)$")
                continue

            procName := WinGetProcessName(hwnd)
            if (procName = "" || procName ~= "i)^(GestureMouse.*|AutoHotkey.*)$")
                continue

            procLower := Trim(StrLower(procName))
            if (procLower != "" && !seenProcs.Has(procLower)) {
                seenProcs[procLower] := 1
                appName := GetCleanAppName(winTitle, procLower)
                disp := procLower " - " appName
                AllRunningAppsData.Push({proc: procLower, name: appName, display: disp})
            }
        }
    }

    ; Sắp xếp danh sách theo thứ tự bảng chữ cái A-Z
    sortStr := ""
    for _, item in AllRunningAppsData
        sortStr .= (sortStr = "" ? "" : "`n") . item.proc . "`t" . item.name . "`t" . item.display
    sortStr := Sort(sortStr)
    AllRunningAppsData := []
    Loop Parse sortStr, "`n" {
        if (A_LoopField != "") {
            parts := StrSplit(A_LoopField, "`t")
            if (parts.Length >= 3)
                AllRunningAppsData.Push({proc: parts[1], name: parts[2], display: parts[3]})
        }
    }
}

; Lấy mảng danh sách ứng dụng cho DropDownList
GetRunningProcsComboItems() {
    global AllRunningAppsData
    items := []
    for _, item in AllRunningAppsData
        items.Push(item.display)
    return items
}

; ==============================================================================
; GUI QUẢN LÝ ỨNG DỤNG LOẠI TRỪ (MODAL DIALOG)
; ==============================================================================

OpenExcludedAppsGui(*) {
    ShowExcludedAppsGui("Gesture")
}

OpenMoveResizeExcludedAppsGui(*) {
    ShowExcludedAppsGui("MoveResize")
}

ShowExcludedAppsGui(ctx := "Gesture") {
    global ExcludedGuiObj, hExcludedGui, hSettingsGui, ExListViewCtrl, SearchComboCtrl
    global hExListView, hSearchCombo, CurrentExcludedContext

    if (hExcludedGui && WinExist(hExcludedGui)) {
        if (CurrentExcludedContext = ctx) {
            ExcludedGuiObj.Show()
            WinActivate(hExcludedGui)
            return
        }
        ExcludedGuiObj.Destroy()
        ExcludedGuiObj := 0
        hExcludedGui := 0
    }

    CurrentExcludedContext := ctx
    guiTitle := (ctx = "MoveResize") ? L("Ex_MoveResizeTitle") : L("Ex_Title")

    hasSettings := (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui))
    if (hasSettings)
        DllCall("EnableWindow", "Ptr", hSettingsGui, "Int", 0)

    ScanAllRunningApps()
    comboItems := GetRunningProcsComboItems()

    ownerOpt := hasSettings ? "+Owner" hSettingsGui : ""
    ExcludedGuiObj := Gui(ownerOpt, guiTitle)
    hExcludedGui := ExcludedGuiObj.Hwnd
    SetExcludedGuiIcon(hExcludedGui)
    ExcludedGuiObj.SetFont("s10", "Arial")

    ; 1. Hàng trên đầu
    ExcludedGuiObj.AddText("x15 y14", L("Ex_SelectOrSearch"))
    SearchComboCtrl := ExcludedGuiObj.AddDropDownList("x80 y11 w325 r20", comboItems)
    hSearchCombo := SearchComboCtrl.Hwnd
    SearchComboCtrl.OnEvent("Change", OnComboSelect)

    btnBrowse := ExcludedGuiObj.AddButton("x415 y10 w110 h26", L("Ex_AddBrowse"))
    btnBrowse.OnEvent("Click", BrowseExeFile)

    ; 2. Bảng danh sách tiến trình loại trừ
    ExListViewCtrl := ExcludedGuiObj.AddListView("x15 y45 w510 h260 Grid -Multi", [L("Ex_ColProcess"), L("Ex_ColTitle")])
    hExListView := ExListViewCtrl.Hwnd
    ExListViewCtrl.OnEvent("ItemFocus", (*) => 0)

    ; 3. Hàng dưới cùng
    ExcludedGuiObj.AddText("x15 y318 w390 c777777", L("Ex_DeleteTip"))
    btnRemove := ExcludedGuiObj.AddButton("x435 y313 w90 h28", L("Ex_Remove"))
    btnRemove.OnEvent("Click", RemoveSelectedApp)

    ExcludedGuiObj.OnEvent("Close", CloseExcludedGui)
    ExcludedGuiObj.OnEvent("Escape", CloseExcludedGui)

    HotIfWinActive("ahk_id " hExcludedGui)
    Hotkey("Delete", OnExListViewDelete, "On")
    HotIf()

    RefreshExcludedAppsListView()
    ExcludedGuiObj.Show("AutoSize Center")
    SetExcludedGuiIcon(hExcludedGui)
    ExListViewCtrl.Focus()
}

; Cập nhật dữ liệu vào ListView của cửa sổ loại trừ
RefreshExcludedAppsListView() {
    global ExcludedStores, CurrentExcludedContext, AllRunningAppsData, ExListViewCtrl
    if (!ExListViewCtrl)
        return
    store := ExcludedStores[CurrentExcludedContext]
    ExListViewCtrl.Delete()

    nameMap := Map()
    for _, item in AllRunningAppsData
        nameMap[item.proc] := item.name

    for _, proc in store.list {
        appName := nameMap.Has(proc) ? nameMap[proc] : ""
        if (appName = "") {
            base := RegExReplace(proc, "i)\.exe$", "")
            appName := Format("{:U}{:L}", SubStr(base, 1, 1), SubStr(base, 2))
        }
        ExListViewCtrl.Add("", proc, appName)
    }
    ExListViewCtrl.ModifyCol(1, 180)
    ExListViewCtrl.ModifyCol(2, 305)
}

OnComboSelect(*) {
    OnComboSelEndOk()
}

OnComboSelEndOk() {
    global SearchComboCtrl, ExListViewCtrl
    if (!SearchComboCtrl)
        return
    selItem := Trim(SearchComboCtrl.Text)
    if (selItem != "") {
        SearchComboCtrl.Choose(0)
        if (ExListViewCtrl)
            ExListViewCtrl.Focus()
        ProcessAndAddApp(selItem)
    }
}

AddExcludedProcToCurrentStore(procLower) {
    global ExcludedStores, CurrentExcludedContext, ExListViewCtrl
    store := ExcludedStores[CurrentExcludedContext]

    if (store.map.Has(procLower)) {
        ShowNoticeToolTip(L("Ex_AlreadyAdded"))
        return false
    }

    store.list.Push(procLower)
    store.map[procLower] := 1
    store.count++

    SaveExcludedApps(CurrentExcludedContext)
    RefreshExcludedAppsListView()

    if (ExListViewCtrl) {
        total := ExListViewCtrl.GetCount()
        if (total > 0)
            ExListViewCtrl.Modify(total, "Select Focus Vis")
    }

    ShowNoticeToolTip(L("Ex_AddSuccess") . procLower)
    return true
}

; Xử lý và thêm ứng dụng vào danh sách
ProcessAndAddApp(inputVal) {
    inputVal := Trim(inputVal)
    if (inputVal = "")
        return

    if (InStr(inputVal, " - "))
        procName := Trim(SubStr(inputVal, 1, InStr(inputVal, " - ") - 1))
    else if (InStr(inputVal, "|"))
        procName := Trim(SubStr(inputVal, 1, InStr(inputVal, "|") - 1))
    else
        procName := inputVal

    if (InStr(procName, "\"))
        SplitPath(procName, &procName)

    if (!InStr(procName, "."))
        procName .= ".exe"

    procName := StrLower(procName)
    AddExcludedProcToCurrentStore(procName)
}

; Chọn file .exe từ máy tính
BrowseExeFile(*) {
    selectedPath := FileSelect(3, , L("Ex_AddBrowse"), "Executable Files (*.exe)")
    if (selectedPath = "")
        return

    SplitPath(selectedPath, &fileName)
    AddExcludedProcToCurrentStore(StrLower(fileName))
}

; Xóa trực tiếp một hàng và tự động chọn hàng kế tiếp
RemoveRowDirectly(rowIndex) {
    global ExcludedStores, CurrentExcludedContext, ExListViewCtrl
    if (!rowIndex || !ExListViewCtrl)
        return

    store := ExcludedStores[CurrentExcludedContext]
    procName := ExListViewCtrl.GetText(rowIndex, 1)
    if (procName = "")
        return

    procLower := StrLower(procName)
    newArr := []
    for _, item in store.list {
        if (item != procLower)
            newArr.Push(item)
    }
    store.list := newArr
    if (store.map.Has(procLower))
        store.map.Delete(procLower)
    store.count := store.list.Length

    SaveExcludedApps(CurrentExcludedContext)
    RefreshExcludedAppsListView()
    ShowNoticeToolTip(L("Ex_RemoveSuccess") . procLower)

    totalRows := ExListViewCtrl.GetCount()
    if (totalRows > 0) {
        nextRow := (rowIndex <= totalRows) ? rowIndex : totalRows
        ExListViewCtrl.Modify(nextRow, "Select Focus Vis")
    }
}

; Nút Xóa hàng đang chọn ở footer
RemoveSelectedApp(*) {
    global ExListViewCtrl
    if (!ExListViewCtrl)
        return
    selectedRow := ExListViewCtrl.GetNext(0, "Focused")
    if (!selectedRow)
        selectedRow := ExListViewCtrl.GetNext(0)
    if (selectedRow)
        RemoveRowDirectly(selectedRow)
}

; Bắt phím Delete trên ListView
OnExListViewDelete(*) {
    global ExcludedGuiObj, ExListViewCtrl, hExListView
    if (!ExcludedGuiObj)
        return
    focusedCtrl := ExcludedGuiObj.FocusedCtrl
    if (focusedCtrl && (focusedCtrl == ExListViewCtrl || focusedCtrl.Hwnd = hExListView)) {
        RemoveSelectedApp()
    } else {
        Send("{Delete}")
    }
}

; Đóng GUI ExcludedApps và mở lại tương tác cho cửa sổ Settings cha
CloseExcludedGui(*) {
    global ExcludedGuiObj, hExcludedGui, hSettingsGui, ExListViewCtrl, hExListView, SearchComboCtrl, hSearchCombo

    if (!hExcludedGui)
        return

    try {
        HotIfWinActive("ahk_id " hExcludedGui)
        Hotkey("Delete", , "Off")
        HotIf()
    }

    if (IsSet(hSettingsGui) && hSettingsGui && WinExist(hSettingsGui)) {
        DllCall("EnableWindow", "Ptr", hSettingsGui, "Int", 1)
        WinActivate(hSettingsGui)
    }

    if (ExcludedGuiObj)
        ExcludedGuiObj.Destroy()
    ExcludedGuiObj := 0
    hExcludedGui := 0
    ExListViewCtrl := 0
    hExListView := 0
    SearchComboCtrl := 0
    hSearchCombo := 0
}

; ==============================================================================
; WINDOWS MESSAGES
; ==============================================================================

ExcludedApps_WM_COMMAND(wParam, lParam, msg, hwnd) {
    global hSearchCombo
    if (hSearchCombo && lParam = hSearchCombo) {
        code := (wParam >> 16) & 0xFFFF
        if (code = 9) { ; CBN_SELENDOK
            SetTimer(OnComboSelEndOk, -20)
        }
    }
}
