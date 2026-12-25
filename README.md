# mac-cctv-toolkit

在 iMac 上观看央视 / 央视频内容的相关工具集合。

## 背景

需求源自「把手机上的央视频投屏到 iMac」，排查后发现：

- 央视频 App 内投屏走私有协议 / DLNA，且 iMac 默认不是 DLNA 电视，手机找不到设备；
- iPhone 屏幕镜像走 AirPlay，iMac 系统自带接收器，但部分版权内容会黑屏；
- 最优解其实是**直接在 iMac 装官方原生「央视影音」App**（App Store 可下载），绕开投屏。

本仓库保存了过程中产出的两个工具，供参考或按需使用。

## 目录

| 目录 | 说明 | 状态 |
|---|---|---|
| [`CCTVAutoPlay/`](CCTVAutoPlay/) | 央视影音开机自动播放方案（AppleScript + LaunchAgent），开机自动打开 App 并模拟点击播放按钮 | 可在 iMac 上按说明部署；模拟点击依赖坐标校准，App 改版后需重新校准 |
| [`CastReceiver/`](CastReceiver/) | 自研 DLNA 投屏接收端原型（Swift 5.9 + SwiftUI），把 iMac 伪装成 MediaRenderer 接收安卓 DLNA 投屏 | 原型源码，未编译验证；对央视频私有协议大概率不适用，仅作技术探索 |

## 注意

两个脚本 / 源码均在 Linux 环境下编写，**未在 macOS 真机上编译或实测**，部署时如遇报错欢迎提 Issue。
