# Makes a setup link for Dad's laptop from private\setup.local.json (gitignored).
# The settings ride after the # in the link, so they never reach any server.
# The link is written to private\setup-link.txt and is NOT printed here.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\make-setup-link.ps1
param(
  [string]$Source = (Join-Path $PSScriptRoot '..\private\setup.local.json'),
  [string]$Out    = (Join-Path $PSScriptRoot '..\private\setup-link.txt'),
  [string]$Base   = 'http://localhost:8757/'
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Source)) { throw "Not found: $Source" }
$json = [IO.File]::ReadAllText((Resolve-Path $Source), [Text.Encoding]::UTF8)
$obj = $json | ConvertFrom-Json
# Drop notes and empty values so the link stays short
$clean = [ordered]@{}
foreach ($p in $obj.PSObject.Properties) {
  if ($p.Name -like '_*' -or $null -eq $p.Value) { continue }
  $clean[$p.Name] = $p.Value
}
$min = $clean | ConvertTo-Json -Compress -Depth 5
$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($min)).TrimEnd('=').Replace('+', '-').Replace('/', '_')
$link = $Base + '#setup=' + $b64
[IO.File]::WriteAllText($Out, $link + "`r`n", (New-Object Text.UTF8Encoding $false))
Write-Host ("Setup link written to " + (Resolve-Path $Out) + " (" + $link.Length + " characters). Open that file to copy it.")
