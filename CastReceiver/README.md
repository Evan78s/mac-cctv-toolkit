# CastReceiver —— 局域网投屏接收端原型（macOS / Swift 原生）

这是一个可运行的 **macOS 投屏接收端原型**：把你的 iMac 变成一个 **DLNA 媒体渲染器（Media Renderer）**，安卓手机通过系统自带的「投屏 / 无线显示」功能，就能把视频/图片投到这台 Mac 上播放。

界面用 **SwiftUI** 编写，网络层用 **Network.framework + BSD Socket**，无需任何第三方依赖，只需要 Xcode 命令行工具即可编译。

---

## ⚠️ 重要：先看清技术边界

| 手机 | 投屏方式 | 本 App 的角色 |
|------|----------|---------------|
| **安卓** | DLNA（系统投屏通常支持） | ✅ **本 App 直接接收**，视频在 iMac 上播放 |
| **iPhone** | AirPlay（苹果私有协议） | ❌ 无法自研接收端；但 **iMac 系统已内置 AirPlay 接收器**，直接用系统功能投屏即可，无需本 App |

**为什么 iPhone 不能直接投进本 App？**
AirPlay 是苹果私有协议，第三方开发者拿不到接收端 SDK（需加入 Apple 的 AirPlay 开发者计划并通过审核）。好消息是 macOS Monterey 及以后**系统本身就支持 AirPlay 接收**，iPhone 控制中心点「屏幕镜像」就能投到 iMac，体验比自研方案更好。App 里内置了图文引导教你这么做。

**为什么安卓可以？**
DLNA/UPnP 是开放标准，任何设备都能实现。本 App 实现了 SSDP 设备发现 + AVTransport/RenderingControl 服务，因此安卓手机能在投屏列表里看到「CastReceiver on iMac」并把媒体地址交给它播放。

---

## 环境要求

- macOS **13.0 (Ventura)** 或更高版本
- Xcode 命令行工具（提供 `swift` 编译器）。检查方式：

```bash
swift --version
```

如未安装，执行 `xcode-select --install` 或安装 Xcode。

> 说明：本仓库是在 Linux 沙箱中编写的，无法在此编译 macOS 程序。请把整个 `CastReceiver` 目录拷到你的 iMac 上，按下面步骤构建。

---

## 构建与运行

在 iMac 的「终端」里：

```bash
cd CastReceiver
chmod +x build-app.sh
./build-app.sh
open CastReceiver.app
```

脚本会编译 release 版本并打包成 `CastReceiver.app`。也可以临时直接运行而不打包：

```bash
swift run -c release CastReceiver
```

首次运行时，macOS 可能弹出「是否允许访问本地网络」的授权请求，请点**允许**——否则手机发现不了这台 Mac。

---

## 如何用安卓手机投屏

1. 确认手机和 iMac 连接**同一个 Wi-Fi**。
2. 在 iMac 上运行本 App，左侧会显示「本机地址」，如 `192.168.1.23:8080`，状态为「运行中」。
3. 在安卓手机上打开**系统自带的投屏/无线显示**功能（不同品牌名称不同：小米「投屏」、华为「无线投屏」、三星「Smart View」等）。
4. 在设备列表里选择 **「CastReceiver on iMac」**。
5. 在手机上播放一个视频，选择投送到该设备。
6. 视频画面会在 App 右侧播放；左侧「发现的手机」会出现你的手机 IP；底部日志会显示收到的媒体地址。

> 提示：部分手机系统自带的投屏走的是 Miracast（WiFi Direct），这种协议 Mac 不支持，列表里不会出现本 App。此时可换用支持 **DLNA** 的播放器 App（如 BubbleUPnP、Web Video Caster 等），在 App 内选择投屏设备。

---

## 如何用 iPhone 投屏（系统 AirPlay）

1. 在 iMac 上：**系统设置 → 通用 → 隔空投送与接力 → AirPlay 接收器**，设为「所有人」或「仅限同一用户」。
2. 确认 iPhone 和 iMac 连接同一个 Wi-Fi。
3. iPhone 打开**控制中心 → 屏幕镜像**，选择你的 iMac。
4. 或者在视频 App 里点 **AirPlay 图标**，选择你的 iMac 投放视频。

App 左侧的「查看 iPhone 投屏步骤」按钮里有同样的图文说明。

---

## 项目结构

```
CastReceiver/
├── Package.swift                     SwiftPM 项目描述
├── build-app.sh                      一键构建 .app 的脚本
├── README.md                         本文档
└── Sources/CastReceiver/
    ├── main.swift                    App 入口（NSApplication + SwiftUI 宿主）
    ├── AppState.swift                全局状态，串联服务回调与 UI
    ├── Models.swift                  日志/媒体/播放状态等模型
    ├── Utils.swift                   网络与 XML 工具
    ├── SSDPService.swift             UDP 多播 SSDP 设备发现与宣告
    ├── DMRServer.swift               HTTP/SOAP DMR 服务（接收投屏指令）
    ├── DeviceDescription.swift       UPnP 设备描述与服务 SCPD 文档
    ├── PlayerView.swift              AVPlayer 播放视图
    └── ContentView.swift             主界面与 AirPlay 引导
```

---

## 已知限制（这是原型，不是成品）

- **仅接收 DLNA 媒体投屏**，不支持完整屏幕镜像（安卓 Miracast/iPhone AirPlay 都不行）。
- 事件订阅只接受、不主动推送状态变化；部分严格的播放器可能仍可正常播放。
- 不做转码，媒体格式能否播放取决于 `AVPlayer` 是否支持（MP4/H.264/AAC 最常见）。
- 没有代码签名，首次打开若被 Gatekeeper 拦截，可在「系统设置 → 隐私与安全性」里点「仍要打开」。
- 手机投来的媒体 URL 通常指向手机本机，需保持手机与 Mac 网络连通。

---

## 常见问题排查

| 现象 | 可能原因与处理 |
|------|----------------|
| 手机找不到设备 | 未授权本地网络权限；不在同一 Wi-Fi；1900/8080 端口被占用；手机走的是 Miracast 而非 DLNA |
| 找到设备但播放失败 | 媒体格式 AVPlayer 不支持；手机投的是需要鉴权的链接；改用 MP4 源测试 |
| 编译报错找不到 `swift` | 执行 `xcode-select --install` |
| 提示端口被占用 | 关闭其他投屏/媒体服务，或修改 `AppState.swift` 中的 `port` 默认值（同时需与 SSDP 描述一致） |
| 界面黑屏但日志有媒体地址 | 媒体流尚未可访问，或编码不支持，看底部日志的具体地址 |

---

## 后续可扩展方向

- 加入真正的文件接收（HTTP PUT 上传），避免依赖手机本机 URL
- 支持多渲染实例与播放队列
- 用 `NWConnectionGroup` 替代手写 socket，提升多播健壮性
- 做完整的 UPnP 事件推送与 DMR 认证
- 若确实要接收 iPhone 投屏，可评估加入 Apple AirPlay 开发者计划，或改用自研双端 App 推流方案（手机端录屏 + RTMP/WebRTC → Mac 端接收）
