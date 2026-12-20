; ========================================================
; MiniAppFavicon.ahk - Tải, chuẩn hóa PNG 64x64 & đọc cache Favicon (AutoHotkey v2)
; ========================================================
#Requires AutoHotkey v2.0

global MiniApp_FavQueue := []
global MiniApp_FavActive := Map()
global MiniApp_FavMaxConcurrent := 2
global MiniApp_FavJobSeq := 0

MiniApp_EncodePowerShellCommand(script) {
    if (script = "")
        return ""
    byteLen := StrLen(script) * 2
    chars := 0
    if (!DllCall("crypt32\CryptBinaryToStringW", "Ptr", StrPtr(script), "UInt", byteLen, "UInt", 0x40000001, "Ptr", 0, "UInt*", &chars) || chars <= 0)
        return ""
    outBuf := Buffer(chars * 2, 0)
    if (!DllCall("crypt32\CryptBinaryToStringW", "Ptr", StrPtr(script), "UInt", byteLen, "UInt", 0x40000001, "Ptr", outBuf.Ptr, "UInt*", &chars))
        return ""
    return StrGet(outBuf.Ptr, "UTF-16")
}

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
    if (id = "" || !RegExMatch(dataUrl, "i)^data:image/png;base64,(.+)$", &m))
        return false
    decoded := MiniApp_DecodeBase64ToBuffer(m[1])
    if (!IsObject(decoded) || decoded.size < 32 || NumGet(decoded.buf, 0, "UInt") != 0x474E5089)
        return false
    outPath := MiniApp_GetFaviconCachePathById(id)
    tmpPath := outPath . "." . A_TickCount . ".tmp"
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

; Tầng 1: Quét <link rel*="icon"> từ HTML -> /favicon.ico -> DuckDuckGo -> Google s2, chuẩn hóa PNG 64x64 (hàng đợi max 2 worker)
MiniApp_FetchFaviconTier1Async(id, url, force := false, onDone := "", directIconUrl := "") {
    global MiniApp_FavQueue
    if (id = "" || url = "")
        return
    outPath := MiniApp_GetFaviconCachePathById(id)
    if (!force && FileExist(outPath)) {
        fsize := 0
        try fsize := FileGetSize(outPath)
        if (fsize >= 32) {
            if (onDone)
                (onDone)(outPath)
            return
        }
    }
    ; Khử trùng lặp theo id trong hàng đợi chờ
    for idx, pending in MiniApp_FavQueue {
        if (pending.id = id) {
            pending.url := url
            pending.outPath := outPath
            pending.onDone := onDone
            pending.directIconUrl := directIconUrl
            MiniApp_PumpFaviconQueue()
            return
        }
    }
    MiniApp_FavQueue.Push({ id: id, url: url, outPath: outPath, onDone: onDone, directIconUrl: directIconUrl })
    MiniApp_PumpFaviconQueue()
}

MiniApp_PumpFaviconQueue() {
    global MiniApp_FavQueue, MiniApp_FavActive, MiniApp_FavMaxConcurrent
    while (MiniApp_FavActive.Count < MiniApp_FavMaxConcurrent && MiniApp_FavQueue.Length > 0) {
        pickIdx := 0
        for idx, item in MiniApp_FavQueue {
            if (!MiniApp_FavActive.Has(item.id)) {
                pickIdx := idx
                break
            }
        }
        if (pickIdx = 0)
            break
        job := MiniApp_FavQueue.RemoveAt(pickIdx)
        MiniApp_FavActive[job.id] := true
        MiniApp_StartFaviconTier1Job(job)
    }
}

MiniApp_FinishFaviconJob(id) {
    global MiniApp_FavActive
    if (MiniApp_FavActive.Has(id))
        MiniApp_FavActive.Delete(id)
    MiniApp_PumpFaviconQueue()
}

MiniApp_StartFaviconTier1Job(job) {
    global MiniApp_FavJobSeq
    id := job.id
    url := job.url
    outPath := job.outPath
    directIconUrl := job.directIconUrl
    onDone := job.onDone
    MiniApp_FavJobSeq += 1
    token := A_TickCount . "_" . MiniApp_FavJobSeq
    doneMarker := MiniApp_GetDataDir() . "\favdone_" . MiniApp_SanitizeFileName(id) . "_" . token . ".flag"
    try {
        if (FileExist(doneMarker))
            FileDelete(doneMarker)
    }
    q := Chr(39)
    escPage := StrReplace(url, q, q . q)
    escIcon := StrReplace(directIconUrl, q, q . q)
    escOut := StrReplace(outPath, q, q . q)
    escMarker := StrReplace(doneMarker, q, q . q)
    escTok := StrReplace(token, q, q . q)

    ps := "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11 -bor [Net.SecurityProtocolType]::Tls;"
        . "Add-Type -AssemblyName System.Drawing;"
        . "$pageUrl=" . q . escPage . q . ";$direct=" . q . escIcon . q . ";$out=" . q . escOut . q . ";$mk=" . q . escMarker . q . ";$tok=" . q . escTok . q . ";"
        . "$ua='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';"
        . "function Download-Bytes([string]$u,[string]$ua){"
        . "  $resp=$null;$stm=$null;$ms=$null;"
        . "  try{"
        . "    $req=[System.Net.HttpWebRequest]::Create($u);"
        . "    $req.Timeout=5000;$req.ReadWriteTimeout=5000;"
        . "    $req.AllowAutoRedirect=$true;$req.MaximumAutomaticRedirections=5;"
        . "    $req.UserAgent=$ua;"
        . "    $resp=$req.GetResponse();"
        . "    $stm=$resp.GetResponseStream();"
        . "    $ms=New-Object System.IO.MemoryStream;"
        . "    $buf=New-Object byte[] 16384;$total=0;$maxBytes=2097152;"
        . "    while(($n=$stm.Read($buf,0,$buf.Length)) -gt 0){"
        . "      $total+=$n;if($total -gt $maxBytes){return $null};"
        . "      $ms.Write($buf,0,$n);"
        . "    };"
        . "    return $ms.ToArray();"
        . "  }catch{return $null}"
        . "  finally{if($ms){$ms.Dispose()};if($stm){$stm.Dispose()};if($resp){$resp.Close()}}"
        . "};"
        . "function Save-Png64([byte[]]$bytes,[string]$dest,[string]$tok){"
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
        . "  $iw=$bmp.Width;$ih=$bmp.Height;"
        . "  if($iw -gt 0 -and $ih -gt 0){"
        . "    $sc=[Math]::Min(64.0/$iw,64.0/$ih);"
        . "    $dw=[Math]::Max(1,[int][Math]::Round($iw*$sc));"
        . "    $dh=[Math]::Max(1,[int][Math]::Round($ih*$sc));"
        . "    $dx=[int][Math]::Floor((64-$dw)/2.0);"
        . "    $dy=[int][Math]::Floor((64-$dh)/2.0);"
        . "    $g.DrawImage($bmp,$dx,$dy,$dw,$dh);"
        . "  };"
        . "  $g.Dispose();$bmp.Dispose();"
        . "  $tmp=$dest+'.'+$tok+'.tmp';"
        . "  try{"
        . "    if(Test-Path $tmp){Remove-Item $tmp -Force};"
        . "    $outBmp.Save($tmp,[System.Drawing.Imaging.ImageFormat]::Png);"
        . "    Move-Item -Path $tmp -Destination $dest -Force;"
        . "    return $true;"
        . "  }catch{if(Test-Path $tmp){Remove-Item $tmp -Force -ErrorAction SilentlyContinue};return $false}"
        . "  finally{$outBmp.Dispose()}"
        . "};"
        . "try{"
        . "  $cands=New-Object System.Collections.Generic.List[string];"
        . "  if($direct){$cands.Add($direct)};"
        . "  $origUri=$null;try{$origUri=[Uri]$pageUrl}catch{};"
        . "  $baseUri=$origUri;"
        . "  if(-not $direct -and $origUri){"
        . "    try{"
        . "      $r=Invoke-WebRequest -Uri $pageUrl -UseBasicParsing -MaximumRedirection 5 -TimeoutSec 6 -Headers @{'User-Agent'=$ua};"
        . "      $ru=$null;try{$ru=$r.BaseResponse.ResponseUri}catch{};"
        . "      $isAuthRedir=($ru -and $ru.Host -ne $origUri.Host -and ($ru.Host -match '(?i)(^|\.)(accounts\.|login\.|auth\.|signin\.|sso\.|id\.)' -or $ru.AbsolutePath -match '(?i)/(signin|login|servicelogin|oauth)'));"
        . "      if(-not $isAuthRedir){"
        . "        if($ru){$baseUri=$ru};"
        . "        $scored=New-Object System.Collections.Generic.List[object];"
        . "        $links=[regex]::Matches($r.Content,'(?is)<link\b[^>]*>');"
        . "        foreach($lk in $links){"
        . "          $tag=$lk.Value;"
        . "          if($tag -match '(?is)\brel\s*=\s*(?:\x22([^\x22]*icon[^\x22]*)\x22|\x27([^\x27]*icon[^\x27]*)\x27|([^\s>]*icon[^\s>]*))'){"
        . "            $rel=($Matches[1]+$Matches[2]+$Matches[3]).ToLower();"
        . "            if($tag -match '(?is)\bhref\s*=\s*(?:\x22([^\x22]+)\x22|\x27([^\x27]+)\x27|([^\s>]+))'){"
        . "              $hf=[System.Net.WebUtility]::HtmlDecode(($Matches[1]+$Matches[2]+$Matches[3]).Trim());"
        . "              if($hf -and -not $hf.StartsWith('data:')){"
        . "                $abs='';try{$abs=(New-Object Uri($baseUri,$hf)).AbsoluteUri}catch{};"
        . "                if($abs){"
        . "                  $sc=10;"
        . "                  if($rel -match 'apple-touch-icon'){$sc+=50};"
        . "                  if($tag -match '(?is)\bsizes\s*=\s*[\x22\x27]?(\d+)x\d+'){ $sz=[int]$Matches[1]; if($sz -ge 32){$sc+=[Math]::Min($sz,128)} };"
        . "                  if($abs -match '\.svg(\?|$)'){$sc-=5};"
        . "                  $scored.Add([PSCustomObject]@{u=$abs;s=$sc});"
        . "                }"
        . "              }"
        . "            }"
        . "          }"
        . "        };"
        . "        foreach($it in ($scored | Sort-Object -Property s -Descending)){if(-not $cands.Contains($it.u)){$cands.Add($it.u)}};"
        . "      }"
        . "    }catch{};"
        . "  };"
        . "  if($origUri){"
        . "    $origin=$origUri.GetLeftPart([System.UriPartial]::Authority);"
        . "    if($origin){$ico=$origin + '/favicon.ico';if(-not $cands.Contains($ico)){$cands.Add($ico)}};"
        . "    $h=$origUri.Host;"
        . "    if($h){"
        . "      $ddg='https://icons.duckduckgo.com/ip3/' + $h + '.ico';if(-not $cands.Contains($ddg)){$cands.Add($ddg)};"
        . "      $gs2='https://www.google.com/s2/favicons?domain_url=' + [Uri]::EscapeDataString($origUri.AbsoluteUri) + '&sz=64';if(-not $cands.Contains($gs2)){$cands.Add($gs2)};"
        . "    }"
        . "  };"
        . "  foreach($cu in $cands){"
        . "    try{$b=Download-Bytes $cu $ua;if(Save-Png64 $b $out $tok){break}}catch{}"
        . "  };"
        . "}finally{try{[System.IO.File]::WriteAllText($mk,'1')}catch{}}"

    enc := MiniApp_EncodePowerShellCommand(ps)
    if (enc = "") {
        MiniApp_FinishFaviconJob(id)
        return
    }
    try {
        Run("powershell.exe -NoProfile -WindowStyle Hidden -EncodedCommand " . enc, , "Hide")
    } catch {
        MiniApp_FinishFaviconJob(id)
        return
    }
    state := { id: id, marker: doneMarker, outPath: outPath, onDone: onDone, tries: 0 }
    pollFn := ""
    pollFn := () => MiniApp_PollFaviconMarker(state, pollFn)
    SetTimer(pollFn, 250)
}

MiniApp_PollFaviconMarker(state, pollFn) {
    state.tries += 1
    if (FileExist(state.marker)) {
        SetTimer(pollFn, 0)
        try FileDelete(state.marker)
        MiniApp_FinishFaviconJob(state.id)
        if (state.onDone && FileExist(state.outPath) && IsObject(MiniApp_FindById(state.id))) {
            fsize := 0
            try fsize := FileGetSize(state.outPath)
            if (fsize >= 32)
                (state.onDone)(state.outPath)
        }
        return
    }
    if (state.tries >= 60) { ; ~15s timeout
        SetTimer(pollFn, 0)
        try {
            if (FileExist(state.marker))
                FileDelete(state.marker)
        }
        MiniApp_FinishFaviconJob(state.id)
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
