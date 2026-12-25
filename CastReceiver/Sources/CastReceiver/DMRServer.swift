import Foundation
import Network

// MARK: - DLNA DMR (Digital Media Renderer) HTTP/SOAP 服务
// 手机通过 HTTP 把 SOAP 控制指令发到这里：
//   SetAVTransportURI -> 把要播放的媒体 URL 交给 Mac
//   Play / Pause / Stop -> 播放控制
//   SetVolume / GetVolume -> 音量
final class DMRServer {

    static let shared = DMRServer()

    // 回调（均在后台队列触发，UI 层需切回主线程）
    var onLog: ((String, LogLevel) -> Void)?
    var onControlPoint: ((String, String) -> Void)?
    var onSetMedia: ((String, String) -> Void)?   // (媒体URL, 元数据)
    var onPlay: (() -> Void)?
    var onPause: (() -> Void)?
    var onStop: (() -> Void)?
    var onVolume: ((Int) -> Void)?

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.castreceiver.dmr", qos: .userInitiated)
    private var mediaURI = ""
    private var volume: Int = 70

    // MARK: 启动 / 停止
    func start(port: UInt16) throws {
        guard listener == nil else { return }
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        guard let endpointPort = NWEndpoint.Port(rawValue: port) else {
            throw NSError(domain: "DMR", code: 1, userInfo: [NSLocalizedDescriptionKey: "无效端口"])
        }
        let listener = try NWListener(using: params, on: endpointPort)
        listener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }
        listener.stateUpdateHandler = { [weak self] state in
            if case .failed(let error) = state {
                self?.onLog?("DMR 监听失败：\(error.localizedDescription)", .error)
            }
        }
        listener.start(queue: queue)
        self.listener = listener
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    // MARK: HTTP 连接处理（读取完整请求 -> 路由 -> 回复）
    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        var received = Data()

        func drain() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { data, _, isComplete, error in
                if let data = data, !data.isEmpty { received.append(data) }

                if let request = String(data: received, encoding: .utf8), self.isHTTPComplete(request) {
                    let response = self.route(request, connection: connection)
                    self.reply(response, on: connection)
                    return
                }

                if isComplete || error != nil {
                    if let request = String(data: received, encoding: .utf8), !request.isEmpty {
                        let response = self.route(request, connection: connection)
                        self.reply(response, on: connection)
                    } else {
                        connection.cancel()
                    }
                    return
                }
                drain()
            }
        }
        drain()
    }

    private func isHTTPComplete(_ text: String) -> Bool {
        guard let headerEnd = text.range(of: "\r\n\r\n") else { return false }
        let headers = String(text[..<headerEnd.lowerBound])
        let length = Int(NetworkUtils.header("Content-Length", from: headers) ?? "0") ?? 0
        let bodyStart = text.index(headerEnd.upperBound, offsetBy: 0)
        return text.distance(from: bodyStart, to: text.endIndex) >= length
    }

    private func reply(_ response: String, on connection: NWConnection) {
        connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    // MARK: 路由
    private func route(_ request: String, connection: NWConnection) -> String {
        // 记录控制点 IP（手机）
        if case .hostPort(let host, _) = connection.endpoint,
           case .ipv4(let ipAddress) = host {
            onControlPoint?(nil, ipAddress.debugDescription)
        }

        let lines = request.split(separator: "\r\n", omittingEmptySubsequences: false)
        let firstLine = lines.first.map(String.init) ?? ""
        let parts = firstLine.split(separator: " ")
        let method = parts.first.map(String.init) ?? ""
        let path = parts.count > 1 ? String(parts[1]) : ""

        switch (method, path) {
        case ("GET", "/description.xml"):
            return okXML(deviceDescription())

        case ("GET", "/AVTransport/scpd.xml"):
            return okXML(DeviceDescription.avTransportSCPD)

        case ("GET", "/RenderingControl/scpd.xml"):
            return okXML(DeviceDescription.renderingControlSCPD)

        case ("POST", "/AVTransport/control"):
            return handleAVTransport(request)

        case ("POST", "/RenderingControl/control"):
            return handleRenderingControl(request)

        // 事件订阅（原型接受订阅但不主动推送状态变更）
        case ("POST", "/AVTransport/event"), ("POST", "/RenderingControl/event"):
            return rawResponse(status: "200 OK", headers: ["CONTENT-LENGTH": "0"], body: "")

        case ("GET", "/AVTransport/event"), ("GET", "/RenderingControl/event"):
            return rawResponse(status: "200 OK", headers: [
                "SID": "uuid:castreceiver-event-0001",
                "TIMEOUT": "Second-1800",
                "CONTENT-LENGTH": "0"
            ], body: "")

        case ("GET", "/"):
            let html = "<html><body><h1>CastReceiver DMR</h1><p>DLNA 投屏接收端运行中</p></body></html>"
            return rawResponse(status: "200 OK", headers: [
                "CONTENT-TYPE": "text/html; charset=utf-8",
                "CONTENT-LENGTH": "\(html.utf8.count)"
            ], body: html)

        default:
            return rawResponse(status: "404 Not Found", headers: ["CONTENT-LENGTH": "0"], body: "")
        }
    }

    // MARK: AVTransport 动作
    private func handleAVTransport(_ request: String) -> String {
        let action = soapAction(from: request)
        switch action {
        case "SetAVTransportURI":
            let uri = NetworkUtils.xmlValue("CurrentURI", from: request)
                .map { NetworkUtils.unescapeXML($0) } ?? ""
            let metadata = NetworkUtils.xmlValue("CurrentURIMetaData", from: request) ?? ""
            if !uri.isEmpty {
                mediaURI = uri
                onSetMedia?(uri, metadata)
            }
        case "Play":
            onPlay?()
        case "Pause":
            onPause?()
        case "Stop":
            onStop?()
        case "GetMediaInfo":
            let extra = """
            <NrTracks>1</NrTracks><MediaDuration>00:00:00</MediaDuration>
            <CurrentURI>\(mediaURI.xmlEscaped)</CurrentURI><CurrentURIMetaData></CurrentURIMetaData>
            <NextURI></NextURI><NextURIMetaData></NextURIMetaData><PlayMedium>NETWORK</PlayMedium>
            <RecordMedium>NOT_IMPLEMENTED</RecordMedium><WriteStatus>NOT_IMPLEMENTED</WriteStatus>
            """
            return soapResponse(action: action, service: "AVTransport:1", extra: extra)
        case "GetTransportInfo":
            let extra = "<CurrentTransportState>PLAYING</CurrentTransportState><CurrentTransportStatus>OK</CurrentTransportStatus><CurrentSpeed>1</CurrentSpeed>"
            return soapResponse(action: action, service: "AVTransport:1", extra: extra)
        default:
            break
        }
        return soapResponse(action: action, service: "AVTransport:1", extra: "")
    }

    // MARK: RenderingControl 动作
    private func handleRenderingControl(_ request: String) -> String {
        let action = soapAction(from: request)
        switch action {
        case "SetVolume":
            if let value = NetworkUtils.xmlValue("DesiredVolume", from: request), let number = Int(value) {
                volume = number
                onVolume?(number)
            }
        case "GetVolume":
            let extra = "<CurrentVolume>\(volume)</CurrentVolume>"
            return soapResponse(action: action, service: "RenderingControl:1", extra: extra)
        default:
            break
        }
        return soapResponse(action: action, service: "RenderingControl:1", extra: "")
    }

    // MARK: 工具
    private func deviceDescription() -> String {
        let ip = NetworkUtils.localIPAddress() ?? "127.0.0.1"
        var port: UInt16 = 8080
        if let endpoint = listener?.endpoint, case .hostPort(_, let p) = endpoint {
            port = p.rawValue
        }
        return DeviceDescription.xml(baseURL: "http://\(ip):\(port)")
    }

    private func soapAction(from request: String) -> String {
        let raw = NetworkUtils.header("SOAPACTION", from: request) ?? ""
        let cleaned = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
        return cleaned.components(separatedBy: "#").last ?? cleaned
    }

    private func okXML(_ body: String) -> String {
        rawResponse(status: "200 OK", headers: [
            "CONTENT-TYPE": "text/xml; charset=\"utf-8\"",
            "CONTENT-LENGTH": "\(body.utf8.count)",
            "ACCESS-CONTROL-ALLOW-ORIGIN": "*"
        ], body: body)
    }

    private func soapResponse(action: String, service: String, extra: String) -> String {
        let body = """
        <?xml version="1.0" encoding="utf-8"?>
        <s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">
          <s:Body>
            <u:\(action)Response xmlns:u="urn:schemas-upnp-org:service:\(service)">
              \(extra)
            </u:\(action)Response>
          </s:Body>
        </s:Envelope>
        """
        return okXML(body)
    }

    private func rawResponse(status: String, headers: [String: String], body: String) -> String {
        var lines = ["HTTP/1.1 \(status)"]
        for (key, value) in headers { lines.append("\(key): \(value)") }
        lines.append("")
        lines.append("")
        return lines.joined(separator: "\r\n") + body
    }
}
