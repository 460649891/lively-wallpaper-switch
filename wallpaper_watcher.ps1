# Resident fallback watcher: keeps the wallpaper matching the current time phase.
# Runs in the background; the scheduled tasks remain the primary switchers.
# Portable: assets resolve from the script location; Lively is auto-detected.
$wallDir   = $PSScriptRoot
$dayFile   = Join-Path $wallDir "day_flowermountain.mp4"
$nightFile = Join-Path $wallDir "night_space.mp4"
$logFile   = Join-Path $wallDir "switch_wallpaper.log"
$candidates = @(
    "$env:ProgramFiles\Lively Wallpaper\Lively.exe",
    "${env:ProgramFiles(x86)}\Lively Wallpaper\Lively.exe",
    "$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe"
)
$livelyExe = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1

function Write-Log($msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg
    Add-Content -Path $logFile -Value $line -Encoding UTF8
}

function Get-ActiveWallpaperFile {
    $m = Get-CimInstance Win32_Process -Filter "Name='mpv.exe'" -ErrorAction SilentlyContinue
    if (-not $m) { return $null }
    foreach ($f in @($dayFile, $nightFile)) {
        $base = [regex]::Escape((Split-Path $f -Leaf))
        if ($m.CommandLine -match $base) { return (Split-Path $f -Leaf) }
    }
    return $null
}

if (-not $livelyExe) {
    Write-Log "Watcher ERROR: Lively.exe not found, exiting."
    exit 1
}

while ($true) {
    try {
        $proc = Get-Process -Name "Lively" -ErrorAction SilentlyContinue
        if (-not $proc) {
            Start-Process $livelyExe
            Start-Sleep -Seconds 8
        }
        $nowMin = (Get-Date).Hour * 60 + (Get-Date).Minute
        $targetMode = if ($nowMin -ge 7 * 60 -and $nowMin -lt 19 * 60 + 30) { "day" } else { "night" }
        $target = if ($targetMode -eq "night") { $nightFile } else { $dayFile }
        $targetBase = Split-Path $target -Leaf
        $active = Get-ActiveWallpaperFile
        if ($active -ne $targetBase) {
            & $livelyExe setwp --file $target | Out-Null
            Start-Sleep -Seconds 4
            Write-Log ("Watcher: drift detected, switched to " + $targetBase)
        }
    }
    catch {
        Write-Log ("Watcher exception: " + $_.Exception.Message)
    }
    Start-Sleep -Seconds 60
}
