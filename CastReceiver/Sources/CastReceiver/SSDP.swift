import Foundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// MARK: - SSDP 服务发现
// 通过 UDP 多播 239.255.255.250:1900 让局域网里的手机（DLNA 控制点）
// 发现这台 Mac 上的 MediaRenderer，并在收到 M-SEARCH 时回复设备描述地址。
final class SSDPService {

    static let shared = SSDPService()

    var onLog: ((String, LogLevel) -> Void)?
    var onControlPoint: ((String, String) -> Void)?

    private var socketFD: Int32 = -1
    private var isRunning = false
    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "com.castreceiver.ssdp", qos: .utility)
    private var descriptionURL = ""

    private let multicastGroup = "239.255.255.250"
    private let ssdpPort: UInt16 = 1900
    private let deviceType = "urn:schemas-upnp-org:device:MediaRenderer:1"
    private let usn = "uuid:castreceiver-0001::urn:schemas-upnp-org:device:MediaRenderer:1"

    deinit { stop() }

    // MARK: 启动
    func start(descriptionURL: String) throws {
        guard !isRunning else { return }
        self.descriptionURL = descriptionURL

        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else {
            throw NSError(domain: "SSDP", code: 1, userInfo: [NSLocalizedDescriptionKey: "无法创建 UDP socket"])
        }

        // 端口复用（同一台机器上可能有多个 SSDP 监听者）
        var reuse: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))
        #if canImport(Darwin)
        setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &reuse, socklen_t(MemoryLayout<Int32>.size))
        #endif

        // 绑定 0.0.0.0:1900
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(ssdpPort.bigEndian)
        addr.sin_addr.s_addr = INADDR_ANY

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sp in
                bind(fd, sp, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else {
            close(fd)
            throw NSError(domain: "SSDP", code: 2, userInfo: [NSLocalizedDescriptionKey: "绑定 1900 端口失败（可能被其他程序占用）"])
        }

        // 加入多播组
        var mreq = ip_mreq()
        _ = multicastGroup.withCString { inet_pton(AF_INET, $0, &mreq.imr_multiaddr) }
        mreq.imr_interface.s_addr = INADDR_ANY
        let joinResult = withUnsafePointer(to: &mreq) { ptr in
            setsockopt(fd, IPPROTO_IP, IP_ADD_MEMBERSHIP, ptr, socklen_t(MemoryLayout<ip_mreq>.size))
        }
        guard joinResult == 0 else {
            close(fd)
            throw NSError(domain: "SSDP", code: 3, userInfo: [NSLocalizedDescriptionKey: "加入 SSDP 多播组失败"])
        }

        // 多播 TTL
        var ttl: UInt8 = 4
        setsockopt(fd, IPPROTO_IP, IP_MULTICAST_TTL, &ttl, socklen_t(MemoryLayout<UInt8>.size))

        socketFD = fd
        isRunning = true
        queue.async { [weak self] in self?.receiveLoop() }

        // 定期宣告设备在线
        timer = DispatchSource.makeTimerSource(queue: queue)
        timer?.schedule(deadline: .now() + 1, repeating: .seconds(60))
        timer?.setEventHandler { [weak self] in self?.sendAlive() }
        timer?.resume()

        onLog?("SSDP 已加入多播组，设备类型：\(deviceType)", .info)
    }

    // MARK: 停止
    func stop() {
        timer?.cancel()
        timer = nil
        isRunning = false
        if socketFD >= 0 {
            close(socketFD)
            socketFD = -1
        }
    }

    // MARK: 接收循环
    private func receiveLoop() {
        while isRunning && socketFD >= 0 {
            var buffer = [UInt8](repeating: 0, count: 8192)
            var from = sockaddr_in()

            let count: Int = buffer.withUnsafeMutableBytes { rawBuffer in
                withUnsafeMutablePointer(to: &from) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sp in
                        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
                        return Int(recvfrom(socketFD, rawBuffer.baseAddress, rawBuffer.count, 0, sp, &length))
                    }
                }
            }

            guard count > 0 else { continue }
            let message = String(decoding: buffer[0..<count], as: UTF8.self)
            handle(message, from: from)
        }
    }

    // MARK: 处理 M-SEARCH
    private func handle(_ message: String, from: sockaddr_in) {
        guard message.uppercased().contains("M-SEARCH") else { return }

        let st = NetworkUtils.header("ST", from: message) ?? ""
        let isRelevant = st.isEmpty
            || st.localizedCaseInsensitiveContains("ssdp:all")
            || st.localizedCaseInsensitiveContains("upnp:rootdevice")
            || st.localizedCaseInsensitiveContains(deviceType)
        guard isRelevant else { return }

        let ip = addressString(from)
        onControlPoint?(nil, ip)

        let response = [
            "HTTP/1.1 200 OK",
            "CACHE-CONTROL: max-age=1800",
            "EXT:",
            "LOCATION: \(descriptionURL)",
            "OPT: \"http://schemas.upnp.org/upnp/1/0/\"; ns=01",
            "SERVER: CastReceiver/1.0 macOS",
            "ST: \(deviceType)",
            "USN: \(usn)",
            "", ""
        ].joined(separator: "\r\n")

        sendDatagram(response, to: from)
        onLog?("响应来自 \(ip) 的 M-SEARCH", .info)
    }

    // MARK: 发送 ssdp:alive 宣告
    private func sendAlive() {
        guard isRunning else { return }
        let notify = [
            "NOTIFY * HTTP/1.1",
            "HOST: \(multicastGroup):\(ssdpPort)",
            "CACHE-CONTROL: max-age=1800",
            "LOCATION: \(descriptionURL)",
            "NT: \(deviceType)",
            "NTS: ssdp:alive",
            "SERVER: CastReceiver/1.0 macOS",
            "USN: \(usn)",
            "", ""
        ].joined(separator: "\r\n")

        var group = sockaddr_in()
        group.sin_family = sa_family_t(AF_INET)
        group.sin_port = in_port_t(ssdpPort.bigEndian)
        _ = multicastGroup.withCString { inet_pton(AF_INET, $0, &group.sin_addr) }
        sendDatagram(notify, to: group)
    }

    // MARK: UDP 发送
    private func sendDatagram(_ text: String, to addr: sockaddr_in) {
        guard socketFD >= 0 else { return }
        var target = addr
        _ = text.withCString { cString in
            withUnsafePointer(to: &target) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sp in
                    sendto(socketFD, cString, strlen(cString), 0, sp, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
    }

    // MARK: 地址转换
    private func addressString(_ addr: sockaddr_in) -> String {
        var mutable = addr
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        let result = inet_ntop(AF_INET, &mutable.sin_addr, &buffer, socklen_t(buffer.count))
        return result == nil ? "未知设备" : String(cString: buffer)
    }
}
