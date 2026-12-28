# Writes app/manifest.json: a version stamp plus the size and checksum of each file
# Dad's helper downloads. The helper refuses any download that doesn't match it.
# Run after every change to app/ and commit the result. With -Check it only verifies.
param([switch]$Check)
$ErrorActionPreference = 'Stop'
$app = Join-Path (Split-Path $PSScriptRoot -Parent) 'app'
$names = @('planewatch.html', 'facts.json')
$path = Join-Path $app 'manifest.json'

$files = [ordered]@{}
foreach ($n in $names) {
  $f = Join-Path $app $n
  $files[$n] = [ordered]@{ bytes = (Get-Item -LiteralPath $f).Length; sha256 = (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash.ToLowerInvariant() }
}
$html = [IO.File]::ReadAllText((Join-Path $app 'planewatch.html'))
if ($html -notmatch '</html>\s*$') { throw 'planewatch.html does not end with </html>' }
$null = [IO.File]::ReadAllText((Join-Path $app 'facts.json')) | ConvertFrom-Json

if ($Check) {
  $m = [IO.File]::ReadAllText($path) | ConvertFrom-Json
  foreach ($n in $names) {
    if ($m.files.$n.sha256 -ne $files[$n].sha256 -or [long]$m.files.$n.bytes -ne $files[$n].bytes) {
      throw "app/manifest.json is out of date for $n. Run tools/make-manifest.ps1 and commit."
    }
  }
  Write-Host "Manifest matches (version $($m.version))."
  return
}
$out = [ordered]@{ version = (Get-Date).ToUniversalTime().ToString('yyyyMMdd.HHmmss'); files = $files }
[IO.File]::WriteAllText($path, ($out | ConvertTo-Json -Depth 4) + "`n", (New-Object Text.UTF8Encoding $false))
Write-Host "Wrote app/manifest.json, version $($out.version)"
