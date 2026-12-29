# One-click installer for Lively day/night wallpaper auto-switch.
# Registers 3 scheduled tasks + watcher autostart, then applies the
# correct wallpaper for the current time phase. Safe to re-run.
# ASCII only: Windows PowerShell 5.1 parses BOM-less UTF-8 CJK as garbage.
#
# To change the switch times, edit the two times below AND the matching
# $dayStartMin / $nightStartMin lines in switch_wallpaper.ps1 and
# wallpaper_watcher.ps1, then run this script again.

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$ps   = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"

$dayTime   = "07:30"
$nightTime = "18:00"

Write-Host "== Lively wallpaper auto-switch installer ==" -ForegroundColor Cyan
Write-Host "Install dir: $root"
Write-Host "Day starts $dayTime / Night starts $nightTime"

# 1. Check assets
$dayFile   = Join-Path $root "day_flowermountain.mp4"
$nightFile = Join-Path $root "night_space.mp4"
foreach ($f in @($dayFile, $nightFile)) {
    if (-not (Test-Path $f)) { throw "Missing asset: $f" }
}

# 2. Check Lively
$candidates = @(
    "$env:ProgramFiles\Lively Wallpaper\Lively.exe",
    "${env:ProgramFiles(x86)}\Lively Wallpaper\Lively.exe",
    "$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe"
)
$livelyExe = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $livelyExe) { throw "Lively Wallpaper not found. Install it first: https://github.com/rocksdanister/lively/releases" }
Write-Host "Lively found: $livelyExe"

# 3. Register scheduled tasks (idempotent, -Force overwrites)
$script = Join-Path $root "switch_wallpaper.ps1"
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
$settings  = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

$specs = @(
    @{ Name = "LivelyWallpaper-Day";   Mode = "day";   At = $dayTime;   Desc = "Switch to day wallpaper at $dayTime" },
    @{ Name = "LivelyWallpaper-Night"; Mode = "night"; At = $nightTime; Desc = "Switch to night wallpaper at $nightTime" }
)
foreach ($s in $specs) {
    $action = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode $($s.Mode)"
    $trigger = New-ScheduledTaskTrigger -Daily -At $s.At
    Register-ScheduledTask -TaskName $s.Name -Description $s.Desc -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force | Out-Null
    Write-Host "Task registered: $($s.Name) at $($s.At)"
}
$trigLogon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$trigLogon.Delay = "PT25S"
$actionLogon = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode auto"
Register-ScheduledTask -TaskName "LivelyWallpaper-Logon" -Description "Correct wallpaper by time phase after logon" -Action $actionLogon -Trigger $trigLogon -Principal $principal -Settings $settings -Force | Out-Null
Write-Host "Task registered: LivelyWallpaper-Logon"

# 4. Watcher autostart (registry Run); restart it so new boundaries apply
$watcher = Join-Path $root "wallpaper_watcher.ps1"
$runVal = '"' + $ps + '" -NoProfile -WindowStyle Hidden -File "' + $watcher + '"'
New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "LivelyWallpaperWatcher" -Value $runVal -PropertyType String -Force | Out-Null
Write-Host "Watcher autostart registered: LivelyWallpaperWatcher"

Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'wallpaper_watcher\.ps1' } | ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    Write-Host "Old watcher stopped (PID $($_.ProcessId))."
}
Start-Process $ps -ArgumentList ('-NoProfile -WindowStyle Hidden -File "' + $watcher + '"')
Write-Host "Watcher started."

# 5. Apply the correct wallpaper right now
Write-Host "Applying wallpaper for current time phase..."
& $ps -NoProfile -ExecutionPolicy Bypass -File $script -Mode auto
if ($LASTEXITCODE -ne 0) { throw "Initial switch failed, see $(Join-Path $root 'switch_wallpaper.log')" }

Write-Host ""
Write-Host "Done. Day from $dayTime / Night from $nightTime, auto-correct on logon, watcher fallback active." -ForegroundColor Green
Write-Host "Log: $(Join-Path $root 'switch_wallpaper.log')"
