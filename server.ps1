Set-Location $PSScriptRoot
$url = "http://localhost:8787/"
$proc = $null; $started = $null
# close any older copy of this server (and its miner) so the port is free
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
  Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match 'server\.ps1' } |
  ForEach-Object { taskkill /T /F /PID $_.ProcessId | Out-Null }
Start-Sleep -Seconds 1
$web = New-Object System.Net.HttpListener
$web.Prefixes.Add($url); $web.Start()
$cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
$gpuName = (Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ", "
Start-Process $url
Write-Host "Dashboard: $url  (close this window to quit)"

function Stop-Miner { if ($script:proc -and -not $script:proc.HasExited) { taskkill /T /F /PID $script:proc.Id | Out-Null } }

try {
  while ($web.IsListening) {
    $task = $web.GetContextAsync()
    while (-not $task.Wait(500)) {}
    $c = $task.Result; $req = $c.Request; $res = $c.Response
    try {
      $path = $req.Url.AbsolutePath
      $running = [bool]($proc -and -not $proc.HasExited)
      $type = "text/plain; charset=utf-8"; $out = "ok"
      if ($req.HttpMethod -eq "POST" -and $req.Headers["X-Miner"] -ne "1") {
        $res.StatusCode = 403; $out = "forbidden"
      } elseif ($path -eq "/start" -and $req.HttpMethod -eq "POST") {
        $addr = $req.QueryString["addr"]; $t = 0
        if (($req.QueryString["raw"] -ne "1" -and $req.QueryString["token"] -ne "1" -and $addr -cnotmatch '^[A-Z]{60}$') -or -not [int]::TryParse($req.QueryString["threads"], [ref]$t) -or $t -lt 0 -or $t -gt 256) {
          $res.StatusCode = 400; $out = "Invalid address or threads"
        } elseif (-not (Test-Path "qli-Client.exe")) {
          $res.StatusCode = 400; $out = "qli-Client.exe not found in this folder"
        } elseif (-not $running) {
          if ((Test-Path appsettings.json) -and -not (Test-Path appsettings.backup.json)) { Copy-Item appsettings.json appsettings.backup.json }
          if ($req.QueryString["raw"] -ne "1") {
          $q = $req.QueryString
          if ($q["worker"] -notmatch '^[A-Za-z0-9._-]{0,32}$') { throw "Invalid worker name" }
          $cfg = $null
          if (Test-Path appsettings.json) { $cfg = Get-Content appsettings.json -Raw | ConvertFrom-Json }
          if (-not $cfg.ClientSettings) { $cfg = [pscustomobject]@{ ClientSettings = [pscustomobject]@{} } }
          $s = $cfg.ClientSettings
          function Put($n, $v) { $s | Add-Member -NotePropertyName $n -NotePropertyValue $v -Force }
          if ($req.QueryString["token"] -eq "1") {
            if (-not $s.accessToken -and (Test-Path appsettings.backup.json)) { Put "accessToken" (Get-Content appsettings.backup.json -Raw | ConvertFrom-Json).ClientSettings.accessToken }
            if (-not $s.accessToken) { throw "No accessToken in appsettings.json" }
            $s.PSObject.Properties.Remove("qubicAddress")
          } else { $s.PSObject.Properties.Remove("accessToken"); Put "qubicAddress" $addr }
          if (-not $s.poolAddress) { Put "poolAddress" "wss://wps.qubic.li/ws" }
          if ($q["worker"]) { Put "alias" $q["worker"] } else { Put "alias" $env:COMPUTERNAME }
          Put "pps" ($q["mode"] -ne "solo")
          $gv = if ($gpuName -match "NVIDIA") { "CUDA" } elseif ($gpuName -match "AMD|Radeon") { "AMD" } else { "" }
          $cv = if (@("GENERIC","AVX2","AVX512") -contains $q["cpuv"]) { $q["cpuv"] } else { "" }
          Put "trainer" @{ cpu = ($q["cpu"] -eq "1"); gpu = ($q["gpu"] -eq "1"); gpuVersion = $gv; cpuVersion = $cv; cpuThreads = $t }
          Put "autoUpdate" ($q["auto"] -eq "1")
          $cfg | ConvertTo-Json -Depth 8 | Set-Content appsettings.json -Encoding ASCII
          }
          $proc = Start-Process ".\qli-Client.exe" -NoNewWindow -PassThru -RedirectStandardOutput miner.log -RedirectStandardError error.log
          $started = [DateTimeOffset]::Now
        }
      } elseif ($path -eq "/stop" -and $req.HttpMethod -eq "POST") {
        Stop-Miner
      } elseif ($path -eq "/upload" -and $req.HttpMethod -eq "POST") {
        $name = $req.QueryString["name"]
        if ($running) { $res.StatusCode = 409; $out = "Stop mining first" }
        elseif ($name -notmatch '^[A-Za-z0-9._-]+\.(exe|dll|json)$') { $res.StatusCode = 400; $out = "Only .exe .dll .json" }
        else {
          $dest = Join-Path $PSScriptRoot $name
          $fs = [IO.File]::Create("$dest.new")
          try { $req.InputStream.CopyTo($fs) } finally { $fs.Close() }
          if (Test-Path $dest) { Copy-Item $dest "$dest.bak" -Force }
          Move-Item "$dest.new" $dest -Force
        }
      } elseif ($path -eq "/config" -and $req.HttpMethod -eq "POST") {
        $file = Join-Path $PSScriptRoot "appsettings.json"
        if ($req.QueryString["save"] -eq "1") {
          $body = (New-Object IO.StreamReader($req.InputStream, [Text.Encoding]::UTF8)).ReadToEnd()
          if (-not ($body | ConvertFrom-Json).ClientSettings) { throw "Missing ClientSettings" }
          if (Test-Path $file) { Copy-Item $file "$file.bak" -Force }
          [IO.File]::WriteAllText($file, $body)
        } else { $out = ""; if (Test-Path $file) { $out = [IO.File]::ReadAllText($file) } }
      } elseif ($path -eq "/quit" -and $req.HttpMethod -eq "POST") {
        Stop-Miner; $quit = $true
      } elseif ($path -eq "/delete" -and $req.HttpMethod -eq "POST") {
        $name = $req.QueryString["name"]
        if ($running) { $res.StatusCode = 409; $out = "Stop mining first" }
        elseif ($name -notmatch '^[A-Za-z0-9._-]+\.(exe|dll|json)$' -or $name -eq "Uninstall.exe") { $res.StatusCode = 400; $out = "Cannot delete this file" }
        else { Remove-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Force -ErrorAction Stop }
      } elseif ($path -eq "/status") {
        $log = @(Get-Content miner.log, error.log -Tail 200 -Encoding UTF8 -ErrorAction SilentlyContinue | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m', '' })
        $type = "application/json; charset=utf-8"
        $sec = 0; $id = 0
        if ($started) { $sec = [int]([DateTimeOffset]::Now - $started).TotalSeconds; $id = $started.ToUnixTimeMilliseconds() }
        $files = @(Get-ChildItem -File | Where-Object { ".exe",".dll",".json" -contains $_.Extension -and $_.Name -ne "Uninstall.exe" } | ForEach-Object { @{ name = $_.Name; size = $_.Length; date = $_.LastWriteTime.ToString("yyyy-MM-dd HH:mm") } })
        $tok = $false
        try { $tok = [bool](Get-Content appsettings.json -Raw | ConvertFrom-Json).ClientSettings.accessToken } catch {}
        if (-not $tok) { try { $tok = [bool](Get-Content appsettings.backup.json -Raw | ConvertFrom-Json).ClientSettings.accessToken } catch {} }
        $out = @{ ver = 7; cpu = $cpuName; gpuName = $gpuName; files = $files; hasToken = $tok; running = $running; started = $id; seconds = $sec; log = $log } | ConvertTo-Json
      } else {
        $type = "text/html; charset=utf-8"; $out = Get-Content dashboard.html -Raw -Encoding UTF8
      }
      $bytes = [Text.Encoding]::UTF8.GetBytes($out)
      $res.ContentType = $type
      $res.OutputStream.Write($bytes, 0, $bytes.Length)
      $res.Close()
      if ($quit) { break }
    } catch {
      Write-Host $_
      try { $res.StatusCode = 500; $b = [Text.Encoding]::UTF8.GetBytes("$_"); $res.OutputStream.Write($b, 0, $b.Length); $res.Close() } catch {}
    }
  }
} finally { Stop-Miner; $web.Stop() }
