# Plane Watch helper for Windows. Runs only on this computer, nothing to install.
$port = 8757
$feed = if ($env:PLANEWATCH_FEED) { $env:PLANEWATCH_FEED } else { 'https://opendata.adsb.fi/api' }
$page = Join-Path $PSScriptRoot 'planewatch.html'
$inv = [Globalization.CultureInfo]::InvariantCulture
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'
$listener = New-Object Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")
try { $listener.Start() } catch {
  Write-Host 'Plane Watch looks like it is already running. Opening it.'
  Start-Process "http://localhost:$port"; Start-Sleep 4; exit
}
Write-Host "Plane Watch is running at http://localhost:$port"
Write-Host 'Leave this window open (minimizing is fine). Close it to stop.'
if (-not $env:PLANEWATCH_NOOPEN) { Start-Process "http://localhost:$port" }
$last = [DateTime]::MinValue
while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  $code = 200; $kind = 'application/json'; $body = [byte[]]@()
  try {
    if ($ctx.Request.Url.AbsolutePath -eq '/') {
      $kind = 'text/html; charset=utf-8'; $body = [IO.File]::ReadAllBytes($page)
    } elseif ($ctx.Request.Url.AbsolutePath -eq '/planes') {
      $q = $ctx.Request.QueryString
      $lat = [double]::Parse($q['lat'], $inv); $lon = [double]::Parse($q['lon'], $inv); $dist = [double]::Parse($q['dist'], $inv)
      $wait = 1200 - ([DateTime]::UtcNow - $last).TotalMilliseconds
      if ($wait -gt 0) { Start-Sleep -Milliseconds ([int]$wait) }
      $last = [DateTime]::UtcNow
      $url = "$feed/v3/lat/$($lat.ToString($inv))/lon/$($lon.ToString($inv))/dist/$($dist.ToString($inv))"
      $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 12 -UserAgent 'PlaneWatch/1.0 (personal home display)'
      $body = $r.RawContentStream.ToArray()
    } else { $code = 404 }
  } catch {
    Write-Host "Feed problem: $($_.Exception.Message)"
    $code = 502; $kind = 'application/json'; $body = [Text.Encoding]::UTF8.GetBytes('{"error":"feed"}')
  }
  try {
    $ctx.Response.StatusCode = $code; $ctx.Response.ContentType = $kind
    $ctx.Response.Headers.Add('Cache-Control', 'no-store')
    $ctx.Response.ContentLength64 = $body.Length
    $ctx.Response.OutputStream.Write($body, 0, $body.Length); $ctx.Response.Close()
  } catch { }
}
