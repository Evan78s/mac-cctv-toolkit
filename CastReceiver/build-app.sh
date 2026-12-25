#!/bin/bash
# CastReceiver 一键构建脚本（在 iMac / Mac 上运行）
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="CastReceiver"
BUNDLE="${APP_NAME}.app"

echo "==> [1/3] 检查 Swift 环境"
if ! command -v swift >/dev/null 2>&1; then
  echo "未找到 swift 命令。请先安装 Xcode 命令行工具："
  echo "  xcode-select --install"
  exit 1
fi
swift --version

echo "==> [2/3] 编译 release 版本"
swift build -c release

echo "==> [3/3] 打包为 ${BUNDLE}"
rm -rf "${BUNDLE}"
mkdir -p "${BUNDLE}/Contents/MacOS"
mkdir -p "${BUNDLE}/Contents/Resources"
cp ".build/release/${APP_NAME}" "${BUNDLE}/Contents/MacOS/${APP_NAME}"

cat > "${BUNDLE}/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>CastReceiver</string>
    <key>CFBundleIdentifier</key>
    <string>local.castreceiver.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>CastReceiver</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>CastReceiver 需要在局域网内发现手机并接收投屏内容</string>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsArbitraryLoads</key>
        <true/>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
</dict>
</plist>
PLIST

echo ""
echo "✅ 构建完成：${BUNDLE}"
echo "运行方式：open ${BUNDLE}"
echo "（也可以临时直接运行：swift run -c release CastReceiver）"
