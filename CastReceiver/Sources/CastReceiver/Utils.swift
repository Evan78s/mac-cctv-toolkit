import Foundation

// MARK: - String XML 转义
extension String {
    var xmlEscaped: String {
        self.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// MARK: - 通用网络工具
enum NetworkUtils {

    /// 获取本机在局域网中的 IPv4 地址（跳过回环和链路本地地址）
    static func localIPAddress() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            let ifa = current.pointee
            if let addr = ifa.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                let ip = addressString(addr)
                if let ip, !ip.hasPrefix("127."), !ip.hasPrefix("169.254") {
                    return ip
                }
            }
            pointer = ifa.ifa_next
        }
        return nil
    }

    /// sockaddr 转 IP 字符串
    static func addressString(_ addr: UnsafePointer<sockaddr>) -> String? {
        // 先拷贝出可变的 sockaddr_in，避免对只读 pointee 取地址
        var sin = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        let result = inet_ntop(AF_INET, &sin.sin_addr, &buffer, socklen_t(buffer.count))
        return result == nil ? nil : String(cString: buffer)
    }

    /// 解析 HTTP 头（大小写不敏感）
    static func header(_ name: String, from text: String) -> String? {
        for line in text.split(separator: "\r\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            if parts.count == 2,
               parts[0].trimmingCharacters(in: .whitespaces).lowercased() == name.lowercased() {
                return parts[1].trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }

    /// 提取 XML 标签内容
    static func xmlValue(_ tag: String, from xml: String) -> String? {
        guard let open = xml.range(of: "<\(tag)>"),
              let close = xml.range(of: "</\(tag)>", range: open.upperBound..<xml.endIndex) else {
            return nil
        }
        let value = String(xml[open.upperBound..<close.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// XML 实体解码（&lt; &gt; &amp; 等）
    static func unescapeXML(_ text: String) -> String {
        var result = text
        let pairs = [
            ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&"),
            ("&quot;", "\""), ("&apos;", "'")
        ]
        for (entity, char) in pairs {
            result = result.replacingOccurrences(of: entity, with: char)
        }
        return result
    }
}
