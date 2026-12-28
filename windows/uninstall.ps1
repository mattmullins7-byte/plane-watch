# Removes Plane Watch for this Windows user: stops it, removes the icons, the
# start-with-Windows entry, the Apps list entry, and the program folder.
# "Uninstall Plane Watch.bat" runs a temporary copy of this file, so the
# program folder can be deleted while it runs.
param(
  [Parameter(Mandatory)][string]$Target,
  [string]$Desktop  = [Environment]::GetFolderPath('Desktop'),
  [string]$Startup  = [Environment]::GetFolderPath('Startup'),
  [string]$Programs = [Environment]::GetFolderPath('Programs'),
  [switch]$NoRegistry,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
function Ask([string]$text, [string]$buttons = 'OK', [string]$icon = 'Information') {
  if ($Quiet) { return 'Yes' }
  $owner = New-Object Windows.Forms.Form -Property @{ TopMost = $true }
  try { return [string][Windows.Forms.MessageBox]::Show($owner, $text, 'Plane Watch', $buttons, $icon) } finally { $owner.Dispose() }
}

try {
  $Target = [IO.Path]::GetFullPath($Target)
  # Only ever delete a folder that is clearly a Plane Watch install.
  if ((Split-Path $Target -Leaf) -ne 'PlaneWatch' -or -not (Test-Path -LiteralPath (Join-Path $Target 'helper.ps1'))) {
    throw "That folder doesn't look like Plane Watch, so nothing was removed."
  }
  if ((Ask 'Remove Plane Watch from this computer?' 'YesNo' 'Question') -ne 'Yes') { exit 0 }

  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -and $_.CommandLine -like "*$Target\helper.ps1*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

  foreach ($p in (Join-Path $Desktop 'Plane Watch.lnk'), (Join-Path $Startup 'Plane Watch.lnk')) {
    if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
  }
  $menu = Join-Path $Programs 'Plane Watch'
  if (Test-Path -LiteralPath $menu) { Remove-Item -LiteralPath $menu -Recurse -Force }
  if (-not $NoRegistry) { Remove-Item -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\PlaneWatch' -Recurse -Force -ErrorAction SilentlyContinue }

  for ($i = 0; $i -lt 5 -and (Test-Path -LiteralPath $Target); $i++) {
    Start-Sleep -Seconds 1
    Remove-Item -LiteralPath $Target -Recurse -Force -ErrorAction SilentlyContinue
  }
  if (Test-Path -LiteralPath $Target) { throw "Some files are still in use. Restart the computer and run the uninstaller again." }
  $null = Ask 'Plane Watch has been removed.'
} catch {
  $null = Ask "Plane Watch couldn't be fully removed.`n`n$($_.Exception.Message)" 'OK' 'Error'
  exit 1
}
