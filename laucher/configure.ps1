param([string]$GameDir)
$ErrorActionPreference = 'Stop'


if (-not $GameDir) { $GameDir = Read-Host 'Folder of the game (the one with game_scarlett_master.exe)' }
$GameDir = $GameDir.Trim().Trim('"')
if (-not (Test-Path (Join-Path $GameDir 'game_scarlett_master.exe'))) {
    throw "no game_scarlett_master.exe in $GameDir"
}
$GameDir = (Resolve-Path $GameDir).Path

$file = Join-Path $PSScriptRoot 'game-dir.txt'
$GameDir | Set-Content -Encoding utf8 $file
Write-Host "game folder: $GameDir"
Write-Host 'Start LARPEX Laucher.exe'
