# 央视影音开机自动播放方案

让你的 iMac **开机后自动打开央视影音并播放**，配合前面装的央视影音 Mac 版使用。

## ⚠️ 先看清现实（很重要）

央视影音**没有提供任何自动化接口**（URL Scheme / AppleScript 字典），所以无法直接命令它"播放某频道"。本方案用的是**模拟点击**——脚本开机后打开 App，然后模拟鼠标去点播放按钮。

这意味着：
- ✅ 能做到"开机自动打开 + 自动点播放"
- ⚠️ **脆弱**：App 改版、窗口位置变了、按钮位置变了，点击就会失效，需要重新校准坐标
- ⚠️ 播放的是 App 首页默认推荐内容，**无法指定某个具体频道**（除非该频道入口固定在首页同一位置）

如果你能接受"偶尔需要重新校准"，这个方案可用；如果追求绝对稳定，建议用前面的方案 A（开机自启 + 手动点一下播放）。

## 安装步骤

### 1. 先装央视影音

从 App Store 搜索「央视影音」安装（前面已说明）。

### 2. 运行安装脚本

在「终端」里执行：

```bash
cd CCTVAutoPlay
chmod +x install.sh
./install.sh
```

脚本会依次完成：
1. 检查央视影音是否安装
2. 把脚本装到 `~/.cctv_autoplay/`
3. 配置开机自启（LaunchAgent：开机时 + 每天 08:00 触发）
4. 引导你打开「辅助功能」设置
5. 启动坐标校准

### 3. 授予辅助功能权限（必须）

脚本要模拟点击，必须获得系统的「辅助功能」权限：

- 系统设置 → 隐私与安全性 → **辅助功能**
- 为 **终端**、**脚本编辑器**、以及 **osascript**（如果列表里有）勾选允许

不授权的话，脚本会报错且无法点击。

### 4. 坐标校准（关键）

运行校准工具：

```bash
osascript ~/.cctv_autoplay/calibrate.applescript
```

步骤：
1. 先手动打开央视影音，停在能看到播放按钮的页面
2. 把鼠标移到**播放按钮正中央**
3. 运行脚本，点「记录坐标」

> 校准脚本用 Python 的 Quartz 模块读取鼠标坐标。如果报错缺少模块，先安装 Xcode 命令行工具：`xcode-select --install`，然后 `pip3 install pyobjc-framework-Quartz`。

坐标会保存到 `/tmp/cctv_click_coords.txt`，自动播放脚本运行时会读取它。

### 5. 测试

```bash
# 手动运行一次，看效果
/usr/bin/osascript ~/.cctv_autoplay/autoplay.applescript

# 查看运行日志
tail -f /tmp/cctv_autoplay.log
```

如果播放成功，重启一次 iMac 验证开机自动播放。

## 可调参数

编辑 `~/.cctv_autoplay/autoplay.applescript` 顶部配置项：

| 参数 | 说明 |
|------|------|
| `launchWait` | App 启动后等待秒数，网速慢/机器慢可调大（默认 12） |
| `clickX` / `clickY` | 播放按钮坐标，可直接写死（留 -1 则用校准坐标） |
| `enableFullscreen` | 播放后是否自动全屏（默认 true，用 Control+Command+F） |
| `enableMute` | 是否静音（默认 false） |

每天的触发时间在新版的 plist 里改（默认 08:00）：

```bash
nano ~/Library/LaunchAgents/com.cctv.autoplay.plist
# 改 Hour / Minute 后重新加载：
launchctl unload ~/Library/LaunchAgents/com.cctv.autoplay.plist
launchctl load ~/Library/LaunchAgents/com.cctv.autoplay.plist
```

## 常见问题

| 问题 | 解决 |
|------|------|
| 脚本报"不允许辅助功能" | 去隐私设置给终端/osascript 授权 |
| 点击没反应 | 重新校准坐标；确认 App 窗口位置和校准时一致 |
| App 启动失败 | 检查 App 名称是否为"央视影音"，或修改脚本里的 `appBundleID` |
| 校准时读不到鼠标坐标 | 安装 pyobjc-framework-Quartz，或手动把坐标写进 `autoplay.applescript` |
| 每次播放的是不同内容 | 正常，首页推荐是动态的；本方案无法固定频道 |

## 卸载

```bash
launchctl unload ~/Library/LaunchAgents/com.cctv.autoplay.plist
rm -rf ~/Library/LaunchAgents/com.cctv.autoplay.plist ~/.cctv_autoplay
```

## 文件说明

```
CCTVAutoPlay/
├── autoplay.applescript       主脚本：启动 App + 点击播放 + 全屏
├── calibrate.applescript      校准工具：读取鼠标坐标
├── com.cctv.autoplay.plist    开机自启配置（LaunchAgent）
├── install.sh                 一键安装脚本
└── README.md                  本文档
```
