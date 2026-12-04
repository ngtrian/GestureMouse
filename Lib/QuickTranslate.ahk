; ========================================================
; QuickTranslate.ahk - Popup Dịch nhanh (WebView2 + Google Translate)
; ========================================================

; ========================================================
; POPUP DỊCH NHANH MINI (WEBVIEW2 + GOOGLE TRANSLATE)
; ========================================================
TR_CalcInitialSize(srcText) {
    t := Trim(srcText, " `t`r`n")
    len := StrLen(t)
    hasNewline := InStr(t, "`n") > 0
    if (len <= 40 && !hasNewline)
        return { w: 560, h: 320 }
    if (len <= 180 && !hasNewline)
        return { w: 620, h: 360 }
    return { w: 680, h: 400 }
}


global TR_LastX := -1
global TR_LastY := -1
global TR_WasMoved := false

ToggleQuickTranslatePopup() {
    global TR_IsVisible
    if (TR_IsVisible)
        HideQuickTranslatePopup()
    else
        ShowQuickTranslatePopup("")
}

ShowQuickTranslatePopup(srcText) {
    global GM_IsWorkerUI
    if (!GM_IsWorkerUI) {
        WorkerIPC_SendToUI("SHOW_TRANSLATE", srcText)
        return
    }
    _QuickTranslate_ShowLocal(srcText)
}

_QuickTranslate_ShowLocal(srcText) {
    global TR_Gui, TR_Hwnd, TR_BodyHost, TR_WV, TR_WebReady, TR_IsVisible
    global TR_SourceText, TR_TargetLang, TR_IsDark, TR_UserResized
    global TR_LastX, TR_LastY, TR_WasMoved

    TR_SourceText := srcText
    if (TR_TargetLang = "")
        TR_TargetLang := "vi"
    TR_UserResized := false
    TR_WasMoved := false

    isDark := IsSet(ResolveSettingsIsDark) ? ResolveSettingsIsDark() : false
    TR_IsDark := isDark
    bgArgb := isDark ? 0xFF1E2028 : 0xFFFFFFFF

    sz := TR_CalcInitialSize(srcText)
    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt.Ptr)
    mx := NumGet(pt, 0, "Int")
    my := NumGet(pt, 4, "Int")
    MonitorGetWorkArea(, &waL, &waT, &waR, &waB)
    w := Min(sz.w, Max(520, waR - waL - 20))
    h := Min(sz.h, Max(300, waB - waT - 20))
    if (Trim(srcText, " `t`r`n") = "") {
        if (TR_LastX >= waL && TR_LastX <= waR - 100 && TR_LastY >= waT && TR_LastY <= waB - 80) {
            px := TR_LastX
            py := TR_LastY
        } else {
            px := waL + ((waR - waL - w) // 2)
            py := waT + ((waB - waT - h) // 2)
        }
    } else {
        px := Min(Max(mx - (w // 2), waL + 10), waR - w - 10)
        py := my + 18
        if (py + h > waB - 10)
            py := Max(waT + 10, my - h - 18)
    }

    if (IsObject(TR_Gui) && TR_Hwnd && DllCall("IsWindow", "Ptr", TR_Hwnd)) {
        TR_Gui.BackColor := isDark ? "1E2028" : "FFFFFF"
        try TR_BodyHost.Opt("Background" . (isDark ? "1E2028" : "FFFFFF"))
        try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)
        if (IsObject(TR_WV))
            TR_WV.SetVisible(true)
        TR_Gui.Show("x" . px . " y" . py . " w" . w . " h" . h)
        WinActivate("ahk_id " . TR_Hwnd)
        if (IsObject(TR_WV))
            TR_WV.Focus()
        TR_IsVisible := true
        SetTimer(CheckTranslatePopupFocus, 90)
        if (TR_WebReady)
            RunQuickTranslateAndPush()
        return
    }

    TR_WebReady := false
    g := Gui("+AlwaysOnTop -Caption +Resize +ToolWindow +MinSize520x300", L("QT_TransTitle"))
    g.MarginX := 0
    g.MarginY := 0
    g.BackColor := isDark ? "1E2028" : "FFFFFF"
    g.OnEvent("Size", OnTranslatePopupSize)
    g.OnEvent("Close", (*) => HideQuickTranslatePopup())
    g.OnEvent("Escape", (*) => HideQuickTranslatePopup())
    TR_Gui := g
    TR_Hwnd := g.Hwnd

    TR_BodyHost := g.AddText("x3 y3 w" . (w - 6) . " h" . (h - 6) . " Background" . (isDark ? "1E2028" : "FFFFFF"), "")
    g.Show("x" . px . " y" . py . " w" . w . " h" . h)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", TR_Hwnd, "UInt", 34, "Int*", isDark ? 0x003B342E : 0x00E2E8F0, "UInt", 4)

    TR_IsVisible := true
    try {
        TR_WV := WebView2Host(TR_BodyHost, "", OnTranslateWebReady, bgArgb)
        TR_WV.OnMessage := OnTranslateWebMessage
    }
    SetTimer(CheckTranslatePopupFocus, 90)
}

OnTranslatePopupSize(guiObj, minMax, width, height) {
    global TR_BodyHost, TR_WV, TR_LastW, TR_LastH, TR_AutoSizing, TR_UserResized
    if (minMax = -1)
        return
    if (!TR_AutoSizing && (width >= 300 || height >= 140))
        TR_UserResized := true
    if (width >= 300)
        TR_LastW := width
    if (height >= 140)
        TR_LastH := height
    if (IsObject(TR_BodyHost)) {
        TR_BodyHost.Move(3, 3, Max(1, width - 6), Max(1, height - 6))
        if (IsObject(TR_WV))
            TR_WV.Resize()
    }
}

OnTranslateWebReady(wv) {
    wv.NavigateToString(GetTranslatePopupHtml())
}

OnTranslateWebMessage(jsonStr) {
    global TR_WebReady, TR_SourceLang, TR_DetectedLang, TR_TargetLang, TR_AutoSaveLang
    global TR_SourceText, TR_Hwnd, TR_Pinned, TR_UserResized, TR_AutoSizing, TR_WV, TR_WasMoved
    action := SN_ExtractRawJsonStr(jsonStr, "action")
    switch action {
        case "ready":
            TR_WebReady := true
            if (IsObject(TR_WV))
                TR_WV.Focus()
            RunQuickTranslateAndPush()
        case "setLang":
            sl := SN_ExtractRawJsonStr(jsonStr, "sl")
            tl := SN_ExtractRawJsonStr(jsonStr, "tl")
            if (sl != "")
                TR_SourceLang := sl
            if (tl != "")
                TR_TargetLang := tl
            if (TR_AutoSaveLang)
                SaveTranslatePrefs()
            RunQuickTranslateAndPush()
        case "swapLang":
            curSrc := (TR_SourceLang = "auto") ? (TR_DetectedLang != "" ? TR_DetectedLang : "en") : TR_SourceLang
            oldTarget := TR_TargetLang
            TR_SourceLang := oldTarget
            TR_TargetLang := curSrc
            curDstText := SN_ExtractRawJsonStr(jsonStr, "dstText")
            if (curDstText != "")
                TR_SourceText := curDstText
            if (TR_AutoSaveLang)
                SaveTranslatePrefs()
            RunQuickTranslateAndPush()
        case "retranslate":
            enc := SN_ExtractRawJsonStr(jsonStr, "textEnc")
            newTxt := (enc != "") ? QT_UrlDecode(enc) : SN_ExtractRawJsonStr(jsonStr, "text")
            if (Trim(newTxt, " `t`r`n") != "") {
                TR_SourceText := newTxt
                RunQuickTranslateAndPush(false, true)
            } else {
                TR_SourceText := ""
            }
        case "toggleAutoSaveLang":
            TR_AutoSaveLang := !TR_AutoSaveLang
            SaveTranslatePrefs()
            RunQuickTranslateAndPush(true)
        case "saveDefaultLang":
            SaveTranslatePrefs()
            RunQuickTranslateAndPush(true)
        case "togglePin":
            TR_Pinned := !TR_Pinned
            RunQuickTranslateAndPush(true)
        case "requestPaste":
            PostWebCtxPaste(TR_WV)
        case "showCtxMenu":
            kind := SN_ExtractRawJsonStr(jsonStr, "kind")
            hasSel := JsonGetBool(jsonStr, "hasSel")
            hasVal := JsonGetBool(jsonStr, "hasVal")
            ShowWebCtxMenu(TR_WV, kind, hasSel, hasVal, false)
        case "autoHeight":
            if (TR_UserResized || !TR_Hwnd)
                return
            targetH := Round(Clamp(JsonGetInt(jsonStr, "height", 320), 320, 520) * (A_ScreenDPI / 96.0))
            rc := Buffer(16, 0)
            if (DllCall("GetWindowRect", "Ptr", TR_Hwnd, "Ptr", rc.Ptr)) {
                cw := NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
                ch := NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
                if (Abs(ch - targetH) > 4) {
                    TR_AutoSizing := true
                    DllCall("SetWindowPos", "Ptr", TR_Hwnd, "Ptr", 0, "Int", 0, "Int", 0, "Int", cw, "Int", targetH, "UInt", 0x0016)
                    TR_AutoSizing := false
                }
            }
        case "dragWindow":
            if (TR_Hwnd) {
                TR_WasMoved := true
                DllCall("ReleaseCapture")
                PostMessage(0x0112, 0xF012, 0, , "ahk_id " . TR_Hwnd)
            }
        case "saveToNote":
            enc := SN_ExtractRawJsonStr(jsonStr, "textEnc")
            noteTxt := (enc != "") ? QT_UrlDecode(enc) : SN_ExtractRawJsonStr(jsonStr, "text")
            if (Trim(noteTxt, " `t`r`n") != "" && IsSet(AppendToStickyNote))
                AppendToStickyNote(noteTxt)
        case "copyTrans":
            txt := SN_ExtractRawJsonStr(jsonStr, "text")
            if (txt != "")
                A_Clipboard := txt
        case "openWeb":
            q := QT_UrlEncode(TR_SourceText)
            try Run("https://translate.google.com/?sl=" . TR_SourceLang . "&tl=" . TR_TargetLang . "&text=" . q . "&op=translate")
            HideQuickTranslatePopup()
        case "close":
            HideQuickTranslatePopup()
    }
}

RunQuickTranslateAndPush(pinOnly := false, skipSrcOverwrite := false) {
    global TR_WV, TR_WebReady, TR_SourceText, TR_SourceLang, TR_DetectedLang, TR_TargetLang, TR_AutoSaveLang, TR_Pinned, TR_IsDark
    static lastTranslated := "", lastOk := true
    if (!TR_WebReady || !IsObject(TR_WV))
        return

    buildPayload(transStr, isLoading, isErr) {
        return '{"type":"trans"'
            . ',"dark":' . (TR_IsDark ? "true" : "false")
            . ',"pinned":' . (TR_Pinned ? "true" : "false")
            . ',"autoSaveLang":' . (TR_AutoSaveLang ? "true" : "false")
            . ',"skipSrc":' . (skipSrcOverwrite ? "true" : "false")
            . ',"sl":"' . EscapeJsonStr(TR_SourceLang) . '"'
            . ',"detectedSl":"' . EscapeJsonStr(TR_DetectedLang) . '"'
            . ',"tl":"' . EscapeJsonStr(TR_TargetLang) . '"'
            . ',"source":"' . EscapeJsonStr(TR_SourceText) . '"'
            . ',"translated":"' . EscapeJsonStr(transStr) . '"'
            . ',"loading":' . (isLoading ? "true" : "false")
            . ',"error":' . (isErr ? "true" : "false")
            . ',"autoLabel":"' . EscapeJsonStr(L("QT_TransAuto")) . '"'
            . ',"swapTip":"' . EscapeJsonStr(L("QT_TransSwapTip")) . '"'
            . ',"pinTip":"' . EscapeJsonStr(L("QT_TransPinTip")) . '"'
            . ',"moreTip":"' . EscapeJsonStr(L("QT_TransMoreTip")) . '"'
            . ',"autoSaveLabel":"' . EscapeJsonStr(L("QT_TransAutoSaveLang")) . '"'
            . ',"saveNowLabel":"' . EscapeJsonStr(L("QT_TransSaveLangNow")) . '"'
            . ',"savedToastLabel":"' . EscapeJsonStr(L("QT_TransSavedLangToast")) . '"'
            . ',"openWebLabel":"' . EscapeJsonStr(L("QT_TransOpenWeb")) . '"'
            . ',"copiedLabel":"' . EscapeJsonStr(L("QT_TransCopied")) . '"'
            . ',"speakSrcLabel":"' . EscapeJsonStr(L("QT_TransSpeakSrc")) . '"'
            . ',"speakDstLabel":"' . EscapeJsonStr(L("QT_TransSpeakDst")) . '"'
            . ',"ctxCut":"' . EscapeJsonStr(L("SN_CtxCut")) . '"'
            . ',"ctxCopy":"' . EscapeJsonStr(L("SN_CtxCopy")) . '"'
            . ',"ctxPaste":"' . EscapeJsonStr(L("SN_CtxPaste")) . '"'
            . ',"ctxSelectAll":"' . EscapeJsonStr(L("SN_CtxSelectAll")) . '"'
            . ',"srcPlaceholder":"' . EscapeJsonStr(L("QT_TransSrcPlaceholder")) . '"'
            . ',"clearTip":"' . EscapeJsonStr(L("QT_TransClearTip")) . '"'
            . ',"saveNoteTip":"' . EscapeJsonStr(L("QT_TransSaveNoteTip")) . '"'
            . ',"savedNoteToast":"' . EscapeJsonStr(L("QT_TransSavedNoteToast")) . '"'
            . '}'
    }

    if (pinOnly) {
        try TR_WV.PostWebMessageAsJson(buildPayload(lastOk ? lastTranslated : L("QT_TransError"), false, !lastOk))
        return
    }

    if (Trim(TR_SourceText, " `t`r`n") = "") {
        lastTranslated := ""
        lastOk := true
        try TR_WV.PostWebMessageAsJson(buildPayload("", false, false))
        return
    }

    try TR_WV.PostWebMessageAsJson(buildPayload(L("QT_TransLoading"), true, false))

    static transSeq := 0
    transSeq += 1
    mySeq := transSeq
    FetchGoogleTranslateAsync(TR_SourceText, TR_SourceLang, TR_TargetLang, (res) => (
        (mySeq = transSeq && TR_WebReady && IsObject(TR_WV)) ? (
            (res.ok && res.detectedSl != "" ? TR_DetectedLang := res.detectedSl : ""),
            lastTranslated := res.text,
            lastOk := res.ok,
            TryPostTranslateResult(TR_WV, buildPayload(res.ok ? res.text : L("QT_TransError"), false, !res.ok))
        ) : 0
    ))
}

TryPostTranslateResult(wv, payload) {
    try wv.PostWebMessageAsJson(payload)
}

FetchGoogleTranslateAsync(srcText, srcLang, targetLang, callback) {
    url := "https://translate.googleapis.com/translate_a/single?client=gtx&sl=" . srcLang . "&tl=" . targetLang . "&dt=t&q=" . QT_UrlEncode(srcText)
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(4000, 4000, 4000, 6000)
        req.Open("GET", url, true)
        req.SetRequestHeader("User-Agent", "Mozilla/5.0")
        req.Send()
    } catch {
        callback({ ok: false, text: "", detectedSl: "" })
        return
    }

    startTick := A_TickCount
    pollFn := ""
    pollFn := (*) => QT_PollTranslateResponse(req, startTick, callback, pollFn)
    SetTimer(pollFn, 35)
}

QT_PollTranslateResponse(req, startTick, callback, pollFn) {
    try {
        ready := req.WaitForResponse(0)
        if (!ready) {
            if (A_TickCount - startTick >= 6500) {
                SetTimer(pollFn, 0)
                try req.Abort()
                callback({ ok: false, text: "", detectedSl: "" })
            }
            return
        }

        SetTimer(pollFn, 0)
        if (req.Status != 200) {
            callback({ ok: false, text: "", detectedSl: "" })
            return
        }

        stream := ComObject("ADODB.Stream")
        stream.Type := 1
        stream.Open()
        stream.Write(req.ResponseBody)
        stream.Position := 0
        stream.Type := 2
        stream.Charset := "utf-8"
        rawJson := stream.ReadText()
        stream.Close()

        parsed := QT_ParseTranslateResponse(rawJson)
        if (parsed.text != "") {
            callback({ ok: true, text: parsed.text, detectedSl: parsed.detectedSl })
            return
        }
    } catch {
        SetTimer(pollFn, 0)
    }
    callback({ ok: false, text: "", detectedSl: "" })
}

QT_ParseTranslateResponse(rawJson) {
    out := ""
    detectedSl := ""
    depth := 0
    inStr := false
    esc := false
    gotFirstInPair := false
    curSeg := ""
    readingFirst := false
    len := StrLen(rawJson)
    i := 1
    while (i <= len) {
        ch := SubStr(rawJson, i, 1)
        if (inStr) {
            if (esc) {
                switch ch {
                    case "n": curSeg .= "`n"
                    case "r": curSeg .= "`r"
                    case "t": curSeg .= "`t"
                    case '"': curSeg .= '"'
                    case "\": curSeg .= "\"
                    case "/": curSeg .= "/"
                    case "u":
                        hex := SubStr(rawJson, i + 1, 4)
                        if (StrLen(hex) = 4 && RegExMatch(hex, "i)^[0-9a-f]{4}$")) {
                            curSeg .= Chr(Integer("0x" . hex))
                            i += 4
                        }
                    default: curSeg .= ch
                }
                esc := false
            } else if (ch = "\") {
                esc := true
            } else if (ch = '"') {
                inStr := false
                if (readingFirst) {
                    out .= curSeg
                    readingFirst := false
                    gotFirstInPair := true
                }
            } else if (readingFirst) {
                curSeg .= ch
            }
        } else {
            if (ch = "[") {
                depth += 1
                if (depth = 3)
                    gotFirstInPair := false
            } else if (ch = "]") {
                if (depth = 2) {
                    rest := SubStr(rawJson, i + 1, 64)
                    if RegExMatch(rest, ',\s*null\s*,\s*"([^"]+)"', &dm)
                        detectedSl := dm[1]
                    break
                }
                depth -= 1
            } else if (ch = '"') {
                inStr := true
                if (depth = 3 && !gotFirstInPair) {
                    readingFirst := true
                    curSeg := ""
                }
            }
        }
        i += 1
    }
    return { text: out, detectedSl: detectedSl }
}

CheckTranslatePopupFocus() {
    global TR_IsVisible, TR_Hwnd, TR_Pinned, QT_CtxMenuOpen
    if (!TR_IsVisible || !TR_Hwnd) {
        SetTimer(CheckTranslatePopupFocus, 0)
        return
    }
    if (TR_Pinned || QT_CtxMenuOpen)
        return
    fg := DllCall("GetForegroundWindow", "Ptr")
    if (fg != TR_Hwnd && !DllCall("IsChild", "Ptr", TR_Hwnd, "Ptr", fg))
        HideQuickTranslatePopup()
}

HideQuickTranslatePopup(*) {
    global TR_Gui, TR_Hwnd, TR_WV, TR_IsVisible, TR_LastW, TR_LastH, TR_LastX, TR_LastY, TR_WasMoved
    SetTimer(CheckTranslatePopupFocus, 0)
    if (TR_Hwnd && DllCall("IsWindow", "Ptr", TR_Hwnd)) {
        rc := Buffer(16, 0)
        if (DllCall("GetWindowRect", "Ptr", TR_Hwnd, "Ptr", rc.Ptr)) {
            wl := NumGet(rc, 0, "Int"), wt := NumGet(rc, 4, "Int")
            w := NumGet(rc, 8, "Int") - wl
            h := NumGet(rc, 12, "Int") - wt
            if (TR_WasMoved) {
                TR_LastX := wl
                TR_LastY := wt
            }
            if (w >= 300)
                TR_LastW := w
            if (h >= 180)
                TR_LastH := h
            SaveTranslatePrefs()
        }
    }
    if (IsObject(TR_WV)) {
        try TR_WV.PostWebMessageAsJson('{"type":"stopAudio"}')
        TR_WV.SetVisible(false)
    }
    if (IsObject(TR_Gui))
        TR_Gui.Hide()
    TR_IsVisible := false
}

GetTranslatePopupHtml() {
    return '
(
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<style>
:root {
  --bg: #ffffff;
  --card: #f8fafc;
  --border: #e2e8f0;
  --text: #0f172a;
  --muted: #64748b;
  --accent: #2563eb;
  --accent-bg: rgba(37, 99, 235, 0.10);
  --hover: rgba(15, 23, 42, 0.08);
  --danger: #ef4444;
}
[data-theme="dark"] {
  --bg: #1e2028;
  --card: #252834;
  --border: #333846;
  --text: #f1f5f9;
  --muted: #94a3b8;
  --accent: #38bdf8;
  --accent-bg: rgba(56, 189, 248, 0.14);
  --hover: rgba(255, 255, 255, 0.09);
  --danger: #f87171;
}
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body {
  height: 100%;
  background: var(--bg);
  color: var(--text);
  font-family: "Segoe UI", system-ui, sans-serif;
  overflow: hidden;
}
.wrap {
  height: 100%;
  display: flex;
  flex-direction: column;
  padding: 8px 10px 10px 10px;
  gap: 7px;
}
.hdr {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 6px;
  flex-shrink: 0;
  cursor: move;
  user-select: none;
}
.hdr-left {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  font-weight: 600;
  flex: 1;
  min-width: 0;
  overflow: hidden;
}
.lang-sel {
  border: 1px solid var(--border);
  background: var(--card);
  color: var(--accent);
  font-family: inherit;
  font-size: 11px;
  font-weight: 600;
  padding: 2px 5px;
  border-radius: 7px;
  cursor: pointer;
  outline: none;
  max-width: 96px;
  min-width: 0;
  text-overflow: ellipsis;
}
.lang-sel option {
  background: var(--bg);
  color: var(--text);
}
.swap-btn {
  border: none;
  background: transparent;
  color: var(--muted);
  width: 22px;
  height: 22px;
  border-radius: 6px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  flex-shrink: 0;
}
.swap-btn:hover { background: var(--hover); color: var(--text); }
.swap-btn svg { width: 13px; height: 13px; }
.hdr-actions {
  display: flex;
  align-items: center;
  gap: 2px;
  flex-shrink: 0;
}
.icon-btn {
  border: none;
  background: transparent;
  color: var(--muted);
  height: 24px;
  padding: 0 6px;
  border-radius: 6px;
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-family: inherit;
  font-size: 11px;
  cursor: pointer;
}
.icon-btn:hover { background: var(--hover); color: var(--text); }
.icon-btn.active { background: var(--accent-bg); color: var(--accent); }
.icon-btn svg { width: 13px; height: 13px; flex-shrink: 0; }
.box-wrap {
  position: relative;
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 8px;
  display: flex;
  flex-direction: column;
  min-height: 0;
}
.src-wrap {
  max-height: 40%;
  flex-shrink: 0;
}
.dst-wrap {
  flex: 1;
}
.box {
  padding: 8px 34px 8px 10px;
  font-size: 12px;
  line-height: 1.45;
  overflow-y: auto;
  word-break: break-word;
  white-space: pre-wrap;
  height: 100%;
}
.box::-webkit-scrollbar { width: 5px; }
.box::-webkit-scrollbar-track { background: transparent; }
.box::-webkit-scrollbar-thumb { background: rgba(148, 163, 184, 0.35); border-radius: 999px; }
.src-box {
  width: 100%;
  padding-right: 58px;
  border: none;
  outline: none;
  resize: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  min-height: 36px;
}
.dst-box {
  color: var(--text);
  font-size: 13px;
}
.dst-box.loading { color: var(--muted); font-style: italic; }
.dst-box.error { color: var(--danger); }
.more-menu, .ctx-menu {
  position: fixed;
  min-width: 170px;
  background: var(--bg);
  border: 1px solid var(--border);
  border-radius: 8px;
  box-shadow: 0 8px 22px rgba(0,0,0,0.22);
  padding: 4px;
  z-index: 90;
  display: none;
  flex-direction: column;
  gap: 2px;
}
.more-menu.open, .ctx-menu.open { display: flex; }
.menu-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 11.5px;
  padding: 6px 9px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  cursor: pointer;
  text-align: left;
}
.menu-item:hover { background: var(--hover); }
.menu-check { color: var(--accent); font-weight: 700; }
.box-clear-btn {
  position: absolute;
  top: 5px;
  right: 32px;
  width: 22px;
  height: 22px;
  border: none;
  border-radius: 5px;
  background: transparent;
  color: var(--muted);
  display: none;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  font-size: 14px;
  line-height: 1;
  opacity: 0.72;
}
.src-wrap.has-val .box-clear-btn { display: inline-flex; }
.box-clear-btn:hover { background: var(--hover); color: var(--text); opacity: 1; }
.box-speak-btn {
  position: absolute;
  top: 5px;
  right: 8px;
  width: 22px;
  height: 22px;
  border: none;
  border-radius: 6px;
  background: transparent;
  color: var(--muted);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  opacity: 0.7;
  transition: opacity 0.12s ease, background-color 0.12s ease, color 0.12s ease;
}
.box-wrap:hover .box-speak-btn,
.box-speak-btn.active { opacity: 1; }
.box-speak-btn:hover { background: var(--hover); color: var(--text); }
.box-speak-btn.active { background: var(--accent-bg); color: var(--accent); }
.box-speak-btn svg { width: 13px; height: 13px; }
</style>
</head>
<body>
<div class="wrap">
  <div class="hdr" id="dragHdr">
    <div class="hdr-left">
      <select class="lang-sel" id="selSrcLang">
        <option value="auto" id="optAuto">Tự động</option>
        <option value="vi">Tiếng Việt</option>
        <option value="en">English</option>
        <option value="zh-CN">中文 (简体)</option>
        <option value="zh-TW">中文 (繁體)</option>
        <option value="ja">日本語</option>
        <option value="ko">한국어</option>
        <option value="fr">Français</option>
        <option value="de">Deutsch</option>
        <option value="es">Español</option>
        <option value="th">ไทย</option>
        <option value="ru">Русский</option>
      </select>
      <button type="button" class="swap-btn" id="btnSwap" title="Swap">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"><polyline points="17 1 21 5 17 9"/><path d="M3 11V9a4 4 0 0 1 4-4h14"/><polyline points="7 23 3 19 7 15"/><path d="M21 13v2a4 4 0 0 1-4 4H3"/></svg>
      </button>
      <select class="lang-sel" id="selLang">
        <option value="vi">Tiếng Việt</option>
        <option value="en">English</option>
        <option value="zh-CN">中文 (简体)</option>
        <option value="zh-TW">中文 (繁體)</option>
        <option value="ja">日本語</option>
        <option value="ko">한국어</option>
        <option value="fr">Français</option>
        <option value="de">Deutsch</option>
        <option value="es">Español</option>
        <option value="th">ไทย</option>
        <option value="ru">Русский</option>
      </select>
    </div>
    <div class="hdr-actions">
      <button type="button" class="icon-btn" id="btnPin" title="Pin">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 17v5"/><path d="M9 10.76a2 2 0 0 1-1.11 1.79l-1.78.9A2 2 0 0 0 5 15.24V16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1v-.76a2 2 0 0 0-1.11-1.79l-1.78-.9A2 2 0 0 1 15 10.76V7a1 1 0 0 1 1-1 2 2 0 0 0 0-4H8a2 2 0 0 0 0 4 1 1 0 0 1 1 1z"/></svg>
      </button>
      <button type="button" class="icon-btn" id="btnNote" title="Save to Note">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3.5" y="4" width="13.5" height="15.8" rx="2.5"/><line x1="6.8" y1="9" x2="13.6" y2="9"/><line x1="6.8" y1="13" x2="12" y2="13"/><line x1="17" y1="17.5" x2="22.6" y2="17.5"/><line x1="19.8" y1="14.7" x2="19.8" y2="20.3"/></svg>
      </button>
      <button type="button" class="icon-btn" id="btnCopy">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>
        <span id="lblCopy"></span>
      </button>
      <button type="button" class="icon-btn" id="btnWeb" title="Open web">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/></svg>
      </button>
      <button type="button" class="icon-btn" id="btnMore" title="Options">
        <svg viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/></svg>
      </button>
      <button type="button" class="icon-btn" id="btnClose">&times;</button>
    </div>
  </div>
  <div class="box-wrap src-wrap" id="srcWrap">
    <textarea class="box src-box" id="srcBox" rows="1" spellcheck="false"></textarea>
    <button type="button" class="box-clear-btn" id="btnClearSrc" title="Clear">&times;</button>
    <button type="button" class="box-speak-btn" id="btnSpeakSrc" title="Listen">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><path d="M15.54 8.46a5 5 0 0 1 0 7.07"/><path d="M19.07 4.93a10 10 0 0 1 0 14.14"/></svg>
    </button>
  </div>
  <div class="box-wrap dst-wrap">
    <div class="box dst-box" id="dstBox"></div>
    <button type="button" class="box-speak-btn" id="btnSpeakDst" title="Listen">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polygon points="11 5 6 9 2 9 2 15 6 15 11 19 11 5"/><path d="M15.54 8.46a5 5 0 0 1 0 7.07"/><path d="M19.07 4.93a10 10 0 0 1 0 14.14"/></svg>
    </button>
  </div>
</div>
<div class="more-menu" id="moreMenu">
  <button type="button" class="menu-item" id="miAutoSave"><span id="lblAutoSave">Auto-save target</span><span class="menu-check" id="chkAutoSave">✓</span></button>
  <button type="button" class="menu-item" id="miSaveNow"><span id="lblSaveNow">Save current target</span></button>
</div>
<script>
const post = (obj) => window.chrome?.webview?.postMessage(obj);
const dragHdr = document.getElementById("dragHdr");
const selSrcLang = document.getElementById("selSrcLang");
const optAuto = document.getElementById("optAuto");
const btnSwap = document.getElementById("btnSwap");
const selLang = document.getElementById("selLang");
const btnPin = document.getElementById("btnPin");
const btnNote = document.getElementById("btnNote");
const srcWrap = document.getElementById("srcWrap");
const btnClearSrc = document.getElementById("btnClearSrc");
const btnSpeakSrc = document.getElementById("btnSpeakSrc");
const btnSpeakDst = document.getElementById("btnSpeakDst");
const btnCopy = document.getElementById("btnCopy");
const lblCopy = document.getElementById("lblCopy");
const btnWeb = document.getElementById("btnWeb");
const btnMore = document.getElementById("btnMore");
const btnClose = document.getElementById("btnClose");
const srcBox = document.getElementById("srcBox");
const dstBox = document.getElementById("dstBox");
const moreMenu = document.getElementById("moreMenu");
const miAutoSave = document.getElementById("miAutoSave");
const lblAutoSave = document.getElementById("lblAutoSave");
const chkAutoSave = document.getElementById("chkAutoSave");
const miSaveNow = document.getElementById("miSaveNow");
const lblSaveNow = document.getElementById("lblSaveNow");

let curSource = "";
let curTranslated = "";
let curSrcLang = "auto";
let curDetectedSl = "en";
let curTargetLang = "vi";
let copiedLabel = "Copied";
let savedNoteToast = "Saved to Note";
let savedToastLabel = "Saved";
let curAudio = null;
let speakingRole = "";
let retransTimer = null;
let pendingCtxEl = null;
let pendingCtxSel = "";

function closeMenus() {
  moreMenu.classList.remove("open");
}

document.addEventListener("click", (e) => {
  if (!e.target.closest("#moreMenu") && !e.target.closest("#btnMore")) moreMenu.classList.remove("open");
});

btnMore.addEventListener("click", (e) => {
  e.stopPropagation();
  const r = btnMore.getBoundingClientRect();
  moreMenu.style.top = (r.bottom + 4) + "px";
  moreMenu.style.right = Math.max(6, window.innerWidth - r.right) + "px";
  moreMenu.classList.toggle("open");
});
miAutoSave.addEventListener("click", () => {
  closeMenus();
  post({ action: "toggleAutoSaveLang" });
});
miSaveNow.addEventListener("click", () => {
  closeMenus();
  post({ action: "saveDefaultLang" });
  lblCopy.textContent = savedToastLabel;
  setTimeout(() => { lblCopy.textContent = ""; }, 1200);
});

function resizeSrcBox() {
  srcBox.style.height = "auto";
  srcBox.style.height = Math.min(110, Math.max(36, srcBox.scrollHeight)) + "px";
}

function fitPopupHeight() {
  resizeSrcBox();
  const srcH = srcBox.parentElement.offsetHeight || 48;
  const dstH = Math.max(44, dstBox.scrollHeight + 4);
  const desired = Math.max(320, Math.min(520, 44 + srcH + dstH + 22));
  post({ action: "autoHeight", height: desired });
}

srcBox.addEventListener("input", () => {
  curSource = srcBox.value;
  srcWrap.classList.toggle("has-val", curSource.length > 0);
  resizeSrcBox();
  clearTimeout(retransTimer);
  if (!srcBox.value.trim()) {
    dstBox.textContent = "";
    dstBox.className = "box dst-box";
    curTranslated = "";
    return;
  }
  retransTimer = setTimeout(() => {
    if (srcBox.value.trim()) post({ action: "retranslate", textEnc: encodeURIComponent(srcBox.value) });
  }, 450);
});
btnClearSrc.addEventListener("click", () => {
  stopSpeak();
  clearTimeout(retransTimer);
  srcBox.value = "";
  curSource = "";
  curTranslated = "";
  srcWrap.classList.remove("has-val");
  dstBox.textContent = "";
  dstBox.className = "box dst-box";
  resizeSrcBox();
  srcBox.focus();
  post({ action: "retranslate", textEnc: "" });
});
btnNote.addEventListener("click", () => {
  const s = srcBox.value.trim();
  const d = curTranslated.trim();
  const noteTxt = (s && d) ? (s + "\n→ " + d) : (d || s);
  if (!noteTxt) return;
  post({ action: "saveToNote", textEnc: encodeURIComponent(noteTxt) });
});
srcBox.addEventListener("keydown", (e) => {
  if ((e.ctrlKey || e.metaKey) && e.key === "Enter") {
    e.preventDefault();
    clearTimeout(retransTimer);
    if (srcBox.value.trim()) post({ action: "retranslate", textEnc: encodeURIComponent(srcBox.value) });
  }
});

document.addEventListener("contextmenu", (e) => {
  e.preventDefault();
  moreMenu.classList.remove("open");
  const isSrc = (e.target === srcBox);
  const isDst = (e.target === dstBox || dstBox.contains(e.target));
  if (!isSrc && !isDst) return;

  if (isSrc) {
    pendingCtxEl = srcBox;
    pendingCtxSel = "";
    const s = srcBox.selectionStart ?? 0, end = srcBox.selectionEnd ?? 0;
    post({ action: "showCtxMenu", kind: "input", hasSel: end > s, hasVal: srcBox.value.length > 0 });
  } else {
    pendingCtxEl = null;
    pendingCtxSel = window.getSelection()?.toString() || "";
    post({ action: "showCtxMenu", kind: "text", hasSel: pendingCtxSel.length > 0, hasVal: curTranslated.length > 0 });
  }
});

dragHdr.addEventListener("mousedown", (e) => {
  if (e.button === 0 && !e.target.closest("button") && !e.target.closest("select")) {
    post({ action: "dragWindow" });
  }
});

selSrcLang.addEventListener("change", () => {
  stopSpeak();
  post({ action: "setLang", sl: selSrcLang.value, tl: selLang.value });
});
selLang.addEventListener("change", () => {
  stopSpeak();
  post({ action: "setLang", sl: selSrcLang.value, tl: selLang.value });
});
btnSwap.addEventListener("click", () => {
  stopSpeak();
  post({ action: "swapLang", dstText: curTranslated });
});
btnPin.addEventListener("click", () => post({ action: "togglePin" }));
btnWeb.addEventListener("click", () => post({ action: "openWeb" }));
btnClose.addEventListener("click", () => { stopSpeak(); post({ action: "close" }); });
btnCopy.addEventListener("click", () => {
  if (!curTranslated) return;
  post({ action: "copyTrans", text: curTranslated });
  lblCopy.textContent = copiedLabel;
  setTimeout(() => { lblCopy.textContent = ""; }, 1200);
});

function stopSpeak() {
  speakingRole = "";
  btnSpeakSrc.classList.remove("active");
  btnSpeakDst.classList.remove("active");
  if (curAudio) {
    try { curAudio.pause(); } catch {}
    curAudio = null;
  }
  try { window.speechSynthesis?.cancel(); } catch {}
}

function splitTtsChunks(text) {
  const clean = text.replace(/\s+/g, " ").trim();
  if (clean.length <= 160) return [clean];
  const parts = [];
  let rest = clean;
  while (rest.length > 160) {
    let cut = rest.lastIndexOf(" ", 160);
    if (cut < 60) cut = 160;
    parts.push(rest.slice(0, cut).trim());
    rest = rest.slice(cut).trim();
  }
  if (rest) parts.push(rest);
  return parts;
}

function speakFallback(text, lang) {
  try {
    if (!window.speechSynthesis) { stopSpeak(); return; }
    const u = new SpeechSynthesisUtterance(text);
    u.lang = lang;
    u.onend = () => stopSpeak();
    u.onerror = () => stopSpeak();
    window.speechSynthesis.speak(u);
  } catch {
    stopSpeak();
  }
}

function playTts(role, text, lang) {
  if (speakingRole === role) {
    stopSpeak();
    return;
  }
  stopSpeak();
  if (!text) return;
  speakingRole = role;
  (role === "src" ? btnSpeakSrc : btnSpeakDst).classList.add("active");
  const chunks = splitTtsChunks(text);
  let idx = 0;
  const playNext = () => {
    if (speakingRole !== role || idx >= chunks.length) {
      stopSpeak();
      return;
    }
    const url = "https://translate.googleapis.com/translate_tts?ie=UTF-8&client=tw-ob&tl=" + encodeURIComponent(lang) + "&q=" + encodeURIComponent(chunks[idx]);
    const audio = new Audio(url);
    curAudio = audio;
    audio.onended = () => { idx++; playNext(); };
    audio.onerror = () => {
      if (speakingRole === role) speakFallback(chunks.slice(idx).join(" "), lang);
    };
    audio.play().catch(() => {
      if (speakingRole === role) speakFallback(chunks.slice(idx).join(" "), lang);
    });
  };
  playNext();
}

btnSpeakSrc.addEventListener("click", () => {
  const lang = (curSrcLang === "auto") ? (curDetectedSl || "en") : curSrcLang;
  playTts("src", curSource, lang);
});
btnSpeakDst.addEventListener("click", () => {
  playTts("dst", curTranslated, curTargetLang);
});

document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") { stopSpeak(); post({ action: "close" }); }
});

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") { try { msg = JSON.parse(msg); } catch { return; } }
  if (!msg) return;
  if (msg.type === "stopAudio") { stopSpeak(); return; }
  if (msg.type === "pasteText" && pendingCtxEl) {
    const el = pendingCtxEl;
    const s = el.selectionStart ?? el.value.length, end = el.selectionEnd ?? el.value.length;
    el.focus();
    el.setSelectionRange(s, end);
    if (!document.execCommand("insertText", false, msg.text || "")) {
      el.setRangeText(msg.text || "", s, end, "end");
      el.dispatchEvent(new Event("input"));
    }
    return;
  }
  if (msg.type === "ctxCmd") {
    if (msg.cmd === "cut" && pendingCtxEl) {
      const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
      if (end > s) {
        post({ action: "copyTrans", text: pendingCtxEl.value.slice(s, end) });
        pendingCtxEl.focus();
        pendingCtxEl.setSelectionRange(s, end);
        if (!document.execCommand("delete")) {
          pendingCtxEl.setRangeText("", s, end, "start");
          pendingCtxEl.dispatchEvent(new Event("input"));
        }
      }
    } else if (msg.cmd === "copy" && pendingCtxEl) {
      const s = pendingCtxEl.selectionStart ?? 0, end = pendingCtxEl.selectionEnd ?? 0;
      post({ action: "copyTrans", text: (end > s) ? pendingCtxEl.value.slice(s, end) : pendingCtxEl.value });
    } else if (msg.cmd === "selectAll" && pendingCtxEl) {
      pendingCtxEl.focus();
      pendingCtxEl.select();
    } else if (msg.cmd === "copySel") {
      post({ action: "copyTrans", text: pendingCtxSel || curTranslated });
    }
    return;
  }
  if (msg.type !== "trans") return;
  stopSpeak();
  document.documentElement.setAttribute("data-theme", msg.dark ? "dark" : "light");
  curSrcLang = msg.sl || "auto";
  curDetectedSl = msg.detectedSl || "";
  curTargetLang = msg.tl || "vi";
  optAuto.textContent = (msg.autoLabel || "Auto") + (curSrcLang === "auto" && curDetectedSl ? " (" + curDetectedSl.toUpperCase() + ")" : "");
  selSrcLang.value = curSrcLang;
  selLang.value = curTargetLang;
  btnPin.classList.toggle("active", !!msg.pinned);
  btnPin.title = msg.pinTip || "Pin";
  btnSwap.title = msg.swapTip || "Swap";
  btnMore.title = msg.moreTip || "Options";
  lblAutoSave.textContent = msg.autoSaveLabel || "Auto-save target";
  chkAutoSave.style.visibility = msg.autoSaveLang ? "visible" : "hidden";
  lblSaveNow.textContent = msg.saveNowLabel || "Save current target";
  savedToastLabel = msg.savedToastLabel || "Saved";
  btnWeb.title = msg.openWebLabel || "Open web";
  copiedLabel = msg.copiedLabel || "Copied";
  ctxLabels = {
    cut: msg.ctxCut || "Cut",
    copy: msg.ctxCopy || "Copy",
    paste: msg.ctxPaste || "Paste",
    selectAll: msg.ctxSelectAll || "Select all"
  };
  btnSpeakSrc.title = msg.speakSrcLabel || "Listen original";
  btnSpeakDst.title = msg.speakDstLabel || "Listen translation";
  btnClearSrc.title = msg.clearTip || "Clear";
  btnNote.title = msg.saveNoteTip || "Save to Note";
  savedNoteToast = msg.savedNoteToast || "Saved to Note";
  srcBox.placeholder = msg.srcPlaceholder || "";
  curSource = msg.source || "";
  if (!msg.skipSrc && srcBox.value !== curSource)
    srcBox.value = curSource;
  srcWrap.classList.toggle("has-val", srcBox.value.length > 0);
  dstBox.textContent = msg.translated || "";
  dstBox.className = "box dst-box" + (msg.loading ? " loading" : (msg.error ? " error" : ""));
  curTranslated = (!msg.loading && !msg.error) ? (msg.translated || "") : "";
  if (!curSource && !msg.skipSrc)
    srcBox.focus();
  requestAnimationFrame(fitPopupHeight);
});

post({ action: "ready" });
</script>
</body>
</html>
)'
}
