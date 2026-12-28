# Builds dist/PlaneWatch.zip, the one download Dad needs:
#   Install Plane Watch.bat   (at the top of the zip: Extract All makes the folder)
#   README.txt
#   files/...   (helper, start file, uninstaller, icon, page)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
& (Join-Path $PSScriptRoot 'make-manifest.ps1') -Check

$dist = Join-Path $root 'dist'
$stage = Join-Path $dist 'PlaneWatch'
if (Test-Path $dist) { Remove-Item $dist -Recurse -Force }
$files = Join-Path $stage 'files'
$null = New-Item -ItemType Directory -Force -Path (Join-Path $files 'app')

$win = Join-Path $root 'windows'
Copy-Item (Join-Path $win 'Install Plane Watch.bat') $stage
Copy-Item (Join-Path $win 'README.txt') $stage
foreach ($f in 'helper.ps1', 'Start Plane Watch.bat', 'Uninstall Plane Watch.bat', 'install.ps1', 'uninstall.ps1', 'planewatch.ico') {
  Copy-Item (Join-Path $win $f) $files
}
foreach ($f in 'planewatch.html', 'facts.json', 'manifest.json') { Copy-Item (Join-Path $root "app/$f") (Join-Path $files 'app') }

$zip = Join-Path $dist 'PlaneWatch.zip'
Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $zip   # files at the top, so "Extract All" gives one folder with the installer inside
Write-Host "Built $zip"
