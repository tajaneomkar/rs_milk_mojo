param(
  [string]$AppUrl = "http://localhost:8080"
)

$ErrorActionPreference = "Stop"

$edgePath = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path $edgePath)) {
  $edgePath = "${env:ProgramFiles}\Microsoft\Edge\Application\msedge.exe"
}
$chromePath = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe"

$browser = if (Test-Path $edgePath) { $edgePath } elseif (Test-Path $chromePath) { $chromePath } else { $null }
if (-not $browser) {
  Write-Error "Microsoft Edge or Google Chrome is required to install Dairy Ledger as a Windows Desktop App."
  exit 1
}

$desktop = [Environment]::GetFolderPath("Desktop")
$startMenu = Join-Path ([Environment]::GetFolderPath("Programs")) "Dairy Ledger.lnk"
$desktopShortcut = Join-Path $desktop "Dairy Ledger.lnk"
$iconPath = Join-Path $PSScriptRoot "..\windows\runner\resources\app_icon.ico"

$shell = New-Object -ComObject WScript.Shell
foreach ($path in @($desktopShortcut, $startMenu)) {
  $sc = $shell.CreateShortcut($path)
  $sc.TargetPath = $browser
  $sc.Arguments = "--app=$AppUrl"
  $sc.Description = "Dairy Ledger Desktop Application"
  if (Test-Path $iconPath) {
    $sc.IconLocation = (Resolve-Path $iconPath).Path
  }
  $sc.Save()
}

Write-Host "Installed Dairy Ledger Windows desktop shortcuts:"
Write-Host " - $desktopShortcut"
Write-Host " - $startMenu"
Write-Host "Target URL: $AppUrl"
