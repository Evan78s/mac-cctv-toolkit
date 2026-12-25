import SwiftUI

struct ContentView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VSplitView {
            HSplitView {
                sidebar
                mainArea
            }
            logPanel
                .frame(minHeight: 130, idealHeight: 175, maxHeight: 280)
        }
        .sheet(isPresented: $state.showingAirPlayGuide) {
            AirPlayGuideView()
        }
    }

    // MARK: - 左侧栏
    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                statusSection
                Divider()
                instructionSection
                Divider()
                devicesSection
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minWidth: 290, idealWidth: 330)
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("接收服务", systemImage: "server.rack")
                    .font(.headline)
                Spacer()
                Circle()
                    .fill(state.isRunning ? Color.green : Color.red)
                    .frame(width: 10, height: 10)
            }
            infoLine("状态", state.isRunning ? "运行中" : "已停止")
            infoLine("本机地址", "\(state.localIP):\(state.port)")
            infoLine("设备类型", "MediaRenderer")
            infoLine("播放状态", state.playbackState.rawValue)
        }
    }

    private var instructionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("如何投屏", systemImage: "questionmark.circle")
                .font(.headline)

            Group {
                Text("安卓手机（DLNA）")
                    .font(.system(size: 12, weight: .semibold))
                Text("1. 手机与 iMac 连同一个 Wi-Fi\n2. 打开手机的「无线投屏 / 投屏」\n3. 选择「CastReceiver on iMac」\n4. 选择视频播放，画面将显示在右侧")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Divider().padding(.vertical, 2)

            Group {
                Text("iPhone（AirPlay）")
                    .font(.system(size: 12, weight: .semibold))
                Text("iPhone 用系统 AirPlay 投屏，iMac 已内置接收器，无需本 App。点击查看操作步骤：")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Button("查看 iPhone 投屏步骤") {
                    state.showingAirPlayGuide = true
                }
                .font(.system(size: 11))
            }
        }
    }

    private var devicesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("发现的手机 (\(state.controlPoints.count))", systemImage: "iphone")
                .font(.headline)
            if state.controlPoints.isEmpty {
                Text("等待手机发起投屏…")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            } else {
                ForEach(state.controlPoints) { point in
                    HStack(spacing: 8) {
                        Image(systemName: "iphone")
                            .foregroundColor(.accentColor)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(point.name).font(.system(size: 12))
                            Text(point.address)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    private func infoLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundColor(.secondary)
                .frame(width: 72, alignment: .leading)
            Text(value)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
        }
        .font(.system(size: 12))
    }

    // MARK: - 主区域
    private var mainArea: some View {
        VStack(spacing: 0) {
            playerArea
            controlBar
        }
        .frame(minWidth: 440)
    }

    private var playerArea: some View {
        ZStack {
            if state.media.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "tv.and.hifispeaker.fill")
                        .font(.system(size: 56))
                        .foregroundColor(.secondary)
                    Text("等待投屏")
                        .font(.title2)
                        .fontWeight(.medium)
                    Text("安卓手机用 DLNA 投屏，iPhone 用系统 AirPlay")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            } else {
                PlayerView(url: state.mediaURLToPlay,
                           isPlaying: state.playbackState == .playing)
                    .id(state.mediaURLToPlay)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.88))
        .cornerRadius(10)
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }

    private var controlBar: some View {
        HStack(spacing: 10) {
            Image(systemName: state.playbackState.icon)
                .foregroundColor(.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(state.media.title)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Text(state.media.uri.isEmpty ? "暂无媒体" : state.media.uri)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Label("\(state.volume)%", systemImage: "speaker.wave.2")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - 日志面板
    private var logPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("运行日志", systemImage: "list.bullet")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button("清空") { state.clearLogs() }
                    .font(.system(size: 11))
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 3) {
                    ForEach(state.logs) { log in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(log.time)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)
                            Text(log.level.symbol)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(logColor(log.level))
                                .frame(width: 12)
                            Text(log.message)
                                .font(.system(size: 11))
                        }
                    }
                }
            }
        }
        .padding(10)
    }

    private func logColor(_ level: LogLevel) -> Color {
        switch level {
        case .info: return .secondary
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}

// MARK: - iPhone AirPlay 使用引导
struct AirPlayGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("iPhone 投屏到 iMac", systemImage: "airplayvideo")
                    .font(.title2)
                    .fontWeight(.semibold)
                Spacer()
                Button { dismiss() } label {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
            }

            Text("iPhone 的屏幕镜像使用 AirPlay 协议。苹果没有向第三方开放 AirPlay 接收端 SDK，所以本 App 无法直接接收 iPhone 投屏。好消息是：你的 iMac 系统已经内置 AirPlay 接收器，按下面几步就能投：")
                .font(.system(size: 13))
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                guideStep("1", "iMac 和 iPhone 连接同一个 Wi-Fi")
                guideStep("2", "iMac：系统设置 → 通用 → 隔空投送与接力 → 打开「AirPlay 接收器」并设为「所有人」")
                guideStep("3", "iPhone：控制中心 → 屏幕镜像 → 选择你的 iMac")
                guideStep("4", "视频 App 里也可以直接点 AirPlay 图标选择 iMac 投放")
            }

            Text("说明：AirPlay 投屏的画面由 iMac 系统直接渲染，不经过本 App；本 App 负责接收安卓 DLNA 投屏。")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            HStack {
                Spacer()
                Button("知道了") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 470)
    }

    private func guideStep(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 20, height: 20)
                .background(Color.accentColor)
                .clipShape(Circle())
            Text(text).font(.system(size: 12))
        }
    }
}
