-- 央视影音开机自动播放脚本
-- 原理：启动央视影音 -> 等待窗口加载 -> 模拟点击"播放按钮" -> 可选全屏
-- 依赖：系统「辅助功能」权限（install.sh 会引导开启）

on run
    -- ============ 可配置项 ============
    set appName to "央视影音"
    set appBundleID to "com.cctv.cbox" -- 若启动失败，见 README 排查
    set launchWait to 12               -- 启动后等待秒数（网速慢可调大）
    set clickX to -1                   -- 播放按钮 X 坐标，-1 表示用校准坐标或窗口中心
    set clickY to -1                   -- 播放按钮 Y 坐标
    set enableFullscreen to true       -- 播放后是否自动全屏
    set enableMute to false            -- 是否静音（开机免打扰可设 true）
    -- ==================================

    -- 若代码里没写死坐标，尝试读取校准工具保存的坐标
    if clickX is -1 or clickY is -1 then
        try
            set coordFile to "/tmp/cctv_click_coords.txt"
            set coordContent to read coordFile as «class utf8»
            set coordWords to words of coordContent
            set clickX to (item 1 of coordWords) as integer
            set clickY to (item 2 of coordWords) as integer
            logMessage("已读取校准坐标：" & clickX & "," & clickY)
        end try
    end if

    logMessage("=== 自动播放任务开始 ===")

    -- 1. 启动央视影音
    try
        tell application appName to activate
        logMessage("已启动：" & appName)
    on error errMsg
        logMessage("启动失败，尝试用 Bundle ID：" & errMsg)
        try
            tell application id appBundleID to activate
            logMessage("已通过 Bundle ID 启动")
        on error errMsg2
            logMessage("严重错误：无法启动央视影音 - " & errMsg2)
            return
        end try
    end try

    -- 2. 等待窗口出现
    delay launchWait

    -- 3. 模拟点击播放按钮
    tell application "System Events"
        tell process appName
            if not (exists window 1) then
                logMessage("未找到窗口，请检查 App 是否正常运行")
                return
            end if

            set winPos to position of window 1
            set winSize to size of window 1

            -- 计算点击坐标：配置坐标优先，否则用窗口中心偏移
            if clickX is -1 or clickY is -1 then
                set targetX to (item 1 of winPos) + (item 1 of winSize) / 2
                set targetY to (item 2 of winPos) + (item 2 of winSize) / 2
                logMessage("使用窗口中心坐标：" & targetX & "," & targetY)
            else
                set targetX to clickX
                set targetY to clickY
                logMessage("使用配置坐标：" & targetX & "," & targetY)
            end if

            -- 点击播放按钮
            click at {targetX, targetY}
            logMessage("已点击播放按钮")
        end tell
    end tell

    -- 4. 可选：等待播放开始后全屏
    if enableFullscreen then
        delay 5
        tell application "System Events"
            tell process appName
                try
                    keystroke "f" using {control down, command down}
                    logMessage("已发送全屏快捷键")
                end try
            end tell
        end tell
    end if

    -- 5. 可选：静音
    if enableMute then
        tell application appName to set volume 0
        logMessage("已静音")
    end if

    logMessage("=== 自动播放任务完成 ===")
end run

-- 写日志到 /tmp，方便排查
on logMessage(msg)
    set timestamp to do shell script "date '+%Y-%m-%d %H:%M:%S'"
    do shell script "echo '" & timestamp & " " & msg & "' >> /tmp/cctv_autoplay.log"
end logMessage
