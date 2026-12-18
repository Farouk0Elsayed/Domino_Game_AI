# Creates a double-click "Domino-AI" shortcut on the current user's desktop.
# The shortcut runs launcher.pyw with pythonw (no console window), starts in
# the project folder and uses assets\icon.ico.
#
# Usage (from the project folder):
#     powershell -ExecutionPolicy Bypass -File .\create_shortcut.ps1
$ErrorActionPreference = "Stop"

$project = Split-Path -Parent $MyInvocation.MyCommand.Path
$launcher = Join-Path $project "launcher.pyw"
$icon = Join-Path $project "assets\icon.ico"

if (-not (Test-Path $launcher)) {
    throw "launcher.pyw not found in $project"
}

# Prefer pythonw.exe (no console); fall back to python.exe next to it.
$python = Get-Command pythonw.exe -ErrorAction SilentlyContinue
if ($python) {
    $target = $python.Source
} else {
    $python = Get-Command python.exe -ErrorAction SilentlyContinue
    if (-not $python) {
        throw "Python was not found on PATH. Install Python 3 and try again."
    }
    $candidate = Join-Path (Split-Path -Parent $python.Source) "pythonw.exe"
    $target = if (Test-Path $candidate) { $candidate } else { $python.Source }
}

$desktop = [Environment]::GetFolderPath("Desktop")
$linkPath = Join-Path $desktop "Domino-AI.lnk"

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($linkPath)
$shortcut.TargetPath = $target
$shortcut.Arguments = '"' + $launcher + '"'
$shortcut.WorkingDirectory = $project
$shortcut.Description = "Domino-AI - Egyptian Edition"
if (Test-Path $icon) {
    $shortcut.IconLocation = "$icon,0"
}
$shortcut.Save()

Write-Host "Shortcut created: $linkPath"
Write-Host "  target      : $target"
Write-Host "  arguments   : $launcher"
Write-Host "  working dir : $project"
