; ========================================================
; MiniAppFavicon.ahk - Tải, chuẩn hóa PNG 64x64 & đọc cache Favicon (AutoHotkey v2)
; ========================================================
#Requires AutoHotkey v2.0

MiniApp_GetFaviconCachePathById(id) {
    if (id = "")
        return ""
    return MiniApp_GetFaviconDir() . "\" . MiniApp_SanitizeFileName(id) . ".png"
}

MiniApp_GetCachedFaviconPath(url, id := "") {
    if (id != "") {
        byId := MiniApp_GetFaviconCachePathById(id)
        if (byId != "" && FileExist(byId))
            return byId
    }
    host := MiniApp_ExtractHost(url)
    if (host = "")
        return ""
    return MiniApp_GetFaviconDir() . "\" . MiniApp_SanitizeFileName(host) . ".png"
}

MiniApp_GetFaviconDashboardSrc(app) {
    cachePath := MiniApp_GetCachedFaviconPath(app.url, app.id)
    if (cachePath != "" && FileExist(cachePath)) {
        SplitPath(cachePath, &fileName)
        mtime := ""
        fsize := 0
        try mtime := FileGetTime(cachePath, "M")
        try fsize := FileGetSize(cachePath)
        ver := (mtime != "" || fsize > 0) ? ("?v=" . mtime . "_" . fsize) : ""
        return "https://miniapp-fav.gm.local/" . fileName . ver
    }
    return MiniApp_GetFaviconUrl(app.url)
}

MiniApp_DeleteFaviconCache(id) {
    p := MiniApp_GetFaviconCachePathById(id)
    if (p != "" && FileExist(p))
        try FileDelete(p)
}

; Nạp GDI+ Bitmap từ file qua IStream để không giữ file lock trên đĩa
MiniApp_LoadGdipBitmapFromFileNoLock(filePath) {
    if (filePath = "" || !FileExist(filePath))
        return 0
    try {
        f := FileOpen(filePath, "r")
        if (!IsObject(f))
            return 0
        sz := f.Length
        if (sz <= 0) {
            f.Close()
            return 0
        }
        buf := Buffer(sz)
        f.RawRead(buf, sz)
        f.Close()
    } catch {
        return 0
    }
    pStream := DllCall("shlwapi\SHCreateMemStream", "Ptr", buf.Ptr, "UInt", buf.Size, "Ptr")
    if (!pStream)
        return 0
    pBmp := 0
    hr := DllCall("gdiplus\GdipCreateBitmapFromStream", "Ptr", pStream, "Ptr*", &pBmp)
    ObjRelease(pStream)
    if (hr != 0 || !pBmp)
        return 0
    return pBmp
}

MiniApp_DecodeBase64ToBuffer(b64) {
    if (b64 = "")
        return 0
    needed := 0
    if (!DllCall("crypt32\CryptStringToBinaryW", "WStr", b64, "UInt", 0, "UInt", 1, "Ptr", 0, "UInt*", &needed, "Ptr", 0, "Ptr", 0) || needed <= 0)
        return 0
    buf := Buffer(needed)
    if (!DllCall("crypt32\CryptStringToBinaryW", "WStr", b64, "UInt", 0, "UInt", 1, "Ptr", buf.Ptr, "UInt*", &needed, "Ptr", 0, "Ptr", 0))
        return 0
    return { buf: buf, size: needed }
}

MiniApp_SaveFaviconDataUrl(id, dataUrl, onDone := "") {
    if (id = "" || !RegExMatch(dataUrl, "i)^data:image/[a-z0-9+.-]+;base64,(.+)$", &m))
        return false
    decoded := MiniApp_DecodeBase64ToBuffer(m[1])
    if (!IsObject(decoded) || decoded.size < 32)
        return false
    outPath := MiniApp_GetFaviconCachePathById(id)
    tmpPath := outPath . ".tmp"
    try {
        if (FileExist(tmpPath))
            FileDelete(tmpPath)
        f := FileOpen(tmpPath, "w")
        f.RawWrite(decoded.buf, decoded.size)
        f.Close()
        FileMove(tmpPath, outPath, 1)
    } catch {
        try FileDelete(tmpPath)
        return false
    }
    if (onDone && FileExist(outPath))
        (onDone)(outPath)
    return true
}

MiniApp_EnsureFaviconAsync(url, onDone := "", id := "", force := false) {
    if (id != "") {
        MiniApp_FetchFaviconTier1Async(id, url, force, onDone)
        return
    }
    cachePath := MiniApp_GetCachedFaviconPath(url)
    if (cachePath = "")
        return
    if (!force && FileExist(cachePath)) {
        if (onDone)
            (onDone)(cachePath)
        return
    }
    favUrl := MiniApp_GetFaviconUrl(url)
    if (favUrl = "")
        return
    try {
        whr := ComObject("WinHttp.WinHttpRequest.5.1")
        whr.SetTimeouts(2000, 2000, 3000, 3000)
        whr.Open("GET", favUrl, true)
        whr.Send()
        state := { whr: whr, path: cachePath, onDone: onDone, tries: 0 }
        pollFn := ""
        pollFn := () => MiniApp_PollFaviconDownload(state, pollFn)
        SetTimer(pollFn, 120)
    }
}

MiniApp_PollFaviconDownload(state, pollFn) {
    state.tries += 1
    try {
        if (state.whr.WaitForResponse(0)) {
            SetTimer(pollFn, 0)
            if (state.whr.Status = 200) {
                stm := ComObject("ADODB.Stream")
                stm.Type := 1
                stm.Open()
                stm.Write(state.whr.ResponseBody)
                stm.SaveToFile(state.path, 2)
                stm.Close()
                if (state.onDone && FileExist(state.path))
                    (state.onDone)(state.path)
            }
            return
        }
    } catch {
        SetTimer(pollFn, 0)
        return
    }
    if (state.tries >= 25)
        SetTimer(pollFn, 0)
}

; Tầng 1: Quét <link rel*="icon"> từ HTML -> /favicon.ico -> DuckDuckGo -> Google s2, chuẩn hóa PNG 64x64
MiniApp_FetchFaviconTier1Async(id, url, force := false, onDone := "", directIconUrl := "") {
    if (id = "" || url = "")
        return
    outPath := MiniApp_GetFaviconCachePathById(id)
    if (!force && FileExist(outPath)) {
        if (onDone)
            (onDone)(outPath)
        return
    }
    doneMarker := MiniApp_GetDataDir() . "\favdone_" . MiniApp_SanitizeFileName(id) . ".flag"
    try {
        if (FileExist(doneMarker))
            FileDelete(doneMarker)
    }
    q := Chr(39)
    escPage := StrReplace(url, q, q . q)
    escIcon := StrReplace(directIconUrl, q, q . q)
    escOut := StrReplace(outPath, q, q . q)
    escMarker := StrReplace(doneMarker, q, q . q)

    ps := "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11 -bor [Net.SecurityProtocolType]::Tls;"
        . "Add-Type -AssemblyName System.Drawing;"
        . "$pageUrl=" . q . escPage . q . ";$direct=" . q . escIcon . q . ";$out=" . q . escOut . q . ";$mk=" . q . escMarker . q . ";"
        . "$ua='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';"
        . "$cands=New-Object System.Collections.Generic.List[string];"
        . "if($direct){$cands.Add($direct)};"
        . "$origUri=$null;try{$origUri=[Uri]$pageUrl}catch{};"
        . "$baseUri=$origUri;"
        . "if(-not $direct -and $origUri){"
        . "  try{"
        . "    $r=Invoke-WebRequest -Uri $pageUrl -UseBasicParsing -MaximumRedirection 5 -TimeoutSec 6 -Headers @{'User-Agent'=$ua};"
        . "    $ru=$null;try{$ru=$r.BaseResponse.ResponseUri}catch{};"
        . "    $isAuthRedir=($ru -and $ru.Host -ne $origUri.Host -and ($ru.Host -match '(?i)(^|\.)(accounts\.|login\.|auth\.|signin\.|sso\.|id\.)' -or $ru.AbsolutePath -match '(?i)/(signin|login|servicelogin|oauth)'));"
        . "    if(-not $isAuthRedir){"
        . "      if($ru){$baseUri=$ru};"
        . "      $scored=New-Object System.Collections.Generic.List[object];"
        . "      $links=[regex]::Matches($r.Content,'(?is)<link\b[^>]*>');"
        . "      foreach($lk in $links){"
        . "        $tag=$lk.Value;"
        . "        if($tag -match '(?is)\brel\s*=\s*[\x22\x27]([^\x22\x27]*icon[^\x22\x27]*)[\x22\x27]'){"
        . "          $rel=$Matches[1].ToLower();"
        . "          if($tag -match '(?is)\bhref\s*=\s*[\x22\x27]([^\x22\x27]+)[\x22\x27]'){"
        . "            $hf=[System.Net.WebUtility]::HtmlDecode($Matches[1].Trim());"
        . "            if($hf -and -not $hf.StartsWith('data:')){"
        . "              $abs='';try{$abs=(New-Object Uri($baseUri,$hf)).AbsoluteUri}catch{};"
        . "              if($abs){"
        . "                $sc=10;"
        . "                if($rel -match 'apple-touch-icon'){$sc+=50};"
        . "                if($tag -match '(?is)\bsizes\s*=\s*[\x22\x27](\d+)x\d+'){ $sz=[int]$Matches[1]; if($sz -ge 32){$sc+=[Math]::Min($sz,128)} };"
        . "                if($abs -match '\.svg(\?|$)'){$sc-=5};"
        . "                $scored.Add([PSCustomObject]@{u=$abs;s=$sc});"
        . "              }"
        . "            }"
        . "          }"
        . "        }"
        . "      };"
        . "      foreach($it in ($scored | Sort-Object -Property s -Descending)){if(-not $cands.Contains($it.u)){$cands.Add($it.u)}};"
        . "    }"
        . "  }catch{};"
        . "};"
        . "if($origUri){"
        . "  $origin=$origUri.GetLeftPart([System.UriPartial]::Authority);"
        . "  if($origin){$ico=$origin + '/favicon.ico';if(-not $cands.Contains($ico)){$cands.Add($ico)}};"
        . "  $h=$origUri.Host;"
        . "  if($h){"
        . "    $ddg='https://icons.duckduckgo.com/ip3/' + $h + '.ico';if(-not $cands.Contains($ddg)){$cands.Add($ddg)};"
        . "    $gs2='https://www.google.com/s2/favicons?domain_url=' + [Uri]::EscapeDataString($origUri.AbsoluteUri) + '&sz=64';if(-not $cands.Contains($gs2)){$cands.Add($gs2)};"
        . "  }"
        . "};"
        . "function Save-Png64([byte[]]$bytes,[string]$dest){"
        . "  if(-not $bytes -or $bytes.Length -lt 32){return $false};"
        . "  $ms=New-Object System.IO.MemoryStream(,$bytes);$bmp=$null;"
        . "  try{"
        . "    $isIco=($bytes.Length -ge 4 -and $bytes[0] -eq 0 -and $bytes[1] -eq 0 -and ($bytes[2] -eq 1 -or $bytes[2] -eq 2));"
        . "    if($isIco){$ic=New-Object System.Drawing.Icon($ms,64,64);$bmp=$ic.ToBitmap();$ic.Dispose()}"
        . "    else{$img=[System.Drawing.Image]::FromStream($ms);$bmp=New-Object System.Drawing.Bitmap($img);$img.Dispose()}"
        . "  }catch{try{$ms.Position=0;$ic=New-Object System.Drawing.Icon($ms,64,64);$bmp=$ic.ToBitmap();$ic.Dispose()}catch{$bmp=$null}};"
        . "  $ms.Dispose();if(-not $bmp){return $false};"
        . "  $outBmp=New-Object System.Drawing.Bitmap(64,64);"
        . "  $g=[System.Drawing.Graphics]::FromImage($outBmp);"
        . "  $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic;"
        . "  $g.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::HighQuality;"
        . "  $g.Clear([System.Drawing.Color]::Transparent);"
        . "  $g.DrawImage($bmp,0,0,64,64);$g.Dispose();$bmp.Dispose();"
        . "  $tmp=$dest+'.tmp';if(Test-Path $tmp){Remove-Item $tmp -Force};"
        . "  $outBmp.Save($tmp,[System.Drawing.Imaging.ImageFormat]::Png);$outBmp.Dispose();"
        . "  Move-Item -Path $tmp -Destination $dest -Force;return $true"
        . "};"
        . "$wc=New-Object System.Net.WebClient;$wc.Headers.Add('User-Agent',$ua);"
        . "foreach($cu in $cands){"
        . "  try{$b=$wc.DownloadData($cu);if(Save-Png64 $b $out){break}}catch{}"
        . "};"
        . "$wc.Dispose();[System.IO.File]::WriteAllText($mk,'1')"

    try Run('powershell.exe -NoProfile -WindowStyle Hidden -Command "' . StrReplace(ps, '"', '\"') . '"', , "Hide")
    state := { marker: doneMarker, outPath: outPath, onDone: onDone, tries: 0 }
    pollFn := ""
    pollFn := () => MiniApp_PollFaviconMarker(state, pollFn)
    SetTimer(pollFn, 250)
}

MiniApp_PollFaviconMarker(state, pollFn) {
    state.tries += 1
    if (FileExist(state.marker)) {
        SetTimer(pollFn, 0)
        try FileDelete(state.marker)
        if (state.onDone && FileExist(state.outPath))
            (state.onDone)(state.outPath)
        return
    }
    if (state.tries >= 48) { ; ~12s timeout
        SetTimer(pollFn, 0)
    }
}

MiniApp_RefreshAllFavicons() {
    global MiniApp_List, MiniApp_Windows
    for app in MiniApp_List {
        app.pendingFaviconSync := true
        MiniApp_DeleteFaviconCache(app.id)
        id := app.id
        if (MiniApp_Windows.Has(id)) {
            win := MiniApp_Windows[id]
            if (IsObject(win.wv) && win.wv._ready)
                try win.wv.ExecuteScript("if(typeof window.__gmPushFavicon==='function')window.__gmPushFavicon(true);")
        }
        MiniApp_FetchFaviconTier1Async(id, app.url, true, ((appId) => (*) => MiniApp_OnFaviconUpdated(appId))(id))
    }
}

MiniApp_OnFaviconUpdated(id) {
    global MiniApp_Windows
    MiniApp_SyncTrayIcon(id)
    if (MiniApp_Windows.Has(id))
        MiniApp_PushHeaderState(MiniApp_Windows[id])
    MiniApp_PushDashboardState()
}
