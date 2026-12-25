-- 坐标校准工具
-- 作用：帮你找到央视影音"播放按钮"在屏幕上的精确坐标，并写入 autoplay.applescript
-- 用法：先手动打开央视影音到首页（能看到播放按钮），再运行本脚本

on run
    display dialog "校准步骤：" & return & return & ¬
        "1. 先手动打开央视影音，停在能看到播放按钮的页面" & return & ¬
        "2. 把鼠标移到播放按钮正中央" & return & ¬
        "3. 点下面的「记录坐标」按钮（鼠标位置会被读取）" & return & return & ¬
        "注意：需要已授予「辅助功能」权限给「脚本编辑器」或 osascript。" buttons {"取消", "记录坐标"} default button "记录坐标"

    -- 读取当前鼠标位置
    set mousePos to do shell script "/usr/bin/python3 -c 'import Quartz; p=Quartz.CGEventGetLocation(Quartz.CGEventCreate(None)); print(int(p.x), int(p.y))'"

    if mousePos is "" then
        display dialog "读取鼠标坐标失败。请确认已安装 Xcode 命令行工具，且已授予辅助功能权限。" buttons {"知道了"}
        return
    end if

    set {x, y} to words of mousePos
    set x to item 1 of {x}
    set y to item 1 of {y}

    display dialog "读取到的坐标：X=" & x & "  Y=" & y & return & return & ¬
        "请确认鼠标当时确实停在播放按钮中央。确认后会把这个坐标写入自动播放脚本。" buttons {"重新校准", "确认写入"} default button "确认写入"
    set userChoice to button returned of result
    if userChoice is "重新校准" then
        run
        return
    end if

    -- 写入配置文件（供 autoplay.applescript 读取）
    set configPath to "/tmp/cctv_click_coords.txt"
    do shell script "echo '" & x & " " & y & "' > " & quoted form of configPath
    display dialog "坐标已保存！" & return & return & ¬
        "现在运行 install.sh 完成安装，或手动把坐标填进 autoplay.applescript 的 clickX / clickY。" buttons {"好的"}
end run
