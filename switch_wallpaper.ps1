param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("day", "night", "auto")]
    [string]$Mode,

    # Optional overrides; by default assets sit next to this script.
    [string]$DayFile = "",
    [string]$NightFile = "",
    [string]$LivelyExe = ""
)

# Hide the console window when launched by Task Scheduler, so switching
# wallpapers no longer flashes a black PowerShell window on screen.
try {
    if (-not ('Win32.ConsoleHelper' -as [type])) {
        Add-Type -Namespace Win32 -Name ConsoleHelper -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("kernel32.dll")]
public static extern System.IntPtr GetConsoleWindow();
[System.Runtime.InteropServices.DllImport("user32.dll")]
public static extern bool ShowWindow(System.IntPtr hWnd, int nCmdShow);
'@ -ErrorAction Stop
    }
    $consoleHandle = [Win32.ConsoleHelper]::GetConsoleWindow()
    if ($consoleHandle -ne [System.IntPtr]::Zero) {
        [Win32.ConsoleHelper]::ShowWindow($consoleHandle, 0) | Out-Null  # SW_HIDE
    }
} catch {
    # Non-console host or API unavailable: safe to continue without hiding.
}

# Switch Lively wallpaper by time phase. Portable: paths resolve from the
# script location, so the whole folder can live anywhere on any machine.
$wallDir = $PSScriptRoot
if (-not $DayFile)   { $DayFile   = Join-Path $wallDir "day_flowermountain.mp4" }
if (-not $NightFile) { $NightFile = Join-Path $wallDir "night_space.mp4" }
if (-not $LivelyExe) {
    $candidates = @(
        "$env:ProgramFiles\Lively Wallpaper\Lively.exe",
        "${env:ProgramFiles(x86)}\Lively Wallpaper\Lively.exe",
        "$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe"
    )
    $LivelyExe = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
$logFile = Join-Path $wallDir "switch_wallpaper.log"

# Phase boundaries (minutes from midnight). Keep in sync with the scheduled
# tasks and wallpaper_watcher.ps1. Default: day 07:30-17:59, night 18:00-07:29.
$dayStartMin   = 7 * 60 + 30
$nightStartMin = 18 * 60

function Write-Log($msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg
    Add-Content -Path $logFile -Value $line -Encoding UTF8
}

# Returns the wallpaper file name currently played by mpv, or $null
function Get-ActiveWallpaperFile {
    $m = Get-CimInstance Win32_Process -Filter "Name='mpv.exe'" -ErrorAction SilentlyContinue
    if (-not $m) { return $null }
    foreach ($f in @($DayFile, $NightFile)) {
        $base = [regex]::Escape((Split-Path $f -Leaf))
        if ($m.CommandLine -match $base) { return (Split-Path $f -Leaf) }
    }
    return $null
}

try {
    if (-not $LivelyExe -or -not (Test-Path $LivelyExe)) {
        Write-Log "ERROR: Lively.exe not found. Install Lively Wallpaper or pass -LivelyExe."
        exit 1
    }

    $proc = Get-Process -Name "Lively" -ErrorAction SilentlyContinue
    if (-not $proc) {
        Write-Log "Lively not running, starting..."
        Start-Process $LivelyExe
        # Wait up to 30s for the Lively process to appear
        $waited = 0
        while (-not (Get-Process -Name "Lively" -ErrorAction SilentlyContinue) -and $waited -lt 30) {
            Start-Sleep -Seconds 2
            $waited += 2
        }
        # Extra settle time so the Lively IPC/server is ready before sending CLI
        Start-Sleep -Seconds 8
    }

    # auto: pick by current time of day (day 07:30-17:59, night otherwise)
    if ($Mode -eq "auto") {
        $nowMin = (Get-Date).Hour * 60 + (Get-Date).Minute
        $Mode = if ($nowMin -ge $dayStartMin -and $nowMin -lt $nightStartMin) { "day" } else { "night" }
    }

    $target = if ($Mode -eq "night") { $NightFile } else { $DayFile }
    $targetBase = Split-Path $target -Leaf

    if (-not (Test-Path $target)) {
        Write-Log "ERROR: asset not found: $target"
        exit 1
    }

    # Retry send + verify: early-boot race can drop the first setwp command
    $ok = $false
    for ($i = 1; $i -le 4; $i++) {
        & $LivelyExe setwp --file $target | Out-Null
        Start-Sleep -Seconds 4
        $active = Get-ActiveWallpaperFile
        if ($active -eq $targetBase) { $ok = $true; break }
        Write-Log "Attempt ${i}: active=$active expected=$targetBase, retry..."
        Start-Sleep -Seconds 5
    }

    Write-Log ("Switch mode=$Mode -> $target, result=" + $(if ($ok) { 'OK' } else { 'FAILED' }))
    if (-not $ok) { exit 1 }
}
catch {
    Write-Log ("EXCEPTION: " + $_.Exception.Message)
    exit 1
}
