# export_gamedata.ps1 - write data/gamedata.json, the numbers the server pays by.
#
#     .\export_gamedata.ps1
#     .\export_gamedata.ps1 -ApiRepo "D:\elsewhere\api"      # another API folder
#     .\export_gamedata.ps1 -Godot "C:\full\path\to\Godot.exe"
#
# Run it after changing an item, an enemy, a class, a shop, where a monster,
# a lever or a portal stands, or any number the server shares. It works
# everything out from the game's own files, says what changed, and writes this
# project's data/gamedata.json and the API's gamedata.json. When nothing
# changed it writes nothing. Godot may be open or closed.
#
# NEVER EDIT EITHER FILE BY HAND. The test suite works the whole thing out again
# and fails on anything the export would not have written.
#
# Exits 0 when both files are up to date, 1 when anything stopped it - and then
# says what. The export itself is src/tools/exportgamedata.gd.
#
# ASCII ONLY, like every .ps1 here - see run_tests.ps1.

[CmdletBinding()]
param(
    [string]$ApiRepo = "C:\Users\Robert\Desktop\game\api",
    [string]$Godot = $env:GODOT
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot

if (-not (Test-Path (Join-Path $root "project.godot") -PathType Leaf)) {
    throw "No project.godot next to this script. Keep export_gamedata.ps1 in the project root."
}
. (Join-Path $root "tools\find_godot.ps1")

$Godot = Find-Godot $Godot
if (-not $Godot) {
    Write-Host "Could not find a Godot engine binary." -ForegroundColor Red
    Write-Host "Point at it directly:  .\export_gamedata.ps1 -Godot 'C:\full\path\to\Godot.exe'"
    exit 1
}
if (-not (Test-Path (Join-Path $root ".godot\global_script_class_cache.cfg") -PathType Leaf)) {
    Write-Host "Godot has not read this project yet. Open it in the Godot editor once, let it" -ForegroundColor Yellow
    Write-Host "finish, and run this again." -ForegroundColor Yellow
    exit 1
}

$arguments = @("--headless", "--path", "`"$root`"", "res://scene/tests/exportgamedata.tscn")
$apiFile = Join-Path $ApiRepo "gamedata.json"
if (Test-Path $apiFile -PathType Leaf) {
    $arguments += @("--", "`"--api=$($apiFile -replace '\\', '/')`"")
} else {
    Write-Host "No API copy at $apiFile - only the game's own file is written." -ForegroundColor Yellow
}

# A settings folder of its own, so an export never touches the player's options
# or login. And Start-Process -Wait, for run_tests.ps1's reason: `&` does not
# wait for Godot.
$appData = $env:APPDATA
$env:APPDATA = Join-Path $env:TEMP "elusion_export"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
try {
    $proc = Start-Process -FilePath $Godot -NoNewWindow -Wait -PassThru -ArgumentList $arguments
} finally {
    $env:APPDATA = $appData
}
Write-Host ""
if ($proc.ExitCode -eq 0) {
    Write-Host "DONE" -ForegroundColor Green
} else {
    Write-Host "THE EXPORT DID NOT FINISH (exit $($proc.ExitCode)) - read what it says above." -ForegroundColor Red
}
exit $proc.ExitCode
