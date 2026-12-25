import Foundation
import SwiftUI

// MARK: - 全局状态
// 服务的回调发生在后台队列，所有 UI 状态更新都切回主线程执行。
final class AppState: ObservableObject {

    // 服务状态
    @Published var isRunning = false
    @Published var localIP = "获取中…"
    @Published var port: UInt16 = 8080

    // 投屏内容
    @Published var media = MediaInfo()
    @Published var playbackState: PlaybackState = .noMedia
    @Published private(set) var mediaURLToPlay = ""
    @Published var volume = 70

    // 局域网里发现的控制点（手机）
    @Published var controlPoints: [ControlPoint] = []

    // 界面
    @Published var logs: [LogEntry] = []
    @Published var showingAirPlayGuide = false

    private let dmr = DMRServer.shared
    private let ssdp = SSDPService.shared

    var descriptionURL: String {
        "http://\(localIP):\(port)/description.xml"
    }

    // MARK: 启动服务
    func startServices() {
        localIP = NetworkUtils.localIPAddress() ?? "127.0.0.1"
        log("本机局域网地址：\(localIP)", level: .info)

        bindCallbacks()

        do {
            try dmr.start(port: port)
            log("DMR 服务已监听端口 \(port)", level: .success)
        } catch {
            log("DMR 服务启动失败：\(error.localizedDescription)", level: .error)
            return
        }

        do {
            try ssdp.start(descriptionURL: descriptionURL)
            log("SSDP 发现服务已启动，设备描述：\(descriptionURL)", level: .success)
        } catch {
            log("SSDP 启动失败：\(error.localizedDescription)", level: .error)
        }

        isRunning = true
        log("等待手机投屏…（安卓用 DLNA，iPhone 用系统 AirPlay）", level: .info)
    }

    func stopServices() {
        ssdp.stop()
        dmr.stop()
        isRunning = false
        log("服务已停止", level: .warning)
    }

    // MARK: 回调绑定（服务回调在后台线程，统一切回主线程更新 UI）
    private func bindCallbacks() {
        dmr.onLog = { [weak self] message, level in
            Self.onMain { self?.log(message, level: level) }
        }
        ssdp.onLog = { [weak self] message, level in
            Self.onMain { self?.log(message, level: level) }
        }
        dmr.onControlPoint = { [weak self] name, address in
            Self.onMain { self?.registerControlPoint(name: name, address: address) }
        }
        ssdp.onControlPoint = { [weak self] name, address in
            Self.onMain { self?.registerControlPoint(name: name, address: address) }
        }
        dmr.onSetMedia = { [weak self] uri, metadata in
            Self.onMain { self?.setMedia(uri: uri, metadata: metadata) }
        }
        dmr.onPlay = { [weak self] in
            Self.onMain {
                self?.playbackState = .playing
                self?.log("收到播放指令", level: .info)
            }
        }
        dmr.onPause = { [weak self] in
            Self.onMain {
                self?.playbackState = .paused
                self?.log("收到暂停指令", level: .info)
            }
        }
        dmr.onStop = { [weak self] in
            Self.onMain {
                self?.playbackState = .stopped
                self?.mediaURLToPlay = ""
                self?.log("收到停止指令", level: .info)
            }
        }
        dmr.onVolume = { [weak self] value in
            Self.onMain {
                self?.volume = value
                self?.log("音量调整为 \(value)", level: .info)
            }
        }
    }

    private static func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    // MARK: 状态变更
    private func setMedia(uri: String, metadata: String) {
        media.uri = uri
        media.mimeType = guessMimeType(uri)
        media.title = extractTitle(from: metadata) ?? (uri as NSString).lastPathComponent
        mediaURLToPlay = uri
        playbackState = .playing
        log("收到投屏媒体：\(media.title)", level: .success)
        log("媒体地址：\(uri)", level: .info)
    }

    private func registerControlPoint(name: String, address: String) {
        let point = ControlPoint(name: name.isEmpty ? address : name, address: address)
        if controlPoints.contains(point) { return }
        controlPoints.insert(point, at: 0)
        if controlPoints.count > 20 { controlPoints.removeLast() }
        log("发现控制点：\(point.name) (\(address))", level: .success)
    }

    func log(_ message: String, level: LogLevel = .info) {
        let entry = LogEntry(message, level: level)
        logs.insert(entry, at: 0)
        if logs.count > 200 { logs.removeLast() }
    }

    func clearLogs() {
        logs.removeAll()
    }

    // MARK: 工具
    private func guessMimeType(_ uri: String) -> String {
        let path = (uri as NSString).path.lowercased()
        if path.hasSuffix(".mp4") { return "video/mp4" }
        if path.hasSuffix(".mkv") { return "video/x-matroska" }
        if path.hasSuffix(".mov") { return "video/quicktime" }
        if path.hasSuffix(".mp3") { return "audio/mpeg" }
        if path.hasSuffix(".jpg") || path.hasSuffix(".jpeg") { return "image/jpeg" }
        if path.hasSuffix(".png") { return "image/png" }
        return "application/octet-stream"
    }

    private func extractTitle(from metadata: String) -> String? {
        guard let data = metadata.data(using: .utf8),
              let xml = try? XMLParser(data: data) else { return nil }
        let delegate = TitleXMLDelegate()
        xml.delegate = delegate
        xml.parse()
        return delegate.title
    }
}

// MARK: - 从 DIDL-Lite 元数据里提取标题
private final class TitleXMLDelegate: NSObject, XMLParserDelegate {
    private(set) var title: String?
    private var isTitle = false

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName?: String?,
                attributes attributeDict: [String: String] = [:]) {
        if elementName == "title" { isTitle = true }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if isTitle {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { title = (title ?? "") + trimmed }
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName?: String?) {
        if elementName == "title" { isTitle = false }
    }
}
