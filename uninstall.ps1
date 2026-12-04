# One-click uninstaller: removes tasks, watcher autostart and watcher process.
# Wallpaper assets and Lively itself are left untouched.

$ErrorActionPreference = "Continue"
Write-Host "== Lively wallpaper auto-switch uninstaller ==" -ForegroundColor Cyan

foreach ($n in @("LivelyWallpaper-Day", "LivelyWallpaper-Night", "LivelyWallpaper-Logon")) {
    Unregister-ScheduledTask -TaskName $n -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Task removed: $n"
}

Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "LivelyWallpaperWatcher" -ErrorAction SilentlyContinue
Write-Host "Watcher autostart removed."

Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match 'wallpaper_watcher\.ps1' } | ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
    Write-Host "Watcher process stopped (PID $($_.ProcessId))."
}

Write-Host "Done. Current wallpaper stays as-is; Lively keeps running." -ForegroundColor Green
