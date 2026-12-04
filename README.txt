壁纸自动切换说明（Lively Wallpaper）
======================================

一、文件位置（D:\10-Apps\Wallpapers）
- night_space.mp4             夜间动态壁纸（穿越时空/宇宙时空，3440×1440，约 25fps，15 秒循环）
- day_flowermountain.mp4      白天动态壁纸（布吉岛·花与山，3440×1440，约 25fps，15 秒循环）
- switch_wallpaper.ps1        切换脚本，被计划任务调用
- wallpaper_watcher.ps1       常驻兜底监视脚本（见第六节）
- switch_wallpaper.log         每次切换的记录日志
- README.txt                  本说明

二、自动切换时间（和系统深浅色模式对齐）
- 每天 07:00 切白天
- 每天 19:30 切夜间
- 另有 LivelyWallpaper-Logon 任务：每次登录/开机后 25 秒，按当前时段自动校正一次
  （避免关机/睡眠错过了定时点，开机后还停留在上一时段的壁纸）。脚本带重试和校验：
  发出切换命令后会检查播放器是否真的切到目标素材，没切过去会自动重试最多 4 次。

时间在 Windows 计划任务里改：
  1. 按 Win+R，输入 taskschd.msc 回车
  2. 左侧“任务计划程序库”，找到 LivelyWallpaper-Day（白天）、LivelyWallpaper-Night（夜间）、
     LivelyWallpaper-Logon（开机校正）
  3. 双击任务 → “触发器” → 编辑 → 改时间即可

三、以后想换素材
直接把新视频放到本目录，然后用记事本打开 switch_wallpaper.ps1：
- $dayFile   指向白天素材路径
- $nightFile 指向夜间素材路径
保存即可，计划任务不用动。

四、手动切换（不想等定时的时候）
白天：
  "C:\Program Files\Lively Wallpaper\Lively.exe" setwp --file "D:\10-Apps\Wallpapers\day_flowermountain.mp4"
夜间：
  "C:\Program Files\Lively Wallpaper\Lively.exe" setwp --file "D:\10-Apps\Wallpapers\night_space.mp4"

五、注意
- 元气壁纸开机自启的计划任务（kwallpaper）因权限不足没能禁用；
  重启电脑后如果元气自己又跑起来、和 Lively 抢壁纸，在元气软件设置里关掉“开机自启”，
  或以管理员身份运行：schtasks /Change /TN "kwallpaper" /DISABLE
- 两段视频右下角各有一条很细的录屏残留竖条，不影响整体观看。

六、常驻兜底监视（watcher）
- wallpaper_watcher.ps1 每 60 秒检查一次：当前时段该用哪张壁纸、播放器实际在放哪张，
  不一致就自动切过去；Lively 没起来也会顺手拉起。
- 开机自启项名为 LivelyWallpaperWatcher（注册表 HKCU Run），隐藏窗口后台运行。
- 作用：万一计划任务被安全软件/优化软件清掉，watcher 仍会把壁纸校正到当前时段。
- 想彻底关掉兜底：任务管理器启动项里禁用 LivelyWallpaperWatcher，
  或删除注册表 HKCU\...\Run 下的同名值即可。
