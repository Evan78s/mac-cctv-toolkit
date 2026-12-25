#!/bin/bash
# 央视影音开机自动播放 —— 一键安装脚本（在 iMac 上运行）

set -e

echo "======================================"
echo "  央视影音 开机自动播放 · 安装程序"
echo "======================================"
echo ""

# 环境检查
if [[ "$(uname)" != "Darwin" ]]; then
  echo "错误：此脚本只能在 macOS 上运行。"
  exit 1
fi

USERNAME=$(whoami)
HOME_DIR=$(eval echo ~$USERNAME)
INSTALL_DIR="$HOME_DIR/.cctv_autoplay"
AGENT_DIR="$HOME_DIR/Library/LaunchAgents"
PLIST_SRC="$(cd "$(dirname "$0")" && pwd)/com.cctv.autoplay.plist"

echo "当前用户：$USERNAME"
echo ""

# 1. 检查央视影音是否已安装
echo "==> [1/5] 检查央视影音"
if [ ! -d "/Applications/央视影音.app" ] && [ ! -d "/Applications/CBOX.app" ]; then
  echo "  警告：未在 /Applications 找到央视影音。"
  echo "  请先从 App Store 安装「央视影音」再运行本脚本。"
  read -p "  仍要继续安装吗？(y/N) " -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then exit 1; fi
else
  echo "  ✓ 已找到央视影音"
fi

# 2. 安装脚本文件
echo "==> [2/5] 安装脚本文件"
mkdir -p "$INSTALL_DIR"
cp "$(cd "$(dirname "$0")" && pwd)/autoplay.applescript" "$INSTALL_DIR/autoplay.applescript"
cp "$(cd "$(dirname "$0")" && pwd)/calibrate.applescript" "$INSTALL_DIR/calibrate.applescript"
echo "  ✓ 脚本已安装到 $INSTALL_DIR"

# 3. 生成并加载 LaunchAgent
echo "==> [3/5] 配置开机自启"
mkdir -p "$AGENT_DIR"
sed "s|REPLACE_USERNAME|$USERNAME|g" "$PLIST_SRC" > "$AGENT_DIR/com.cctv.autoplay.plist"

# 若已加载则先卸载
if launchctl list | grep -q "com.cctv.autoplay"; then
  launchctl unload "$AGENT_DIR/com.cctv.autoplay.plist" 2>/dev/null || true
fi
launchctl load "$AGENT_DIR/com.cctv.autoplay.plist"
echo "  ✓ 开机自启已配置（开机时 + 每天 08:00 自动播放）"

# 4. 权限引导
echo ""
echo "==> [4/5] 授权「辅助功能」权限（必须）"
echo "  脚本需要此权限才能模拟点击播放按钮。"
echo "  正在打开辅助功能设置面板..."
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
echo ""
echo "  请在弹出的设置中，为「脚本编辑器」或「osascript」勾选允许。"
echo "  如果你用终端运行，也需要勾选「终端」。"
echo ""
read -p "  完成授权后按回车继续..." -r

# 5. 坐标校准
echo ""
echo "==> [5/5] 坐标校准"
echo "  现在开始校准播放按钮位置。"
echo "  会打开央视影音，请把鼠标移到播放按钮中央后记录坐标。"
read -p "  按回车开始校准（需要已授权辅助功能）..." -r

open -a "央视影音" 2>/dev/null || open -a "CBOX" 2>/dev/null || true
sleep 8
/usr/bin/osascript "$INSTALL_DIR/calibrate.applescript" || echo "  校准跳过，可稍后手动运行：$INSTALL_DIR/calibrate.applescript"

echo ""
echo "======================================"
echo "✅ 安装完成！"
echo ""
echo "验证方式："
echo "  launchctl list | grep com.cctv.autoplay"
echo "  手动测试：/usr/bin/osascript $INSTALL_DIR/autoplay.applescript"
echo "  查看日志：tail -f /tmp/cctv_autoplay.log"
echo ""
echo "卸载方式："
echo "  launchctl unload ~/Library/LaunchAgents/com.cctv.autoplay.plist"
echo "  rm -rf ~/Library/LaunchAgents/com.cctv.autoplay.plist ~/.cctv_autoplay"
echo "======================================"
