# Lively Wallpaper 白天/夜间自动切换

基于 [Lively Wallpaper](https://github.com/rocksdanister/lively)（开源免费）的动态壁纸定时切换方案：白天与夜间各用一段视频壁纸，到点自动切换，开机错过定时点也会自动校正。

适配环境：Windows 11 · 3440×1440 带鱼屏 · PowerShell 5.1（计划任务调用）。

## 功能

- **定时切换**：每天 07:00 切白天壁纸（布吉岛·花与山），19:30 切夜间壁纸（穿越时空/宇宙星空），与 PowerToys LightSwitch 深浅色主题时间对齐。
- **开机校正**：登录 25 秒后按当前时段自动选壁纸，解决关机/睡眠错过定时点的问题。
- **切换校验 + 重试**：发出切换命令后检查 mpv 播放器实际加载的素材，未切到目标自动重试（最多 4 次），日志记录 `OK/FAILED`，不会"假装发成功"。
- **常驻兜底 watcher**：每 60 秒核对"当前时段应显示的壁纸"与"实际播放的壁纸"，不一致自动纠正；计划任务被安全/优化软件误删时仍能兜底。

## 仓库结构

```
.
├── README.md               # 本文档
├── switch_wallpaper.ps1    # 切换脚本（day / night / auto 三种模式）
├── wallpaper_watcher.ps1   # 常驻兜底监视脚本
└── .gitignore              # 排除视频素材与运行日志
```

> 视频素材（`day_flowermountain.mp4` 约 20.5 MB、`night_space.mp4` 约 9.9 MB）与运行日志 `switch_wallpaper.log` 不入库，需自行准备，见下文。

## 部署步骤（新机器恢复）

### 1. 准备环境

- 安装 [Lively Wallpaper](https://github.com/rocksdanister/lively/releases)，默认路径 `C:\Program Files\Lively Wallpaper\`。
- 准备两段视频壁纸素材（建议与屏幕分辨率一致，H.264 / yuv420p，短循环），放到 `D:\10-Apps\Wallpapers\`：
  - `day_flowermountain.mp4` — 白天
  - `night_space.mp4` — 夜间
- 将本仓库两个 `.ps1` 脚本放到同一目录。目录不同的话，同步修改脚本内的 `$wallDir` 与任务注册命令中的路径。

### 2. 注册三个计划任务

以当前用户身份运行 PowerShell：

```powershell
$script = "D:\10-Apps\Wallpapers\switch_wallpaper.ps1"
$ps = "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"

$actionDay   = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode day"
$actionNight = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode night"
$actionLogon = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode auto"

$trigDay   = New-ScheduledTaskTrigger -Daily -At "07:00"
$trigNight = New-ScheduledTaskTrigger -Daily -At "19:30"
$trigLogon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$trigLogon.Delay = "PT25S"

$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
$settings  = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

Register-ScheduledTask -TaskName "LivelyWallpaper-Day"   -Action $actionDay   -Trigger $trigDay   -Principal $principal -Settings $settings -Force
Register-ScheduledTask -TaskName "LivelyWallpaper-Night" -Action $actionNight -Trigger $trigNight -Principal $principal -Settings $settings -Force
Register-ScheduledTask -TaskName "LivelyWallpaper-Logon" -Action $actionLogon -Trigger $trigLogon -Principal $principal -Settings $settings -Force
```

| 任务 | 触发 | 作用 |
| --- | --- | --- |
| `LivelyWallpaper-Day` | 每天 07:00 | 切白天壁纸 |
| `LivelyWallpaper-Night` | 每天 19:30 | 切夜间壁纸 |
| `LivelyWallpaper-Logon` | 登录后延迟 25 秒 | 按当前时段校正一次 |

### 3. 注册 watcher 开机自启

```powershell
$runVal = '"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -WindowStyle Hidden -File "D:\10-Apps\Wallpapers\wallpaper_watcher.ps1"'
New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "LivelyWallpaperWatcher" -Value $runVal -PropertyType String -Force
```

同时确认 Lively 本体已设置开机自启（Lively 设置 → General → Start with Windows）。

### 4. 验证

```powershell
# 手动跑一次自动校正，退出码应为 0
powershell -NoProfile -ExecutionPolicy Bypass -File "D:\10-Apps\Wallpapers\switch_wallpaper.ps1" -Mode auto

# 查看日志尾部，应出现 result=OK
Get-Content "D:\10-Apps\Wallpapers\switch_wallpaper.log" -Tail 3

# 确认播放器加载的素材
(Get-CimInstance Win32_Process -Filter "Name='mpv.exe'").CommandLine
```

## 日常使用

### 修改切换时间

`Win+R` → `taskschd.msc` → 任务计划程序库 → 双击对应任务 → 触发器 → 编辑。

注意：`wallpaper_watcher.ps1` 内的时段判断（07:00–19:29 为白天）与任务时间是两套独立配置，改时间需同步修改脚本中这一行：

```powershell
$targetMode = if ($nowMin -ge 7 * 60 -and $nowMin -lt 19 * 60 + 30) { "day" } else { "night" }
```

### 更换素材

替换目录内的 mp4 后，若文件名不变则无需改任何配置；文件名变了需同步修改两个脚本中的 `$dayFile` / `$nightFile` 及 watcher 的 `Get-ActiveWallpaperFile` 匹配名。

### 手动切换

```powershell
& "C:\Program Files\Lively Wallpaper\Lively.exe" setwp --file "D:\10-Apps\Wallpapers\day_flowermountain.mp4"
& "C:\Program Files\Lively Wallpaper\Lively.exe" setwp --file "D:\10-Apps\Wallpapers\night_space.mp4"
```

### 关闭 watcher 兜底

任务管理器 → 启动应用 → 禁用 `LivelyWallpaperWatcher`，并结束对应的隐藏 powershell 进程；或删除注册表 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` 下的同名值。

## 设计说明与踩坑记录

1. **为什么不用元气壁纸的自动切换**：其 VIP 功能锁定，且本地缓存为私有加密容器（无标准 MP4 结构），外部播放器无法读取；故改用开源 Lively + 自录素材。
2. **开机竞态**：Lively 刚启动时内部 IPC 未就绪，此时发送 `setwp` 会被静默丢弃。因此登录任务延迟 25 秒，脚本先等进程出现再额外等 8 秒，且发送后校验实际播放素材、失败重试。
3. **计划任务可能被优化软件清除**：实测三个任务曾被整机清理（来源未确证，机器装有 360 安全卫士）。watcher 走注册表 Run 自启作为第二通道兜底。使用 360「优化加速」时请将 `LivelyWallpaper-*` 任务与 `LivelyWallpaperWatcher` 启动项设为保持启用/信任。
4. **脚本必须纯 ASCII**：计划任务用 Windows PowerShell 5.1 执行，UTF-8 无 BOM 的中文注释会乱码导致解析失败（历史退出码 1 的原因），故脚本内注释与日志均为英文。
5. **PowerShell 5.1 变量后接冒号**：`"$i:"` 会被解析为驱动器限定变量而报错，需写成 `"${i}:"`。
6. **素材已知瑕疵**：两段视频为桌面录屏所得，右下角各有一条极细的录屏残留竖条，不影响观看；循环衔接基本无跳变。

## 遗留事项

- 元气壁纸的开机计划任务 `kwallpaper` 因 ACL 限制无法以普通用户身份禁用。如与 Lively 抢占壁纸，在元气软件设置内关闭"开机自启"，或以管理员执行：
  ```powershell
  schtasks /Change /TN "kwallpaper" /DISABLE
  ```

## License

个人配置备份仓库，脚本可自由取用。视频素材为个人录屏，不随仓库分发。
