# find_godot.ps1 - find the Godot engine on this computer. Dot-source it:
#
#     . (Join-Path $PSScriptRoot "tools\find_godot.ps1")
#     $Godot = Find-Godot $Godot      # what the caller was given, or $null
#
# Looks at the path given, then PATH, then the folders below, C:\Godot first
# (where the owner keeps the editor). Answers with the engine's console twin
# when it has one, or $null when there is no engine.
#
# run_tests.ps1 explains the traps: a FOLDER can be named like the .exe, and
# Godot_*_console.exe is only a small starter that needs the real engine beside
# it. ASCII ONLY, as there.

function Find-Godot([string]$Given) {
    if ($Given) {
        if (-not (Test-Path $Given -PathType Leaf)) { return $null }
        if ($Given -notlike "*_console.exe") { return $Given }
        $engine = $Given -replace '_console\.exe$', '.exe'
        if (Test-Path $engine -PathType Leaf) { return $Given }
        return $null
    }

    $onPath = Get-Command godot -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }

    $folders = @(
        "C:\Godot",
        [Environment]::GetFolderPath("Desktop"),
        "$env:USERPROFILE\Downloads",
        "$env:LOCALAPPDATA\Programs",
        "$env:ProgramFiles",
        "${env:ProgramFiles(x86)}"
    ) | Where-Object { $_ -and (Test-Path $_ -PathType Container) } | Select-Object -Unique

    foreach ($folder in $folders) {
        # 10MB tells a ~170MB engine from a ~200KB starter.
        $engine = Get-ChildItem -Path $folder -Filter "Godot*.exe" -File -Recurse -Depth 2 -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike "*_console.exe" -and $_.Length -gt 10MB } |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1
        if ($engine) {
            $twin = Join-Path $engine.DirectoryName ($engine.BaseName + "_console.exe")
            if (Test-Path $twin -PathType Leaf) { return $twin }
            return $engine.FullName
        }
    }
    return $null
}
