# Plane Watch helper for Windows. Runs only on this computer; nothing to install.
# It shows the Plane Watch page, fetches plane data for it, and keeps the page
# up to date from GitHub. Only the page and facts file update themselves; this
# helper never replaces itself.
#
# Keep this file plain ASCII: Windows PowerShell 5.1 misreads other characters.

$ErrorActionPreference = 'Stop'
$Port       = 8757
$Repo       = 'mattmullins7-byte/plane-watch'
$Branch     = 'main'
$CheckEvery = if ($env:PLANEWATCH_CHECK_SECONDS) { [TimeSpan]::FromSeconds([int]$env:PLANEWATCH_CHECK_SECONDS) } else { [TimeSpan]::FromMinutes(30) }
$UA         = 'PlaneWatch/2.0 (personal home display)'
$AppFiles   = @('planewatch.html', 'facts.json')

# Testing only: a different plane feed, or a folder URL to update from instead of GitHub.
$Feed       = if ($env:PLANEWATCH_FEED) { $env:PLANEWATCH_FEED.TrimEnd('/') } else { 'https://opendata.adsb.fi/api' }
$UpdateBase = $env:PLANEWATCH_UPDATE_BASE
$FaaUrl     = 'https://nasstatus.faa.gov/api/airport-status-information'

$Root    = $PSScriptRoot
$AppDir  = Join-Path $Root 'app'       # newest good copy
$Bundled = Join-Path $Root 'bundled'   # copy that came with the install, the last resort
$Staging = Join-Path $Root 'staging'
$OldDir  = Join-Path $Root 'app.old'
$StateFile = Join-Path $Root 'state.json'
$inv = [Globalization.CultureInfo]::InvariantCulture

[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'

function Say([string]$msg) { Write-Host ('{0}  {1}' -f (Get-Date).ToString('h:mm tt'), $msg) }

# ---------- checking a copy of the page is complete ----------
function Test-AppFolder([string]$dir) {
  try {
    $m = [IO.File]::ReadAllText((Join-Path $dir 'manifest.json')) | ConvertFrom-Json
    if (-not $m.version -or -not $m.files) { return $null }
    foreach ($name in $AppFiles) {
      $want = $m.files.$name
      $path = Join-Path $dir $name
      if (-not $want -or -not (Test-Path -LiteralPath $path)) { return $null }
      if ((Get-Item -LiteralPath $path).Length -ne [long]$want.bytes) { return $null }
      if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne ([string]$want.sha256).ToUpperInvariant()) { return $null }
    }
    if ([IO.File]::ReadAllText((Join-Path $dir 'planewatch.html')) -notmatch '</html>\s*$') { return $null }
    $null = [IO.File]::ReadAllText((Join-Path $dir 'facts.json')) | ConvertFrom-Json
    return $m
  } catch { return $null }
}

function Select-Live {
  $m = Test-AppFolder $AppDir
  if ($m) { $script:LiveDir = $AppDir; $script:LiveVer = [string]$m.version; return }
  $m = Test-AppFolder $Bundled
  if ($m) { $script:LiveDir = $Bundled; $script:LiveVer = [string]$m.version; Say 'Using the copy that came with the install.'; return }
  $script:LiveDir = $null; $script:LiveVer = ''
}

function Get-State { try { [IO.File]::ReadAllText($StateFile) | ConvertFrom-Json } catch { [pscustomobject]@{ sha = '' } } }

# ---------- updating the page from GitHub ----------
function Get-Text($resp) {
  if ($resp.Content -is [byte[]]) { return [Text.Encoding]::UTF8.GetString($resp.Content) }
  return [string]$resp.Content
}

function Update-App {
  try {
    $state = Get-State
    if ($UpdateBase) {
      $sha = 'test'; $base = $UpdateBase.TrimEnd('/')
    } else {
      # Ask GitHub for the newest commit, then download that exact commit so all files match.
      $r = Invoke-WebRequest -Uri "https://api.github.com/repos/$Repo/commits/$Branch" -UseBasicParsing -TimeoutSec 15 `
             -UserAgent $UA -Headers @{ Accept = 'application/vnd.github.sha' }
      $sha = (Get-Text $r).Trim()
      if ($sha -notmatch '^[0-9a-f]{40}$') { throw 'GitHub gave an unexpected answer' }
      if ($sha -eq $state.sha -and $script:LiveDir -eq $AppDir) { return }
      $base = "https://raw.githubusercontent.com/$Repo/$sha/app"
    }
    if (Test-Path -LiteralPath $Staging) { Remove-Item -LiteralPath $Staging -Recurse -Force }
    $null = New-Item -ItemType Directory -Path $Staging
    foreach ($name in @('manifest.json') + $AppFiles) {
      Invoke-WebRequest -Uri "$base/$name" -OutFile (Join-Path $Staging $name) -UseBasicParsing -TimeoutSec 30 -UserAgent $UA
    }
    $m = Test-AppFolder $Staging
    if (-not $m) { throw 'the download was incomplete or damaged' }
    if ([string]$m.version -ne $script:LiveVer -or $script:LiveDir -ne $AppDir) {
      if (Test-Path -LiteralPath $OldDir) { Remove-Item -LiteralPath $OldDir -Recurse -Force }
      if (Test-Path -LiteralPath $AppDir) { Rename-Item -LiteralPath $AppDir -NewName 'app.old' }
      try { Rename-Item -LiteralPath $Staging -NewName 'app' }
      catch { if (Test-Path -LiteralPath $OldDir) { Rename-Item -LiteralPath $OldDir -NewName 'app' }; throw }
      if (Test-Path -LiteralPath $OldDir) { Remove-Item -LiteralPath $OldDir -Recurse -Force }
      Select-Live
      Say "Plane Watch updated to version $($script:LiveVer)."
    }
    [IO.File]::WriteAllText($StateFile, (@{ sha = $sha } | ConvertTo-Json))
  } catch {
    Say "Couldn't check for updates ($($_.Exception.Message)). Keeping the current copy."
  } finally {
    if (Test-Path -LiteralPath $Staging) { Remove-Item -LiteralPath $Staging -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

# ---------- fetching data for the page ----------
# adsb.fi allows one request per second in total, so all adsb.fi calls share one clock.
$Cache = @{}
$script:AdsbLast = [DateTime]::MinValue
$script:AdsbPauseUntil = [DateTime]::MinValue
$script:AdsbFails = 0
$script:FaaPauseUntil = [DateTime]::MinValue

function Get-Feed([string]$url, [string]$key, [int]$maxAgeSec, [string]$source) {
  $c = $Cache[$key]
  if ($c -and ((Get-Date) - $c.at).TotalSeconds -lt $maxAgeSec) { return $c }
  if ($source -eq 'adsb') {
    if ((Get-Date) -lt $script:AdsbPauseUntil) { throw 'the plane feed is resting after an error' }
    $wait = 1100 - ((Get-Date) - $script:AdsbLast).TotalMilliseconds
    if ($wait -gt 0) { Start-Sleep -Milliseconds ([int]$wait) }
    $script:AdsbLast = Get-Date
  } elseif ((Get-Date) -lt $script:FaaPauseUntil) { throw 'the FAA feed is resting after an error' }
  try {
    $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 15 -UserAgent $UA
    $bytes = $r.RawContentStream.ToArray()
  } catch {
    if ($source -eq 'adsb') {
      $script:AdsbFails++
      $script:AdsbPauseUntil = (Get-Date).AddSeconds([math]::Min(60, 5 * [math]::Pow(2, $script:AdsbFails - 1)))
    } else { $script:FaaPauseUntil = (Get-Date).AddSeconds(60) }
    throw
  }
  if ($source -eq 'adsb') { $script:AdsbFails = 0 }
  if ($Cache.Count -gt 40) {
    foreach ($k in @($Cache.Keys)) { if (((Get-Date) - $Cache[$k].at).TotalMinutes -gt 5) { $Cache.Remove($k) } }
  }
  $c = @{ at = Get-Date; body = $bytes }
  $Cache[$key] = $c
  return $c
}

function Read-Number($q, [string]$name) {
  $v = 0.0
  if (-not [double]::TryParse([string]$q[$name], [Globalization.NumberStyles]::Float, $inv, [ref]$v)) { return $null }
  if ([double]::IsNaN($v) -or [double]::IsInfinity($v)) { return $null }
  return $v
}

function Send($ctx, [int]$code, [byte[]]$body, [string]$kind) {
  try {
    $ctx.Response.StatusCode = $code
    $ctx.Response.ContentType = $kind
    $ctx.Response.Headers.Add('Cache-Control', 'no-store')
    $ctx.Response.Headers.Add('X-Content-Type-Options', 'nosniff')
    $ctx.Response.ContentLength64 = $body.Length
    $ctx.Response.OutputStream.Write($body, 0, $body.Length)
    $ctx.Response.Close()
  } catch { }
}
function Send-Text($ctx, [int]$code, [string]$text, [string]$kind) { Send $ctx $code ([Text.Encoding]::UTF8.GetBytes($text)) $kind }

$Json = 'application/json; charset=utf-8'
function Handle($ctx) {
  $path = $ctx.Request.Url.AbsolutePath
  if ($ctx.Request.HttpMethod -ne 'GET') { return Send-Text $ctx 405 '{"error":"method"}' $Json }
  try {
    if ($path -eq '/' -or $path -eq '/facts.json') {
      if (-not $script:LiveDir) { return Send-Text $ctx 500 'Plane Watch is missing its page. Please reinstall it.' 'text/plain; charset=utf-8' }
      if ($path -eq '/') { return Send $ctx 200 ([IO.File]::ReadAllBytes((Join-Path $script:LiveDir 'planewatch.html'))) 'text/html; charset=utf-8' }
      return Send $ctx 200 ([IO.File]::ReadAllBytes((Join-Path $script:LiveDir 'facts.json'))) $Json
    }
    if ($path -eq '/favicon.ico') {
      $ico = Join-Path $Root 'planewatch.ico'
      if (Test-Path -LiteralPath $ico) { return Send $ctx 200 ([IO.File]::ReadAllBytes($ico)) 'image/x-icon' }
      return Send-Text $ctx 404 '{"error":"not found"}' $Json
    }
    if ($path -eq '/version') { return Send-Text $ctx 200 (@{ version = $script:LiveVer } | ConvertTo-Json -Compress) $Json }
    if ($path -eq '/planes') {
      $q = $ctx.Request.QueryString
      $lat = Read-Number $q 'lat'; $lon = Read-Number $q 'lon'; $dist = Read-Number $q 'dist'
      if ($null -eq $lat -or $null -eq $lon -or $null -eq $dist -or [math]::Abs($lat) -gt 90 -or [math]::Abs($lon) -gt 180 -or $dist -lt 1 -or $dist -gt 100) {
        return Send-Text $ctx 400 '{"error":"bad request"}' $Json
      }
      # Round the house location to about half a mile before it leaves this computer.
      $la = [math]::Round($lat, 2).ToString('0.##', $inv); $lo = [math]::Round($lon, 2).ToString('0.##', $inv)
      $di = [math]::Round($dist).ToString('0', $inv)
      $c = Get-Feed "$Feed/v3/lat/$la/lon/$lo/dist/$di" "planes $la $lo $di" 4 'adsb'
      return Send $ctx 200 $c.body $Json
    }
    if ($path -match '^/sqk/(7500|7600|7700)$') {
      $code = $Matches[1]
      $c = Get-Feed "$Feed/v2/sqk/$code" "sqk $code" 45 'adsb'
      return Send $ctx 200 $c.body $Json
    }
    if ($path -eq '/faa') {
      $c = Get-Feed $FaaUrl 'faa' 90 'faa'
      return Send $ctx 200 $c.body 'application/xml; charset=utf-8'
    }
    return Send-Text $ctx 404 '{"error":"not found"}' $Json
  } catch {
    Say "Feed problem: $($_.Exception.Message)"
    return Send-Text $ctx 502 '{"error":"feed"}' $Json
  }
}

# ---------- start ----------
$listener = New-Object Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")   # this computer only
try { $listener.Start() } catch {
  Write-Host 'Plane Watch looks like it is already running. Opening it.'
  Start-Process "http://localhost:$Port"; Start-Sleep 4; exit
}
Write-Host "Plane Watch is running at http://localhost:$Port"
Write-Host 'Leave this window open (minimizing is fine). Close it to stop.'
Select-Live
Update-App
$nextCheck = (Get-Date) + $CheckEvery
if (-not $script:LiveDir) { Say 'Plane Watch is missing its page. Please reinstall it.' }
if (-not $env:PLANEWATCH_NOOPEN) { Start-Process "http://localhost:$Port" }

$pending = $listener.GetContextAsync()
while ($listener.IsListening) {
  if ((Get-Date) -ge $nextCheck) { Update-App; $nextCheck = (Get-Date) + $CheckEvery }
  if (-not $pending.Wait(1000)) { continue }
  $ctx = $pending.Result
  $pending = $listener.GetContextAsync()
  Handle $ctx
}
