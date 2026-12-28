# Installs Plane Watch for this Windows user. No admin rights needed.
# Copies everything to a permanent folder, makes a desktop icon, and asks about
# starting with Windows. Running it again updates the install in place.
# The extra parameters exist only for testing.
param(
  [string]$Target   = (Join-Path $env:LOCALAPPDATA 'Programs\PlaneWatch'),
  [string]$Desktop  = [Environment]::GetFolderPath('Desktop'),
  [string]$Startup  = [Environment]::GetFolderPath('Startup'),
  [string]$Programs = [Environment]::GetFolderPath('Programs'),
  [ValidateSet('ask', 'yes', 'no')][string]$StartWithWindows = 'ask',
  [switch]$NoLaunch,
  [switch]$NoRegistry,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
$src = $PSScriptRoot
Add-Type -AssemblyName System.Windows.Forms

function Ask([string]$text, [string]$buttons = 'OK', [string]$icon = 'Information') {
  if ($Quiet) { return 'Yes' }
  $owner = New-Object Windows.Forms.Form -Property @{ TopMost = $true }
  try { return [string][Windows.Forms.MessageBox]::Show($owner, $text, 'Plane Watch', $buttons, $icon) } finally { $owner.Dispose() }
}

function New-Shortcut([string]$path, [string]$runs, [string]$desc, [int]$style = 7) {
  $sh = New-Object -ComObject WScript.Shell
  $lnk = $sh.CreateShortcut($path)
  $lnk.TargetPath = $runs
  $lnk.WorkingDirectory = $Target
  $lnk.IconLocation = (Join-Path $Target 'planewatch.ico') + ',0'
  $lnk.WindowStyle = $style   # 7 = start minimized, so the helper window stays out of the way
  $lnk.Description = $desc
  $lnk.Save()
}

try {
  foreach ($f in 'helper.ps1', 'Start Plane Watch.bat', 'Uninstall Plane Watch.bat', 'uninstall.ps1', 'planewatch.ico', 'app\planewatch.html', 'app\facts.json', 'app\manifest.json') {
    if (-not (Test-Path -LiteralPath (Join-Path $src $f))) { throw "The download is missing $f. Please download Plane Watch again." }
  }

  # Stop a running copy so its files can be replaced.
  Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -and $_.CommandLine -like "*$Target\helper.ps1*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Milliseconds 500

  $null = New-Item -ItemType Directory -Force -Path $Target
  foreach ($f in 'helper.ps1', 'Start Plane Watch.bat', 'Uninstall Plane Watch.bat', 'uninstall.ps1', 'planewatch.ico') {
    Copy-Item -LiteralPath (Join-Path $src $f) -Destination $Target -Force
  }
  $readme = Join-Path (Split-Path $src -Parent) 'README.txt'
  if (Test-Path -LiteralPath $readme) { Copy-Item -LiteralPath $readme -Destination $Target -Force }

  # The page that came with this download is kept as the last-resort copy.
  # The helper fetches the newest page from GitHub when it starts.
  foreach ($d in 'bundled', 'app') {
    $dir = Join-Path $Target $d
    if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }
    Copy-Item -LiteralPath (Join-Path $src 'app') -Destination $dir -Recurse
  }
  Remove-Item -LiteralPath (Join-Path $Target 'state.json') -Force -ErrorAction SilentlyContinue
  Get-ChildItem -LiteralPath $Target -Recurse -File | Unblock-File

  $start = Join-Path $Target 'Start Plane Watch.bat'
  New-Shortcut (Join-Path $Desktop 'Plane Watch.lnk') $start 'Tells you when a plane is about to fly over the house'
  $menu = Join-Path $Programs 'Plane Watch'
  $null = New-Item -ItemType Directory -Force -Path $menu
  New-Shortcut (Join-Path $menu 'Plane Watch.lnk') $start 'Tells you when a plane is about to fly over the house'
  New-Shortcut (Join-Path $menu 'Uninstall Plane Watch.lnk') (Join-Path $Target 'Uninstall Plane Watch.bat') 'Remove Plane Watch from this computer' 1

  if (-not $NoRegistry) {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\PlaneWatch'
    $null = New-Item -Path $key -Force
    $vals = @{
      DisplayName = 'Plane Watch'; Publisher = 'Plane Watch'; InstallLocation = $Target
      DisplayIcon = (Join-Path $Target 'planewatch.ico')
      UninstallString = '"' + (Join-Path $Target 'Uninstall Plane Watch.bat') + '"'
    }
    foreach ($k in $vals.Keys) { Set-ItemProperty -Path $key -Name $k -Value $vals[$k] }
    Set-ItemProperty -Path $key -Name NoModify -Value 1 -Type DWord
    Set-ItemProperty -Path $key -Name NoRepair -Value 1 -Type DWord
  }

  $auto = $StartWithWindows
  if ($auto -eq 'ask') {
    $auto = if ((Ask "Start Plane Watch by itself whenever this computer turns on?`n`nYou can change your mind later by installing again." 'YesNo' 'Question') -eq 'Yes') { 'yes' } else { 'no' }
  }
  $boot = Join-Path $Startup 'Plane Watch.lnk'
  if ($auto -eq 'yes') { New-Shortcut $boot $start 'Starts Plane Watch' }
  elseif (Test-Path -LiteralPath $boot) { Remove-Item -LiteralPath $boot -Force }

  $null = Ask "Plane Watch is installed.`n`nTo open it any time, double-click the Plane Watch icon on the desktop.`nIt's opening now."
  if (-not $NoLaunch) { Start-Process -FilePath $start -WorkingDirectory $Target -WindowStyle Minimized }
} catch {
  $null = Ask "Plane Watch couldn't be installed.`n`n$($_.Exception.Message)" 'OK' 'Error'
  exit 1
}
