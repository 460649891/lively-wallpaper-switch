# Lively Wallpaper 白天/夜间自动切换

基于 [Lively Wallpaper](https://github.com/rocksdanister/lively)（开源免费）的动态壁纸定时切换方案：白天与夜间各用一段视频壁纸，到点自动切换，开机错过定时点也会自动校正。**一键安装，无需改任何路径**——整个目录放哪都行。

适配环境：Windows 10/11 · 自带 Windows PowerShell 5.1，无其他依赖。素材为 3440×1440 带鱼屏录制，其他分辨率可用但建议换成自己的素材。

## 效果预览

**白天 · 布吉岛-花与山**（07:30–17:59）

![白天花海预览](docs/preview_day.jpg)

**夜间 · 穿越时空**（18:00–次日 07:29）

![夜间星空预览](docs/preview_night.jpg)

> 预览图为视频第 2 秒抽帧；完整动态效果请下载 [`day_flowermountain.mp4`](day_flowermountain.mp4) / [`night_space.mp4`](night_space.mp4) 用播放器查看。

## 一键安装（3 步搞定）

1. 安装 [Lively Wallpaper](https://github.com/rocksdanister/lively/releases)（默认安装即可，脚本会自动探测安装位置），并在其设置中开启 *Start with Windows*。
2. 下载本仓库：`Code → Download ZIP` 解压到**任意目录**（或 `git clone`）。
3. **双击 `install.bat`**。看到绿色 `Done.` 即完成。

安装脚本会自动完成：注册 07:30 / 18:00 / 登录后校正三个计划任务 → 注册 watcher 兜底自启 → 立即按当前时段切好壁纸。重复运行安全（幂等覆盖）。

卸载：双击 `uninstall.bat`，移除全部任务与自启项，壁纸和 Lively 本体保持原样。

## 功能

- **定时切换**：每天 07:30 切白天壁纸，18:00 切夜间壁纸，与 PowerToys LightSwitch 深浅色主题时间对齐。
- **开机校正**：登录 25 秒后按当前时段自动选壁纸，解决关机/睡眠错过定时点的问题。
- **切换校验 + 重试**：发出切换命令后检查 mpv 播放器实际加载的素材，未切到目标自动重试（最多 4 次），日志记录 `OK/FAILED`，不会"假装发成功"。
- **常驻兜底 watcher**：每 60 秒核对"当前时段应显示的壁纸"与"实际播放的壁纸"，不一致自动纠正；计划任务被安全/优化软件误删时仍能兜底。

## 仓库结构

```
.
├── install.bat / install.ps1      # 一键安装（注册任务 + 自启 + 立即校正）
├── uninstall.bat / uninstall.ps1  # 一键卸载
├── switch_wallpaper.ps1           # 切换脚本（day / night / auto）
├── wallpaper_watcher.ps1          # 常驻兜底监视脚本
├── day_flowermountain.mp4         # 白天素材（3440×1440 / 15s 循环，约 20.5 MB）
├── night_space.mp4                # 夜间素材（3440×1440 / 15s 循环，约 9.9 MB）
├── docs/                          # 效果预览图（视频抽帧）
└── README.md
```

**路径零配置**：所有脚本以自身所在目录（`$PSScriptRoot`）定位素材和日志，Lively 安装位置按常见路径自动探测。换目录、换机器、换用户名都不用改脚本。

## 自定义

### 换自己的壁纸素材

把两段视频放进本目录，命名为 `day_flowermountain.mp4` / `night_space.mp4` 覆盖即可，其他什么都不用改。想用别的文件名：`switch_wallpaper.ps1` 支持 `-DayFile` / `-NightFile` / `-LivelyExe` 参数覆盖默认值（需同步改任务注册参数与 watcher 中的文件名）。建议素材与屏幕分辨率一致、H.264/yuv420p、短循环。

### 修改切换时间

现在的时间：**白天 07:30 开始，夜间 18:00 开始**。要改的话只有三处，都改完最稳：

1. `Win+R` → `taskschd.msc` → 双击 `LivelyWallpaper-Day` / `LivelyWallpaper-Night` → 触发器 → 编辑。
2. `install.ps1` 第 13–14 行的 `$dayTime` / `$nightTime`（这样重新装一次也保持一致）。
3. `switch_wallpaper.ps1` 与 `wallpaper_watcher.ps1` 里这两行，数字用"分钟"表示：

```powershell
$dayStartMin   = 7 * 60 + 30      # 07:30 开始白天
$nightStartMin = 18 * 60          # 18:00 开始夜间
```

改完重启 watcher（任务管理器结束隐藏的 powershell，或重新双击 `install.bat`）让它生效。

### 手动切换 / 验证

在本目录打开 PowerShell：

```powershell
# 按当前时段自动校正（退出码 0 = 成功）
powershell -NoProfile -ExecutionPolicy Bypass -File .\switch_wallpaper.ps1 -Mode auto

# 查看日志尾部，应出现 result=OK
Get-Content .\switch_wallpaper.log -Tail 3

# 确认播放器实际加载的素材
(Get-CimInstance Win32_Process -Filter "Name='mpv.exe'").CommandLine
```

## 手动部署（不想用一键脚本时）

<details>
<summary>展开手动步骤</summary>

以当前用户身份在本目录打开 PowerShell（`$PWD` 即当前目录，无写死路径）：

```powershell
$script = Join-Path $PWD "switch_wallpaper.ps1"
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"

$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
$settings  = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)

$actionDay   = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode day"
$actionNight = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode night"
$actionLogon = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Mode auto"

$trigLogon = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$trigLogon.Delay = "PT25S"

Register-ScheduledTask -TaskName "LivelyWallpaper-Day"   -Action $actionDay   -Trigger (New-ScheduledTaskTrigger -Daily -At "07:30") -Principal $principal -Settings $settings -Force
Register-ScheduledTask -TaskName "LivelyWallpaper-Night" -Action $actionNight -Trigger (New-ScheduledTaskTrigger -Daily -At "18:00") -Principal $principal -Settings $settings -Force
Register-ScheduledTask -TaskName "LivelyWallpaper-Logon" -Action $actionLogon -Trigger $trigLogon -Principal $principal -Settings $settings -Force

# watcher 自启
$watcher = Join-Path $PWD "wallpaper_watcher.ps1"
$runVal = '"' + $ps + '" -NoProfile -WindowStyle Hidden -File "' + $watcher + '"'
New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "LivelyWallpaperWatcher" -Value $runVal -PropertyType String -Force
```

同时确认 Lively 本体已开启开机自启（设置 → General → Start with Windows）。

</details>

## 设计说明与踩坑记录

1. **为什么不用元气壁纸的自动切换**：其 VIP 功能锁定，且本地缓存为私有加密容器（无标准 MP4 结构），外部播放器无法读取；故改用开源 Lively + 自录素材。
2. **开机竞态**：Lively 刚启动时内部 IPC 未就绪，此时发送 `setwp` 会被静默丢弃。因此登录任务延迟 25 秒，脚本先等进程出现再额外等 8 秒，且发送后校验实际播放素材、失败重试。
3. **计划任务可能被优化软件清除**：实测三个任务曾被整机清理（来源未确证，机器装有 360 安全卫士）。watcher 走注册表 Run 自启作为第二通道兜底。使用 360「优化加速」时请将 `LivelyWallpaper-*` 任务与 `LivelyWallpaperWatcher` 启动项设为保持启用/信任。
4. **脚本必须纯 ASCII**：计划任务用 Windows PowerShell 5.1 执行，UTF-8 无 BOM 的中文注释会乱码导致解析失败（历史退出码 1 的原因），故脚本内注释与日志均为英文。
5. **PowerShell 5.1 变量后接冒号**：`"$i:"` 会被解析为驱动器限定变量而报错，需写成 `"${i}:"`。
6. **素材已知瑕疵**：两段视频为桌面录屏所得，右下角各有一条极细的录屏残留竖条，不影响观看；循环衔接基本无跳变。

## 常见问题

- **装过元气壁纸等其他壁纸软件**：先在对方设置里关闭"开机自启"，避免抢占壁纸；其计划任务（如 `kwallpaper`）可能因 ACL 无法用普通用户禁用，可管理员执行 `schtasks /Change /TN "kwallpaper" /DISABLE`。
- **安装报 `Lively Wallpaper not found`**：先装 Lively；若装在非常规位置，给 `switch_wallpaper.ps1` 传 `-LivelyExe` 参数。
- **壁纸没按时切**：看本目录 `switch_wallpaper.log` 尾部；`FAILED` 多为 Lively 未运行或素材缺失，任务被优化软件删了就重新双击 `install.bat`。

## License

脚本可自由取用（MIT）。视频素材为个人录屏，仅供个人使用，请勿商用或二次分发。
