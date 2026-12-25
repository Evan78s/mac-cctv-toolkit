import Foundation

// MARK: - 日志等级
enum LogLevel: String {
    case info = "信息"
    case success = "成功"
    case warning = "警告"
    case error = "错误"

    var symbol: String {
        switch self {
        case .info: return "•"
        case .success: return "✓"
        case .warning: return "!"
        case .error: return "✕"
        }
    }
}

// MARK: - 日志条目
struct LogEntry: Identifiable {
    let id = UUID()
    let time: String
    let message: String
    let level: LogLevel

    init(_ message: String, level: LogLevel = .info) {
        self.message = message
        self.level = level
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        self.time = formatter.string(from: Date())
    }
}

// MARK: - 播放状态
enum PlaybackState: String {
    case stopped = "停止"
    case playing = "播放中"
    case paused = "已暂停"
    case noMedia = "等待投屏"

    var icon: String {
        switch self {
        case .stopped: return "stop.fill"
        case .playing: return "play.fill"
        case .paused: return "pause.fill"
        case .noMedia: return "tv"
        }
    }
}

// MARK: - 局域网中的投屏控制点（手机）
struct ControlPoint: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let address: String
    var lastSeen: Date = Date()

    static func == (lhs: ControlPoint, rhs: ControlPoint) -> Bool {
        lhs.address == rhs.address
    }
}

// MARK: - 当前媒体信息
struct MediaInfo {
    var uri: String = ""
    var title: String = "暂无媒体"
    var mimeType: String = ""

    var isEmpty: Bool { uri.isEmpty }
}
