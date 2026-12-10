import Foundation
import CryptoKit
import Darwin

public indirect enum MGDBValue: Decodable, Sendable {
    case string(String)
    case int(Int64)
    case double(Double)
    case bool(Bool)
    case object([String: MGDBValue])
    case array([MGDBValue])
    case null

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let b = try? container.decode(Bool.self) {
            self = .bool(b)
        } else if let i = try? container.decode(Int64.self) {
            self = .int(i)
        } else if let d = try? container.decode(Double.self) {
            self = .double(d)
        } else if let s = try? container.decode(String.self) {
            self = .string(s)
        } else if let o = try? container.decode([String: MGDBValue].self) {
            self = .object(o)
        } else if let a = try? container.decode([MGDBValue].self) {
            self = .array(a)
        } else {
            self = .null
        }
    }

    public var stringValue: String? {
        switch self {
        case .string(let s): return s
        case .int(let i): return String(i)
        case .double(let d): return String(d)
        case .bool(let b): return b ? "1" : "0"
        default: return nil
        }
    }

    public var intValue: Int? {
        switch self {
        case .int(let i): return Int(i)
        case .double(let d): return Int(d)
        case .string(let s): return Int(s.trimmingCharacters(in: .whitespacesAndNewlines))
        case .bool(let b): return b ? 1 : 0
        default: return nil
        }
    }

    public var uint64Value: UInt64? {
        switch self {
        case .int(let i) where i >= 0: return UInt64(i)
        case .double(let d) where d >= 0: return UInt64(d)
        case .string(let s):
            let clean = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if let u = UInt64(clean) { return u }
            if let d = Double(clean), d >= 0 { return UInt64(d) }
            return nil
        default: return nil
        }
    }

    public var doubleValue: Double? {
        switch self {
        case .double(let d): return d
        case .int(let i): return Double(i)
        case .string(let s): return Double(s.trimmingCharacters(in: .whitespacesAndNewlines))
        default: return nil
        }
    }

    public var objectValue: [String: MGDBValue]? {
        if case .object(let dict) = self { return dict }
        if case .string(let s) = self,
           let data = s.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String: MGDBValue].self, from: data) {
            return decoded
        }
        return nil
    }
}

public actor NC03Client {
    private let baseURL: URL
    private let gatewayHost: String
    private let loginKey = "0123456789"
    private let pollSession: URLSession
    private let controlSession: URLSession

    /// Explicit manual cookie jar so `-webs-session-` is NEVER lost by Foundation HTTPCookie quirks
    private var cookiesByName: [String: String] = [:]
    private var cachedLocalIP: String?
    private var lastPassword: String?
    private var lastControlConfigData: [String: MGDBValue] = [:]
    private var lastDeviceInfoData: [String: MGDBValue] = [:]

    private let baseCoreKeys: [String] = [
        // IMPORTANT: NC03_8.00.46 only returns `device_uptime` when it is at index 0 of `keys`!
        "device_uptime",
        // Device & Battery
        "device_product_name",
        "device_software_version",
        "device_battery_percent",
        "device_battery_level",
        "device_battery_charge_status",
        "device_bat_safe_charge_switch",
        "device_power_saving_mode",
        // Mobile Network, SIM & RF
        "mnet_operator_name",
        "mnet_sysmode",
        "mnet_sig_level",
        "mnet_sim_slot",
        "mnet_sim_status",
        "mnet_sim_iccid",
        "mnet_com_mode",
        "mnet_nr5g_config_mode",
        "mnet_acqorder",
        "mnet_sub_sysmode",
        "mnet_band_lock_info",
        "mnet_roam_status",
        "mnet_uq_state",
        "mnet_rsrp",
        "mnet_rsrq",
        "mnet_rssi",
        "mnet_sinr",
        "mnet_band",
        "dialup_dial_status",
        // WAN & Routing
        "rt_wwan_conn_info",
        "rt_eth_conn_info",
        "rt_internet_mode",
        "rt_ip_passthrough_switch",
        // Wi-Fi capability & per-AP client status
        "wifi_work_band",
        "wifi_work_status",
        "wifi_if_6g_supported",
        "wifi_ssid_0", "wifi_freq_0", "wifi_mode_0", "wifi_client_0", "wifi_80211_mode_0", "wifi_state_0",
        "wifi_ssid_1", "wifi_freq_1", "wifi_mode_1", "wifi_client_1", "wifi_80211_mode_1", "wifi_state_1",
        "wifi_ssid_2", "wifi_freq_2", "wifi_mode_2", "wifi_client_2", "wifi_80211_mode_2", "wifi_state_2",
        "wifi_ssid_3", "wifi_freq_3", "wifi_mode_3", "wifi_client_3", "wifi_80211_mode_3", "wifi_state_3",
        // Traffic Statistics (Physical SIM / eSIM / CloudSIM / Lifetime Odometer)
        "statistics_day_data_used", "statistics_day_data_used_r",
        "statistics_data_used", "statistics_data_used_r",
        "a_day_data_used", "a_day_data_used_r",
        "a_data_used", "a_data_used_r",
        "statistics_e_day_data_used", "statistics_e_day_data_used_r",
        "statistics_e_data_used", "statistics_e_data_used_r",
        "a_e_day_data_used", "a_e_day_data_used_r",
        "a_e_data_used", "a_e_data_used_r",
        "st_c_day_data_used", "st_c_day_data_used_r",
        "st_c_data_used", "st_c_data_used_r",
        "statistics_rx_bytes", "statistics_tx_bytes", "statistics_total_bytes",
        // Live Battery & Carrier Aggregation Probes
        "device_battery_temperature", "device_battery_voltage", "device_battery_current",
        "mnet_ca_status"
    ]

    private let controlConfigKeys: [String] = [
        "device_usb_tethering_status", "device_usb_speed_type",
        "rt_ip_passthrough_lan_type",
        "device_as_switch", "device_as_timer",
        "device_turnoff_lcd_time", "lcd_eco_display_time_state",
        "device_ac_autostart", "device_pseudo_enable",
        "wifi_txpower_value_0", "wifi_total_switch",
        "wifi_ap_isolate_0", "rt_wifi_pri_switch",
        "dialup_dataswitch", "dialup_roamswitch",
        "mnet_acqorder_list", "mnet_band_lock_list", "mnet_band_lock_type",
        "wifi_5g_sub_freq", "wifi_security_0", "wifi_country", "wifi_dfs_state",
        "device_cradle_status",
        "rt_dhcp_v4_switch", "rt_dhcp_v4_gw", "rt_dhcp_v4_start", "rt_dhcp_v4_end",
        "dialup_profile_default",
        "dialup_profile_1", "dialup_profile_2", "dialup_profile_3", "dialup_profile_4", "dialup_profile_5"
    ]

    private let deviceInfoKeys: [String] = [
        "device_manufacturer", "device_hardware_version",
        "device_modem_inter_version", "device_ap_version",
        "device_imei", "device_sn", "ftm_device_mac", "ftm_wan_mac_0",
        "mnet_sim_msisdn", "device_battery_capacity", "mnet_sim_imsi", "mnet_sim_spn",
        "esim_eid", "esim_profile_default",
        "esim_profile_1", "esim_profile_2", "esim_profile_3", "esim_profile_4",
        "esim_profile_5", "esim_profile_6", "esim_profile_7", "esim_profile_8"
    ]

    public init(gatewayHost: String = "192.168.0.1") {
        self.gatewayHost = gatewayHost
        self.baseURL = URL(string: "http://\(gatewayHost)")!

        // CRITICAL FIX: Bypass macOS System HTTP/SOCKS VPN Proxies (Clash/Surge/DMIT) for 192.168.0.1!
        let pollCfg = URLSessionConfiguration.ephemeral
        pollCfg.connectionProxyDictionary = [:]
        pollCfg.timeoutIntervalForRequest = 4.0
        pollCfg.timeoutIntervalForResource = 6.0
        pollCfg.httpCookieAcceptPolicy = .always
        pollCfg.httpShouldSetCookies = true
        self.pollSession = URLSession(configuration: pollCfg)

        // Control writes on NC03's single-threaded GoAhead httpd often take 4-12s to commit/reload
        let ctrlCfg = URLSessionConfiguration.ephemeral
        ctrlCfg.connectionProxyDictionary = [:]
        ctrlCfg.timeoutIntervalForRequest = 15.0
        ctrlCfg.timeoutIntervalForResource = 20.0
        ctrlCfg.httpCookieAcceptPolicy = .always
        ctrlCfg.httpShouldSetCookies = true
        self.controlSession = URLSession(configuration: ctrlCfg)
    }

    public nonisolated func hmacMD5Hex(_ message: String) -> String {
        let keyData = Data(loginKey.utf8)
        let msgData = Data(message.trimmingCharacters(in: .whitespacesAndNewlines).utf8)
        let mac = HMAC<Insecure.MD5>.authenticationCode(for: msgData, using: SymmetricKey(data: keyData))
        return mac.map { String(format: "%02x", $0) }.joined()
    }

    private func captureCookies(fromHeaderPairs headers: [(String, String)]) {
        for (k, v) in headers where k.lowercased() == "set-cookie" {
            let segments = v.components(separatedBy: CharacterSet(charactersIn: ",\n"))
            for seg in segments {
                if let firstPart = seg.split(separator: ";").first {
                    let kv = firstPart.split(separator: "=", maxSplits: 1)
                    if kv.count == 2 {
                        let name = kv[0].trimmingCharacters(in: .whitespaces)
                        let val = kv[1].trimmingCharacters(in: .whitespaces)
                        if !name.isEmpty && !name.lowercased().hasPrefix("path") && !name.lowercased().hasPrefix("expires") {
                            cookiesByName[name] = val
                        }
                    }
                }
            }
        }
    }

    private var cookieHeaderValue: String? {
        guard !cookiesByName.isEmpty else { return nil }
        return cookiesByName.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
    }

    /// Direct BSD socket HTTP/1.1 client bound via IP_BOUND_IF to bypass Shadowrocket/Clash TUN (`utun*`)
    /// and send `Connection: close` so GoAhead never stalls on keep-alive sockets (eliminates HTTP 408).
    private nonisolated func performDirectHTTP(
        method: String,
        path: String,
        headers: [(String, String)],
        body: Data?,
        timeoutSec: Double
    ) async throws -> (statusCode: Int, headers: [(String, String)], body: Data) {
        let host = self.gatewayHost
        let cleanPath = path.hasPrefix("/") ? path : "/\(path)"

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
                guard fd >= 0 else {
                    continuation.resume(throwing: NSError(domain: "NC03Socket", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: L10n.t("创建 Socket 失败", "Failed to create socket")]))
                    return
                }
                defer { Darwin.close(fd) }

                if let ifName = SystemTelemetry.findSubnetInterfaceName(prefix: "192.168.0.") {
                    var ifIndex = if_nametoindex(ifName)
                    if ifIndex > 0 {
                        _ = setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &ifIndex, socklen_t(MemoryLayout<UInt32>.size))
                    }
                }

                let flags = fcntl(fd, F_GETFL, 0)
                _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

                var addr = sockaddr_in()
                addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                addr.sin_family = sa_family_t(AF_INET)
                addr.sin_port = UInt16(80).bigEndian
                guard inet_pton(AF_INET, host, &addr.sin_addr) == 1 else {
                    continuation.resume(throwing: NSError(domain: "NC03Socket", code: -1, userInfo: [NSLocalizedDescriptionKey: L10n.t("无效网关地址 \(host)", "Invalid gateway IP \(host)")]))
                    return
                }

                let deadline = ProcessInfo.processInfo.systemUptime + timeoutSec
                let connRes = withUnsafePointer(to: &addr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                        Darwin.connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }
                if connRes != 0 {
                    if errno != EINPROGRESS {
                        let msg = String(cString: strerror(errno))
                        continuation.resume(throwing: NSError(domain: "NC03Socket", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: msg]))
                        return
                    }
                    let remMs = Int32(max(100, (deadline - ProcessInfo.processInfo.systemUptime) * 1000.0))
                    var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                    let pr = Darwin.poll(&pfd, 1, remMs)
                    if pr == 0 {
                        continuation.resume(throwing: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: [NSLocalizedDescriptionKey: L10n.t("连接 192.168.0.1 超时", "Timed out connecting to 192.168.0.1")]))
                        return
                    }
                    if pr < 0 {
                        let msg = String(cString: strerror(errno))
                        continuation.resume(throwing: NSError(domain: "NC03Socket", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: msg]))
                        return
                    }
                    var soErr: Int32 = 0
                    var len = socklen_t(MemoryLayout<Int32>.size)
                    if getsockopt(fd, SOL_SOCKET, SO_ERROR, &soErr, &len) != 0 || soErr != 0 {
                        let code = soErr != 0 ? Int(soErr) : Int(errno)
                        let msg = String(cString: strerror(Int32(code)))
                        continuation.resume(throwing: NSError(domain: "NC03Socket", code: code, userInfo: [NSLocalizedDescriptionKey: msg]))
                        return
                    }
                }

                var reqStr = "\(method) \(cleanPath) HTTP/1.1\r\n"
                reqStr += "Host: \(host)\r\n"
                reqStr += "Connection: close\r\n"
                for (k, v) in headers {
                    reqStr += "\(k): \(v)\r\n"
                }
                if let body {
                    reqStr += "Content-Length: \(body.count)\r\n"
                }
                reqStr += "\r\n"

                var outgoing = Data(reqStr.utf8)
                if let body { outgoing.append(body) }

                // Write all request bytes
                var sent = 0
                let totalToSend = outgoing.count
                while sent < totalToSend {
                    let remSec = deadline - ProcessInfo.processInfo.systemUptime
                    if remSec <= 0 {
                        continuation.resume(throwing: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: [NSLocalizedDescriptionKey: L10n.t("发送请求超时", "Request send timed out")]))
                        return
                    }
                    let n = outgoing.withUnsafeBytes { rawBuf -> Int in
                        guard let base = rawBuf.baseAddress else { return -1 }
                        return Darwin.send(fd, base.advanced(by: sent), totalToSend - sent, 0)
                    }
                    if n > 0 {
                        sent += n
                    } else if n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK) {
                        var wpfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                        _ = Darwin.poll(&wpfd, 1, Int32(max(50, remSec * 1000.0)))
                    } else {
                        let msg = String(cString: strerror(errno))
                        continuation.resume(throwing: NSError(domain: "NC03Socket", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: msg]))
                        return
                    }
                }

                // Read HTTP response
                var rawResponse = Data()
                var headerEndOffset: Int? = nil
                var expectedContentLength: Int? = nil
                var isChunked = false
                var buffer = [UInt8](repeating: 0, count: 8192)
                let sep = Data("\r\n\r\n".utf8)

                readLoop: while true {
                    let remSec = deadline - ProcessInfo.processInfo.systemUptime
                    if remSec <= 0 {
                        continuation.resume(throwing: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: [NSLocalizedDescriptionKey: L10n.t("等待响应超时", "Response timed out")]))
                        return
                    }
                    var rpfd = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
                    let pr = Darwin.poll(&rpfd, 1, Int32(max(50, remSec * 1000.0)))
                    if pr == 0 {
                        continuation.resume(throwing: NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut, userInfo: [NSLocalizedDescriptionKey: L10n.t("等待响应超时", "Response timed out")]))
                        return
                    }
                    if pr < 0 {
                        if errno == EINTR { continue }
                        let msg = String(cString: strerror(errno))
                        continuation.resume(throwing: NSError(domain: "NC03Socket", code: Int(errno), userInfo: [NSLocalizedDescriptionKey: msg]))
                        return
                    }

                    let r = Darwin.recv(fd, &buffer, buffer.count, 0)
                    if r > 0 {
                        rawResponse.append(buffer, count: r)
                        if headerEndOffset == nil, let range = rawResponse.range(of: sep) {
                            headerEndOffset = range.upperBound
                            let headerStr = String(data: rawResponse.subdata(in: 0..<range.lowerBound), encoding: .utf8) ?? ""
                            for line in headerStr.components(separatedBy: "\r\n").dropFirst() {
                                let parts = line.split(separator: ":", maxSplits: 1)
                                if parts.count == 2 {
                                    let k = parts[0].trimmingCharacters(in: .whitespaces).lowercased()
                                    let v = parts[1].trimmingCharacters(in: .whitespaces)
                                    if k == "content-length", let len = Int(v) {
                                        expectedContentLength = len
                                    } else if k == "transfer-encoding", v.lowercased().contains("chunked") {
                                        isChunked = true
                                    }
                                }
                            }
                        }
                        if let hEnd = headerEndOffset {
                            if let exp = expectedContentLength, (rawResponse.count - hEnd) >= exp {
                                break readLoop
                            }
                            if isChunked, rawResponse.subdata(in: hEnd..<rawResponse.count).range(of: Data("0\r\n\r\n".utf8)) != nil {
                                break readLoop
                            }
                        }
                    } else if r == 0 {
                        break readLoop
                    } else {
                        if errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR {
                            continue
                        }
                        break readLoop
                    }
                }

                guard let hEnd = headerEndOffset else {
                    continuation.resume(throwing: NSError(domain: "NC03HTTP", code: -1, userInfo: [NSLocalizedDescriptionKey: L10n.t("无效 HTTP 响应", "Invalid HTTP response")]))
                    return
                }

                let headerStr = String(data: rawResponse.subdata(in: 0..<(hEnd - 4)), encoding: .utf8) ?? ""
                let lines = headerStr.components(separatedBy: "\r\n")
                let statusLine = lines.first ?? ""
                let statusCode = statusLine.split(separator: " ").dropFirst().first.flatMap { Int($0) } ?? 0
                var parsedHeaders: [(String, String)] = []
                for line in lines.dropFirst() {
                    let parts = line.split(separator: ":", maxSplits: 1)
                    if parts.count == 2 {
                        parsedHeaders.append((
                            parts[0].trimmingCharacters(in: .whitespaces),
                            parts[1].trimmingCharacters(in: .whitespaces)
                        ))
                    }
                }

                var bodyData = rawResponse.subdata(in: hEnd..<rawResponse.count)
                if let exp = expectedContentLength, bodyData.count > exp {
                    bodyData = bodyData.subdata(in: 0..<exp)
                } else if isChunked {
                    bodyData = Self.decodeChunkedHTTPBody(bodyData)
                }

                continuation.resume(returning: (statusCode, parsedHeaders, bodyData))
            }
        }
    }

    private static func decodeChunkedHTTPBody(_ data: Data) -> Data {
        var result = Data()
        var idx = 0
        let bytes = [UInt8](data)
        while idx < bytes.count {
            var lineEnd = idx
            while lineEnd + 1 < bytes.count && !(bytes[lineEnd] == 13 && bytes[lineEnd + 1] == 10) {
                lineEnd += 1
            }
            guard lineEnd + 1 < bytes.count else { break }
            let sizeStr = String(bytes: bytes[idx..<lineEnd], encoding: .ascii)?
                .split(separator: ";").first?
                .trimmingCharacters(in: .whitespaces) ?? ""
            guard let chunkSize = Int(sizeStr, radix: 16), chunkSize > 0 else { break }
            let dataStart = lineEnd + 2
            let dataEnd = min(bytes.count, dataStart + chunkSize)
            result.append(contentsOf: bytes[dataStart..<dataEnd])
            idx = dataEnd + 2
        }
        return result
    }

    private func postJSON(path: String, bodyObj: Any, isWrite: Bool = false) async throws -> ([String: MGDBValue], Int, String) {
        var headers: [(String, String)] = [
            ("Content-Type", "application/json; charset=UTF-8"),
            ("X-Requested-With", "XMLHttpRequest"),
            ("Referer", "http://192.168.0.1/html/settings.html"),
            ("Origin", "http://192.168.0.1"),
            ("User-Agent", "PocketPulse/1.4 (macOS)")
        ]
        if let cookie = cookieHeaderValue {
            headers.append(("Cookie", cookie))
        }
        let bodyData = try JSONSerialization.data(withJSONObject: bodyObj, options: [])
        let (statusCode, respHeaders, data) = try await performDirectHTTP(
            method: "POST",
            path: path,
            headers: headers,
            body: bodyData,
            timeoutSec: isWrite ? 15.0 : 4.5
        )
        captureCookies(fromHeaderPairs: respHeaders)

        let rawText = String(data: data, encoding: .utf8) ?? ""
        guard (200...299).contains(statusCode) else {
            throw NSError(domain: "NC03HTTP", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(statusCode)"])
        }
        if rawText.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("<") {
            throw NSError(domain: "NC03SessionRedirect", code: 401, userInfo: [NSLocalizedDescriptionKey: L10n.t("收到 HTML 重定向（会话未生效或已过期）", "Received HTML redirect (session missing or expired)")])
        }
        let decoded = try JSONDecoder().decode([String: MGDBValue].self, from: data)
        return (decoded, statusCode, rawText)
    }

    /// Executes a write action with 15s timeout, automatically retrying once on HTTP 408 or expired session
    private func postWriteJSON(path: String, bodyObj: Any) async throws -> [String: MGDBValue] {
        for attempt in 0..<2 {
            do {
                let (res, _, _) = try await postJSON(path: path, bodyObj: bodyObj, isWrite: true)
                return res
            } catch let err as NSError where err.code == 408 && attempt == 0 {
                try? await Task.sleep(nanoseconds: 300_000_000)
                continue
            } catch let err as NSError where (err.domain == "NC03SessionRedirect" || err.code == 401) && attempt == 0 {
                if let pwd = lastPassword, !pwd.isEmpty, (try? await login(password: pwd)) == true {
                    continue
                }
                throw err
            }
        }
        throw NSError(domain: "NC03HTTP", code: 408, userInfo: [NSLocalizedDescriptionKey: "HTTP 408"])
    }

    public func checkLoginStatus() async throws -> (loggedIn: Bool, localIP: String?, localMAC: String?) {
        let (res, _, _) = try await postJSON(path: "goform/get_login_info", bodyObj: [String: String]())
        let status = res["loginStatus"]?.intValue ?? 0
        if let ip = res["login_ipaddr"]?.stringValue, !ip.isEmpty {
            cachedLocalIP = ip
        }
        return (status == 1, res["login_ipaddr"]?.stringValue, res["login_mac"]?.stringValue)
    }

    public func login(password: String) async throws -> Bool {
        let payload: [String: String] = [
            "username": hmacMD5Hex("user"),
            "password": hmacMD5Hex(password)
        ]
        let (res, _, _) = try await postJSON(path: "goform/login", bodyObj: payload, isWrite: true)
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func ensureAuthenticated(password: String?) async throws -> (loggedIn: Bool, localIP: String?) {
        if let pwd = password, !pwd.isEmpty {
            lastPassword = pwd
        }
        if !cookiesByName.isEmpty {
            return (true, cachedLocalIP)
        }
        let info = try await checkLoginStatus()
        if info.loggedIn {
            return (true, info.localIP)
        }
        guard let pwd = password, !pwd.isEmpty else {
            return (false, info.localIP)
        }
        let ok = try await login(password: pwd)
        if ok {
            let verify = try? await checkLoginStatus()
            return (verify?.loggedIn ?? true, verify?.localIP ?? info.localIP)
        }
        return (false, info.localIP)
    }

    public func pollSnapshot(
        password: String?,
        includeClients: Bool,
        includeControlConfig: Bool = true
    ) async throws -> (snapshot: NC03Snapshot, detectedLocalIP: String?, httpLatencyMs: Double) {
        var snap = NC03Snapshot()
        let auth = try await ensureAuthenticated(password: password)
        snap.isConnectedToNC03 = true
        snap.isLoggedIn = auth.loggedIn

        let endpoint = auth.loggedIn ? "action/get_mgdb_params" : "goform/get_mgdb_params"
        let keysToQuery = auth.loggedIn
            ? baseCoreKeys
            : ["mnet_sim_status", "mnet_sig_level", "mnet_sysmode", "device_product_name"]

        var mergedData: [String: MGDBValue] = [:]
        let startUptime = ProcessInfo.processInfo.systemUptime

        do {
            let (res, code, _) = try await postJSON(path: endpoint, bodyObj: ["keys": keysToQuery])
            if let d = res["data"]?.objectValue {
                mergedData.merge(d) { _, new in new }
            }
            snap.diagnosticStatus = L10n.t(
                "已连接 NC03 · 登录态=\(auth.loggedIn ? "已认证" : "免登只读") · HTTP \(code) · 字段数=\(mergedData.count)",
                "Connected to NC03 · Auth=\(auth.loggedIn ? "Authenticated" : "Read-Only") · HTTP \(code) · Fields=\(mergedData.count)"
            )
        } catch {
            // Re-authenticate once if session cookie expired
            cookiesByName.removeAll()
            if let pwd = password, !pwd.isEmpty, (try? await login(password: pwd)) == true {
                let (retryRes, code, _) = try await postJSON(path: "action/get_mgdb_params", bodyObj: ["keys": keysToQuery])
                if let d = retryRes["data"]?.objectValue {
                    mergedData.merge(d) { _, new in new }
                }
                snap.isLoggedIn = true
                snap.diagnosticStatus = L10n.t(
                    "重登恢复成功 · HTTP \(code) · 字段数=\(mergedData.count)",
                    "Session recovered · HTTP \(code) · Fields=\(mergedData.count)"
                )
            } else {
                snap.diagnosticStatus = L10n.t("MGDB 拉取异常: \(error.localizedDescription)", "MGDB fetch error: \(error.localizedDescription)")
                throw error
            }
        }

        let httpLatencyMs = max(0.1, (ProcessInfo.processInfo.systemUptime - startUptime) * 1000.0)

        if snap.isLoggedIn {
            if includeControlConfig || lastControlConfigData.isEmpty {
                if let (cfgRes, _, _) = try? await postJSON(path: "action/get_mgdb_params", bodyObj: ["keys": controlConfigKeys]),
                   let cfgData = cfgRes["data"]?.objectValue {
                    lastControlConfigData = cfgData
                }
            }
            if !lastControlConfigData.isEmpty {
                mergedData.merge(lastControlConfigData) { _, new in new }
            }
            if includeControlConfig || lastDeviceInfoData.isEmpty {
                if let (devRes, _, _) = try? await postJSON(path: "action/get_mgdb_params", bodyObj: ["keys": deviceInfoKeys]),
                   let devData = devRes["data"]?.objectValue {
                    lastDeviceInfoData = devData
                }
            }
            if !lastDeviceInfoData.isEmpty {
                mergedData.merge(lastDeviceInfoData) { _, new in new }
            }
        }

        applyMGDB(mergedData, into: &snap)

        if snap.isLoggedIn {
            if includeClients, let hostsResult = try? await fetchConnectedClients() {
                snap.connectedClients = hostsResult.clients
                snap.routerHostsCount = hostsResult.count
            }
            if let state = try? await fetchDeviceState() {
                snap.cpuUsagePercent = state.cpuUsage
                snap.totalRamBytes = state.totalRam
                snap.usedRamBytes = state.usedRam
                snap.processCount = state.procs
            }
        }

        return (snap, auth.localIP, httpLatencyMs)
    }

    private func fetchDeviceState() async throws -> (cpuUsage: Int?, totalRam: UInt64?, usedRam: UInt64?, procs: Int?) {
        let (res, _, _) = try await postJSON(path: "action/get_device_state", bodyObj: [String: String]())
        return (
            cpuUsage: res["cpuusage"]?.intValue,
            totalRam: res["totalram"]?.uint64Value,
            usedRam: res["usageram"]?.uint64Value,
            procs: res["procs"]?.intValue
        )
    }

    private func applyMGDB(_ data: [String: MGDBValue], into snap: inout NC03Snapshot) {
        var preview: [String: String] = [:]
        for (k, v) in data {
            if let s = v.stringValue, !s.isEmpty {
                preview[k] = s
            } else if let o = v.objectValue {
                let inner = o.sorted(by: { $0.key < $1.key }).compactMap { key, val in
                    val.stringValue.map { "\(key): \($0)" }
                }.joined(separator: ", ")
                if !inner.isEmpty { preview[k] = "{ \(inner) }" }
            } else if case .array(let arr) = v {
                preview[k] = "[Array(\((arr.count)))]"
            }
        }
        snap.rawMGDBPreview = preview

        if let name = data["device_product_name"]?.stringValue, !name.isEmpty {
            snap.productName = name
        }
        if let sw = data["device_software_version"]?.stringValue, !sw.isEmpty {
            snap.softwareVersion = sw
        }
        if let op = data["mnet_operator_name"]?.stringValue, !op.isEmpty {
            snap.operatorName = op
        }

        // Network generation & 5G SA/NSA badge
        let sysmode = (data["mnet_sysmode"]?.stringValue ?? "").uppercased()
        let nrMode = (data["mnet_nr5g_config_mode"]?.stringValue ?? "").uppercased()
        if sysmode.contains("5G") || sysmode.contains("NR") || sysmode == "19" || sysmode == "16" {
            snap.networkTypeBadge = (nrMode.contains("SA") && !nrMode.contains("NSA")) ? "5G SA" : "5G"
        } else if sysmode.contains("LTE") || sysmode.contains("4G") || sysmode == "13" {
            snap.networkTypeBadge = "4G"
        } else if !sysmode.isEmpty && sysmode != "0" {
            snap.networkTypeBadge = sysmode
        }

        // SIM Slot mapping
        if let slot = data["mnet_sim_slot"]?.stringValue?.lowercased() {
            if slot == "1" || slot.contains("sim1") || slot.contains("phy") {
                snap.simSlotBadge = "实体 SIM"
            } else if slot == "2" || slot.contains("esim") {
                snap.simSlotBadge = "eSIM"
            } else if slot == "0" || slot.contains("cloud") || slot.contains("vsim") || slot.contains("uc") {
                snap.simSlotBadge = "CloudSIM"
            }
        }

        // SIM & Strategy fields
        snap.simICCID = data["mnet_sim_iccid"]?.stringValue ?? ""
        snap.acqOrder = data["mnet_acqorder"]?.stringValue ?? ""
        snap.nr5gConfigMode = data["mnet_nr5g_config_mode"]?.stringValue ?? ""
        snap.subSysmode = data["mnet_sub_sysmode"]?.stringValue ?? ""
        snap.uqState = data["mnet_uq_state"]?.stringValue ?? ""

        // ST / PA Mode
        if let cm = data["mnet_com_mode"]?.stringValue {
            snap.rawComMode = cm
            let lower = cm.lowercased()
            snap.comModeBadge = (lower == "plus_area" || lower == "1" || lower.contains("pa")) ? "PA 广域" : "ST 标准"
        }

        // Signal Level: supports both string enum ("great" / "good" / "normal" / "weak" / "poor" / "none") and 0..4 ints
        snap.signalLevel = parseSignalLevel(data["mnet_sig_level"])

        // Accurate Battery Percentage (strictly reads device_battery_percent, never boolean device_battery_percent_display)
        if let pct = data["device_battery_percent"]?.intValue, (0...100).contains(pct) {
            snap.batteryPercent = pct
        } else if let lvl = data["device_battery_level"]?.intValue, (0...4).contains(lvl) {
            snap.batteryPercent = lvl * 25
        }
        snap.batterySafeChargeEnabled = (data["device_bat_safe_charge_switch"]?.stringValue?.lowercased() == "enable")

        if let chg = data["device_battery_charge_status"]?.stringValue?.lowercased() {
            snap.isOTGCharging = (chg == "otg_charging")
            snap.isCharging = (chg == "1" || chg == "2" || chg == "charging" || chg == "true")
        }

        // Wi-Fi capability & real per-AP client counts
        snap.supports6G = (data["wifi_if_6g_supported"]?.stringValue?.lowercased() != "not_support_6g")
        snap.wifiWorkStatus = data["wifi_work_status"]?.stringValue?.lowercased() ?? "open"
        snap.wifiWorkBand = data["wifi_work_band"]?.stringValue?.lowercased() ?? ""
        snap.wifi5GSubFreq = data["wifi_5g_sub_freq"]?.stringValue ?? ""
        snap.wifiSecurityMode = data["wifi_security_0"]?.stringValue ?? ""
        snap.wifiCountry = data["wifi_country"]?.stringValue ?? ""
        snap.wifiDFSState = data["wifi_dfs_state"]?.stringValue ?? ""
        snap.isCradleConnected = (data["device_cradle_status"]?.stringValue?.lowercased() == "true")
        snap.carrierAggregationActive = (data["mnet_ca_status"]?.stringValue?.lowercased() == "on")
        snap.clientCount2G = 0
        snap.clientCount5G = 0
        snap.clientCount6G = 0
        snap.wifi5GModeLabel = ""

        for i in 0..<4 {
            let mode = data["wifi_mode_\(i)"]?.stringValue?.lowercased() ?? ""
            let state = data["wifi_state_\(i)"]?.stringValue?.lowercased() ?? ""
            guard mode != "sta", state == "ap_enable" else { continue }
            let freq = data["wifi_freq_\(i)"]?.stringValue?.lowercased() ?? ""
            let cnt = data["wifi_client_\(i)"]?.intValue ?? 0
            let mode80211 = data["wifi_80211_mode_\(i)"]?.stringValue?.lowercased() ?? ""

            if freq == "2.4g" {
                snap.clientCount2G += cnt
            } else if freq == "5g" || freq == "5g_ex" {
                snap.clientCount5G += cnt
                if snap.wifi5GModeLabel.isEmpty {
                    snap.wifi5GModeLabel = format80211Mode(mode80211)
                }
            } else if freq == "6g" && snap.supports6G {
                snap.clientCount6G += cnt
            }
        }

        let bridgeRaw = data["rt_ip_passthrough_switch"]?.stringValue?.lowercased() ?? ""
        snap.isBridgeMode = ["1", "true", "enable"].contains(bridgeRaw)

        // WAN Connection Info & Uptime (CSV format in NC03 firmware, with JSON fallback)
        let deviceUptime = data["device_uptime"]?.intValue
        let isEthMode = (data["rt_internet_mode"]?.stringValue?.lowercased() == "ethernet")
        let orderedRawConn: [MGDBValue?] = isEthMode
            ? [data["rt_eth_conn_info"], data["rt_wwan_conn_info"]]
            : [data["rt_wwan_conn_info"], data["rt_eth_conn_info"]]

        for valOpt in orderedRawConn {
            guard let val = valOpt else { continue }
            if let rawCSV = val.stringValue, rawCSV.contains(","),
               let parsed = parseConnInfoCSV(rawCSV, deviceUptime: deviceUptime),
               parsed.status == "connected" {
                if snap.wanIP == "-", !parsed.ip.isEmpty, parsed.ip != "0.0.0.0" {
                    snap.wanIP = parsed.ip
                }
                if snap.wanMAC == "-", !parsed.mac.isEmpty { snap.wanMAC = parsed.mac }
                if snap.wanNetmask == "-", !parsed.netmask.isEmpty { snap.wanNetmask = parsed.netmask }
                if snap.wanGateway == "-", !parsed.gateway.isEmpty {
                    snap.wanGateway = parsed.gateway
                }
                if snap.wanDNS == "-", !parsed.dns1.isEmpty {
                    snap.wanDNS = parsed.dns1
                }
                if snap.wanDNS2 == "-", !parsed.dns2.isEmpty { snap.wanDNS2 = parsed.dns2 }
                if snap.wanIPv6 == "-", !parsed.ipv6.isEmpty, parsed.ipv6 != "::" {
                    snap.wanIPv6 = parsed.ipv6
                }
                if snap.wanIPv6DNS1 == "-", !parsed.ipv6dns1.isEmpty { snap.wanIPv6DNS1 = parsed.ipv6dns1 }
                if snap.wanIPv6DNS2 == "-", !parsed.ipv6dns2.isEmpty { snap.wanIPv6DNS2 = parsed.ipv6dns2 }
                if snap.wanInterfaceName == "-", !parsed.iface.isEmpty { snap.wanInterfaceName = parsed.iface }
                if snap.uptimeText == "--", let upSecs = parsed.uptimeSecs, upSecs > 0 {
                    snap.rawUptimeSeconds = String(upSecs)
                    snap.uptimeText = ByteFormatter.formatUptime(String(upSecs))
                }
                break
            } else if let conn = val.objectValue {
                if snap.wanIP == "-", let ip = (conn["ipaddr"]?.stringValue ?? conn["ipv4"]?.stringValue ?? conn["wan_ip"]?.stringValue), !ip.isEmpty, ip != "0.0.0.0" {
                    snap.wanIP = ip
                }
                if snap.wanGateway == "-", let gw = conn["gateway"]?.stringValue, !gw.isEmpty {
                    snap.wanGateway = gw
                }
                if snap.wanDNS == "-", let d1 = conn["dns1"]?.stringValue, !d1.isEmpty {
                    snap.wanDNS = d1
                }
                if snap.wanIPv6 == "-", let v6 = conn["ipv6"]?.stringValue, !v6.isEmpty, v6 != "::" {
                    snap.wanIPv6 = v6
                }
                if snap.uptimeText == "--", let up = conn["uptime"]?.stringValue, !up.isEmpty, up != "0" {
                    snap.rawUptimeSeconds = up
                    snap.uptimeText = ByteFormatter.formatUptime(up)
                }
            }
        }

        // Flat WAN IP & Uptime fallbacks
        if snap.wanIP == "-", let flatIP = (data["ipaddr"]?.stringValue ?? data["wan_ipaddr"]?.stringValue ?? data["wwan_ipaddr"]?.stringValue), !flatIP.isEmpty {
            snap.wanIP = flatIP
        }
        if snap.wanIPv6 == "-", let flatV6 = data["ipv6"]?.stringValue, !flatV6.isEmpty {
            snap.wanIPv6 = flatV6
        }
        if snap.uptimeText == "--" {
            if let flatUp = data["uptime"]?.stringValue, !flatUp.isEmpty, flatUp != "0" {
                snap.rawUptimeSeconds = flatUp
                snap.uptimeText = ByteFormatter.formatUptime(flatUp)
            }
        }

        // 5G / LTE Band, RSRP, RSRQ, SINR (3GPP TS 38.133 / TS 36.133 index conversion)
        let bandKeys = ["mnet_nr_band", "mnet_band", "mnet_cur_band", "mnet_work_band", "rf_nr_band", "rf_band", "mnet_lte_band"]
        for bk in bandKeys {
            if let b = data[bk]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
               !b.isEmpty, b != "0", b != "-", b.lowercased() != "none" {
                snap.band = formatBandLabel(b, is5G: snap.networkTypeBadge.contains("5G"))
                break
            }
        }
        if snap.band == nil, let lockInfo = data["mnet_band_lock_info"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !lockInfo.isEmpty {
            snap.band = parseLockedBandLabel(lockInfo, prefer5G: snap.networkTypeBadge.contains("5G"))
        }

        let is5G = snap.networkTypeBadge.contains("5G")
        if let rawRSRP = data["mnet_nr_rsrp"]?.intValue ?? data["mnet_rsrp"]?.intValue {
            snap.rsrp = convertRSRP(rawRSRP, is5G: is5G)
        }
        if let rawRSRQ = data["mnet_nr_rsrq"]?.doubleValue ?? data["mnet_rsrq"]?.doubleValue {
            snap.rsrq = convertRSRQ(rawRSRQ, is5G: is5G)
        }
        snap.sinr = data["mnet_nr_sinr"]?.doubleValue ?? data["mnet_sinr"]?.doubleValue
        snap.cellId = data["mnet_cell_id"]?.stringValue ?? data["mnet_pci"]?.stringValue

        if let t = data["device_battery_temperature"]?.doubleValue
            ?? data["device_temperature"]?.doubleValue
            ?? data["device_bat_temp"]?.doubleValue
            ?? data["battery_temperature"]?.doubleValue {
            let scaled = t > 150 ? (t / 10.0) : t
            if (0.0...120.0).contains(scaled) {
                snap.temperatureC = scaled
            }
        }
        if let mv = data["device_battery_voltage"]?.intValue, mv > 0 {
            snap.batteryVoltageMv = mv
        }
        if let ma = data["device_battery_current"]?.intValue {
            snap.batteryCurrentMa = ma
        }
        if let cap = data["device_battery_capacity"]?.intValue, cap > 0 {
            snap.batteryCapacityMah = cap
        }

        // Router 1-Day & 1-Month Total Statistics Extraction + Lifetime Odometer
        extractRouterTrafficStats(from: data, into: &snap)

        // 5G/4G Band Lock, AcqOrder Options, Power/Screen, Wi-Fi/USB/Bridge/Dialup Configs
        if let acqList = data["mnet_acqorder_list"]?.stringValue, !acqList.isEmpty {
            let items = acqList.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            if !items.isEmpty { snap.acqOrderOptions = items }
        }
        if let lockList = data["mnet_band_lock_list"]?.stringValue, !lockList.isEmpty {
            let parsed = parseBandListString(lockList)
            snap.availableLTEBands = parsed.lte
            snap.availableNR5GBands = parsed.nr5g
        }
        if let lockInfo = data["mnet_band_lock_info"]?.stringValue {
            let parsed = parseBandListString(lockInfo)
            snap.lockedLTEBands = parsed.lte
            snap.lockedNR5GBands = parsed.nr5g
        }
        if let lockType = data["mnet_band_lock_type"]?.stringValue, !lockType.isEmpty {
            snap.bandLockTypeRaw = lockType
        }

        if let psm = data["device_power_saving_mode"]?.stringValue, !psm.isEmpty {
            snap.powerSavingMode = psm.lowercased()
        }
        if let asSw = data["device_as_switch"]?.stringValue, !asSw.isEmpty {
            snap.autoSleepSwitch = asSw.lowercased()
        }
        if snap.autoSleepSwitch == "disable" {
            snap.autoSleepTimer = "0"
        } else if let asTimer = data["device_as_timer"]?.stringValue, !asTimer.isEmpty {
            snap.autoSleepTimer = asTimer
        }
        if let lcdSec = data["device_turnoff_lcd_time"]?.stringValue, !lcdSec.isEmpty {
            snap.lcdTurnOffSeconds = lcdSec
        }
        snap.acAutoStartEnabled = (data["device_ac_autostart"]?.stringValue?.lowercased() == "enable")
        snap.fastBootEnabled = (data["device_pseudo_enable"]?.stringValue?.lowercased() == "enable")

        if let txp = data["wifi_txpower_value_0"]?.stringValue, !txp.isEmpty {
            snap.wifiTxPowerLevel = txp
        }
        if let totSw = data["wifi_total_switch"]?.stringValue {
            snap.wifiTotalSwitchEnabled = (totSw != "0" && snap.wifiWorkStatus != "close")
        } else {
            snap.wifiTotalSwitchEnabled = (snap.wifiWorkStatus != "close")
        }
        if let iso = data["wifi_ap_isolate_0"]?.stringValue, !iso.isEmpty {
            snap.wifiApIsolate = iso
        }
        if let pri = data["rt_wifi_pri_switch"]?.stringValue, !pri.isEmpty {
            snap.wifiPrivacySwitch = pri
        }
        snap.usbTetheringEnabled = (data["device_usb_tethering_status"]?.stringValue?.lowercased() != "disable")
        if let usbSpd = data["device_usb_speed_type"]?.stringValue, !usbSpd.isEmpty {
            snap.usbSpeedType = usbSpd
        }
        if let passthruType = data["rt_ip_passthrough_lan_type"]?.stringValue, !passthruType.isEmpty {
            snap.ipPassthroughLanType = passthruType
        }
        if let dhcpSw = data["rt_dhcp_v4_switch"]?.stringValue, !dhcpSw.isEmpty {
            snap.dhcpServerEnabled = (dhcpSw.lowercased() != "disable")
        }
        if let dhcpStart = data["rt_dhcp_v4_start"]?.stringValue,
           let dhcpEnd = data["rt_dhcp_v4_end"]?.stringValue,
           !dhcpStart.isEmpty, !dhcpEnd.isEmpty {
            snap.dhcpPoolSummary = "\(dhcpStart) – \(dhcpEnd)"
        }
        if let defaultIdx = data["dialup_profile_default"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
           !defaultIdx.isEmpty,
           let rawProfile = data["dialup_profile_\(defaultIdx)"]?.stringValue {
            let parts = rawProfile.split(separator: ",", omittingEmptySubsequences: false).map {
                String($0).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if parts.count >= 6, !parts[5].isEmpty {
                let ipType = parts[5].lowercased()
                snap.activeProfileIPType = ipType
                snap.ipv6Enabled = (ipType != "ipv4")
            }
        }
        snap.mobileDataEnabled = (data["dialup_dataswitch"]?.stringValue?.lowercased() != "off")
        snap.dataRoamingEnabled = (data["dialup_roamswitch"]?.stringValue?.lowercased() == "on")

        // Device Hardware Fingerprint & eSIM (Feature 4)
        snap.manufacturer = data["device_manufacturer"]?.stringValue ?? ""
        snap.hardwareVersion = data["device_hardware_version"]?.stringValue ?? ""
        snap.modemVersion = data["device_modem_inter_version"]?.stringValue ?? ""
        snap.apVersion = data["device_ap_version"]?.stringValue ?? ""
        snap.deviceIMEI = data["device_imei"]?.stringValue ?? ""
        snap.deviceSN = data["device_sn"]?.stringValue ?? ""
        let fMac = data["ftm_device_mac"]?.stringValue ?? ""
        snap.deviceMAC = !fMac.isEmpty ? fMac : (data["ftm_wan_mac_0"]?.stringValue ?? "")
        snap.simMSISDN = data["mnet_sim_msisdn"]?.stringValue ?? ""
        snap.simIMSI = data["mnet_sim_imsi"]?.stringValue ?? ""
        snap.simSPN = data["mnet_sim_spn"]?.stringValue ?? ""
        snap.esimEID = data["esim_eid"]?.stringValue ?? ""
        snap.esimDefaultIndex = data["esim_profile_default"]?.stringValue ?? ""

        var eProfiles: [ESIMProfileEntry] = []
        for idx in 1...8 {
            if let raw = data["esim_profile_\(idx)"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
                let parts = raw.split(separator: ",", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespaces) }
                let iccid = parts.count > 1 ? parts[1] : (parts.first ?? raw)
                let name = parts.count > 2 && !parts[2].isEmpty ? parts[2] : "eSIM Profile \(idx)"
                let active = (snap.esimDefaultIndex == "\(idx)")
                eProfiles.append(ESIMProfileEntry(id: idx, iccid: iccid, name: name, isActive: active, raw: raw))
            }
        }
        snap.esimProfiles = eProfiles
    }

    private func parseBandListString(_ raw: String) -> (lte: [String], nr5g: [String]) {
        var lte: [String] = []
        var nr5g: [String] = []
        for segment in raw.split(separator: ";") {
            let s = segment.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.lowercased().hasPrefix("lte:") {
                lte = s.dropFirst(4).split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            } else if s.lowercased().hasPrefix("nr5g:") {
                nr5g = s.dropFirst(5).split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            }
        }
        return (lte, nr5g)
    }

    private func parseSignalLevel(_ val: MGDBValue?) -> Int {
        guard let raw = val?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !raw.isEmpty else {
            if let n = val?.intValue {
                return max(0, min(4, n))
            }
            return 0
        }
        switch raw {
        case "great", "excellent", "strong", "4", "5":
            return 4
        case "good", "3":
            return 3
        case "normal", "general", "fair", "mid", "moderate", "2":
            return 2
        case "weak", "poor", "bad", "low", "1":
            return 1
        case "none", "nosignal", "no service", "no_service", "0":
            return 0
        default:
            if let n = Int(raw) {
                return max(0, min(4, n))
            }
            return 0
        }
    }

    private func format80211Mode(_ mode: String) -> String {
        switch mode.lowercased() {
        case "be": return "802.11be"
        case "ax": return "802.11ax"
        case "ac": return "802.11ac"
        case "n":  return "802.11n"
        case "g":  return "802.11g"
        case "b":  return "802.11b"
        case "a":  return "802.11a"
        default:   return ""
        }
    }

    private func parseConnInfoCSV(_ raw: String, deviceUptime: Int?) -> (
        status: String,
        uptimeSecs: Int?,
        mac: String,
        ip: String,
        netmask: String,
        gateway: String,
        dns1: String,
        dns2: String,
        ipv6: String,
        ipv6dns1: String,
        ipv6dns2: String,
        iface: String
    )? {
        let parts = raw.split(separator: ",", omittingEmptySubsequences: false).map {
            String($0).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard parts.count >= 9 else { return nil }
        let status = parts[0].lowercased()
        let startSec = Int(parts[1])
        var uptimeSecs: Int? = nil
        if status == "connected", let devUp = deviceUptime, let start = startSec, devUp >= start {
            uptimeSecs = devUp - start
        }
        let dns2 = parts.count > 7 ? parts[7] : ""
        let v6dns1 = parts.count > 9 ? parts[9] : ""
        let v6dns2 = parts.count > 10 ? parts[10] : ""
        let iface = parts.count > 11 ? parts[11] : ""
        return (status, uptimeSecs, parts[2], parts[3], parts[4], parts[5], parts[6], dns2, parts[8], v6dns1, v6dns2, iface)
    }

    private func formatBandLabel(_ raw: String, is5G: Bool) -> String {
        let lower = raw.lowercased()
        if lower.hasPrefix("n") {
            return lower
        }
        if lower.hasPrefix("b") {
            return "B" + lower.dropFirst()
        }
        if let num = Int(raw), num > 0 {
            return is5G ? "n\(num)" : "B\(num)"
        }
        return raw
    }

    private func parseLockedBandLabel(_ lockInfo: String, prefer5G: Bool) -> String? {
        var nrBands: [String] = []
        var lteBands: [String] = []
        for segment in lockInfo.split(separator: ";") {
            let s = segment.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.lowercased().hasPrefix("nr5g:") {
                let items = s.dropFirst(5).split(separator: ",").map { formatBandLabel(String($0).trimmingCharacters(in: .whitespaces), is5G: true) }.filter { !$0.isEmpty }
                nrBands.append(contentsOf: items)
            } else if s.lowercased().hasPrefix("lte:") {
                let items = s.dropFirst(4).split(separator: ",").map { formatBandLabel(String($0).trimmingCharacters(in: .whitespaces), is5G: false) }.filter { !$0.isEmpty }
                lteBands.append(contentsOf: items)
            }
        }
        let chosen = prefer5G ? (nrBands.isEmpty ? lteBands : nrBands) : (lteBands.isEmpty ? nrBands : lteBands)
        if chosen.count == 1 {
            return chosen[0]
        } else if !chosen.isEmpty && chosen.count <= 3 {
            return chosen.joined(separator: "+")
        }
        return nil
    }

    private func extractRouterTrafficStats(from data: [String: MGDBValue], into snap: inout NC03Snapshot) {
        let slot = data["mnet_sim_slot"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "1"
        let uq = data["mnet_uq_state"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "no"
        let com = data["mnet_com_mode"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "standard"
        let isRoam = data["mnet_roam_status"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "on"

        let dayKey: String
        let monthKey: String

        if slot == "2" {
            // eSIM
            if uq == "yes" && com == "plus_area" {
                dayKey = isRoam ? "a_e_day_data_used_r" : "a_e_day_data_used"
                monthKey = isRoam ? "a_e_data_used_r" : "a_e_data_used"
            } else {
                dayKey = isRoam ? "statistics_e_day_data_used_r" : "statistics_e_day_data_used"
                monthKey = isRoam ? "statistics_e_data_used_r" : "statistics_e_data_used"
            }
        } else if slot == "3" {
            // CloudSIM
            dayKey = isRoam ? "st_c_day_data_used_r" : "st_c_day_data_used"
            monthKey = isRoam ? "st_c_data_used_r" : "st_c_data_used"
        } else {
            // Physical SIM ("1")
            if uq == "yes" && com == "plus_area" {
                dayKey = isRoam ? "a_day_data_used_r" : "a_day_data_used"
                monthKey = isRoam ? "a_data_used_r" : "a_data_used"
            } else {
                dayKey = isRoam ? "statistics_day_data_used_r" : "statistics_day_data_used"
                monthKey = isRoam ? "statistics_data_used_r" : "statistics_data_used"
            }
        }

        if let dayVal = data[dayKey] {
            snap.routerDayUsedBytes = dayVal.uint64Value ?? parseTrafficBytes(dayVal)
        }
        if let monthVal = data[monthKey] {
            snap.routerMonthUsedBytes = monthVal.uint64Value ?? parseTrafficBytes(monthVal)
        }

        let rx = data["statistics_rx_bytes"]?.uint64Value
        let tx = data["statistics_tx_bytes"]?.uint64Value
        let total = data["statistics_total_bytes"]?.uint64Value
        snap.lifetimeRxBytes = rx
        snap.lifetimeTxBytes = tx
        if let t = total, t > 0 {
            snap.lifetimeTotalBytes = t
        } else if let r = rx, let t = tx, r + t > 0 {
            snap.lifetimeTotalBytes = r + t
        }
    }

    private func parseTrafficBytes(_ val: MGDBValue) -> UInt64? {
        if let obj = val.objectValue {
            let rx = obj["rx"]?.uint64Value ?? obj["rx_bytes"]?.uint64Value ?? obj["dl"]?.uint64Value ?? 0
            let tx = obj["tx"]?.uint64Value ?? obj["tx_bytes"]?.uint64Value ?? obj["ul"]?.uint64Value ?? 0
            let total = obj["total"]?.uint64Value ?? obj["used"]?.uint64Value ?? (rx + tx)
            return total > 0 ? total : nil
        }
        guard let str = val.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !str.isEmpty else {
            return nil
        }
        let upper = str.uppercased()
        if upper.hasSuffix("TB"), let d = Double(upper.replacingOccurrences(of: "TB", with: "").trimmingCharacters(in: .whitespaces)) {
            return UInt64(d * 1024 * 1024 * 1024 * 1024)
        }
        if upper.hasSuffix("GB"), let d = Double(upper.replacingOccurrences(of: "GB", with: "").trimmingCharacters(in: .whitespaces)) {
            return UInt64(d * 1024 * 1024 * 1024)
        }
        if upper.hasSuffix("MB"), let d = Double(upper.replacingOccurrences(of: "MB", with: "").trimmingCharacters(in: .whitespaces)) {
            return UInt64(d * 1024 * 1024)
        }
        if upper.hasSuffix("KB"), let d = Double(upper.replacingOccurrences(of: "KB", with: "").trimmingCharacters(in: .whitespaces)) {
            return UInt64(d * 1024)
        }
        if let u = val.uint64Value, u > 0 {
            return u
        }
        return nil
    }

    public func fetchConnectedClients() async throws -> (clients: [ConnectedClient], count: Int?) {
        let (res, _, _) = try await postJSON(path: "action/router_get_hosts_info", bodyObj: [String: String]())
        var list: [ConnectedClient] = []

        let payload = res["data"]?.objectValue ?? res
        let hostsCount = payload["rt_hosts_count"]?.intValue

        func appendFromArray(_ items: [MGDBValue]) {
            for item in items {
                if let obj = item.objectValue {
                    let rawName = obj["rt_hosts_hostname"]?.stringValue
                        ?? obj["hostname"]?.stringValue
                        ?? obj["host_name"]?.stringValue
                        ?? obj["device_name"]?.stringValue
                        ?? obj["name"]?.stringValue
                        ?? ""
                    let name = rawName.isEmpty ? "-" : rawName
                    let ip = obj["rt_hosts_ip"]?.stringValue
                        ?? obj["ipaddr"]?.stringValue
                        ?? obj["ip"]?.stringValue
                        ?? obj["ip_addr"]?.stringValue
                        ?? "-"
                    let mac = (obj["rt_hosts_mac"]?.stringValue
                        ?? obj["mac"]?.stringValue
                        ?? obj["macaddr"]?.stringValue
                        ?? obj["mac_addr"]?.stringValue
                        ?? "").uppercased()
                    let rawType = (obj["rt_hosts_type"]?.stringValue
                        ?? obj["connect_type"]?.stringValue
                        ?? obj["band"]?.stringValue
                        ?? obj["interface"]?.stringValue
                        ?? "wifi").lowercased()
                    let band: String = {
                        switch rawType {
                        case "eth":  return "LAN"
                        case "wifi": return "Wi-Fi"
                        case "usb":  return "USB"
                        default:     return rawType.isEmpty ? "Wi-Fi" : rawType
                        }
                    }()
                    let ssid = obj["rt_hosts_ssid"]?.stringValue
                    let uptimeSecs = obj["rt_hosts_uptime"]?.intValue
                    if ip != "-" || !mac.isEmpty {
                        list.append(ConnectedClient(
                            hostname: name,
                            ip: ip,
                            mac: mac,
                            band: band,
                            uptimeSeconds: uptimeSecs,
                            ssid: (ssid?.isEmpty == false) ? ssid : nil
                        ))
                    }
                }
            }
        }

        if case .array(let items) = payload["rt_hosts_list"] {
            appendFromArray(items)
        } else {
            for (_, v) in res {
                if case .array(let items) = v {
                    appendFromArray(items)
                } else if let inner = v.objectValue {
                    for (_, iv) in inner {
                        if case .array(let items) = iv {
                            appendFromArray(items)
                        }
                    }
                }
            }
        }
        return (list, hostsCount ?? list.count)
    }

    public func toggleCommunicationMode(currentRaw: String) async throws -> Bool {
        let lower = currentRaw.lowercased()
        let nextMode = (lower == "plus_area" || lower == "1" || lower.contains("pa")) ? "standard" : "plus_area"
        let res = try await postWriteJSON(path: "action/mnet_set_com_mode", bodyObj: ["mnet_com_mode": nextMode])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setBatterySafeCharge(enabled: Bool) async throws -> Bool {
        let value = enabled ? "enable" : "disable"
        let res = try await postWriteJSON(
            path: "action/device_set_battery_safe_charge",
            bodyObj: ["device_bat_safe_charge_switch": value]
        )
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    // MARK: - Hardware, RF, Power, Wi-Fi, USB & System Controls

    public func setBandLock(lteBands: [String], nr5gBands: [String]) async throws -> Bool {
        let band4g = lteBands.isEmpty ? "unlock" : "lock"
        let band5g = nr5gBands.isEmpty ? "unlock" : "lock"
        var parts: [String] = []
        if !lteBands.isEmpty { parts.append("lte:" + lteBands.joined(separator: ",")) }
        if !nr5gBands.isEmpty { parts.append("nr5g:" + nr5gBands.joined(separator: ",")) }
        let payload: [String: String] = [
            "mnet_band_lock_type": "\(band4g),\(band5g)",
            "mnet_band_lock_info": parts.joined(separator: ";")
        ]
        let res = try await postWriteJSON(path: "action/mnet_set_band_lock_switch", bodyObj: payload)
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setNR5GConfigMode(_ mode: String) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/mnet_set_nr5g_config_mode", bodyObj: ["mnet_nr5g_config_mode": mode])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setPreferredNetworkMode(_ acqOrder: String) async throws -> Bool {
        let payload: [String: String] = [
            "mnet_acqorder": acqOrder,
            "mnet_scan_mode": "auto"
        ]
        let res = try await postWriteJSON(path: "action/mnet_set_prefer_net_mode", bodyObj: payload)
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setMobileData(enabled: Bool) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/dialup_set_dataswitch", bodyObj: ["dialup_dataswitch": enabled ? "on" : "off"])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setDataRoaming(enabled: Bool) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/dialup_set_roamswitch", bodyObj: ["dialup_roamswitch": enabled ? "on" : "off"])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setFastBoot(enabled: Bool) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/pseudo_shutdown_set", bodyObj: ["device_pseudo_enable": enabled ? "enable" : "disable"])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func rebootDevice() async throws -> Bool {
        let res = try await postWriteJSON(path: "action/reboot", bodyObj: [String: String]())
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setPowerSavingMode(_ mode: String) async throws -> Bool {
        var reqs: [[String: Any]] = [
            [
                "action": "/action/device_set_power_saving_mode",
                "priority": 1,
                "data": ["device_power_saving_mode": mode]
            ]
        ]
        if mode == "eco" {
            reqs.append([
                "action": "/action/lcd_set_eco_display_time_state",
                "priority": 2,
                "data": ["lcd_eco_display_time_state": "0"]
            ])
        }
        let res = try await postWriteJSON(path: "goform/schedule_process", bodyObj: ["reqs": reqs])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setAutoSleep(timer: String) async throws -> Bool {
        let body: [String: String] = timer == "0"
            ? ["device_as_switch": "disable"]
            : ["device_as_switch": "enable", "device_as_timer": timer]
        let res = try await postWriteJSON(path: "action/device_set_autosleep", bodyObj: body)
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setLCDTurnOffTime(seconds: String, isEco: Bool) async throws -> Bool {
        if !isEco {
            let res = try await postWriteJSON(path: "action/device_set_turnoff_lcd_time", bodyObj: ["device_turnoff_lcd_time": seconds])
            return (res["retcode"]?.intValue ?? -1) == 0
        }
        let reqs: [[String: Any]] = [
            [
                "action": "/action/device_set_turnoff_lcd_time",
                "priority": 1,
                "data": ["device_turnoff_lcd_time": seconds]
            ],
            [
                "action": "/action/lcd_set_eco_display_time_state",
                "priority": 2,
                "data": ["lcd_eco_display_time_state": "1"]
            ]
        ]
        let res = try await postWriteJSON(path: "goform/schedule_process", bodyObj: ["reqs": reqs])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setACAutoStart(enabled: Bool) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/device_set_ac_autostart", bodyObj: ["device_ac_autostart": enabled ? "enable" : "disable"])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setWifiTxPower(level: String) async throws -> Bool {
        let values: (String, String, String) = {
            switch level {
            case "10": return ("10", "11", "2")
            case "7":  return ("7", "8", "-1")
            case "4":  return ("4", "5", "-4")
            default:   return ("20", "20", "5")
            }
        }()
        let payload: [String: String] = [
            "wifi_txpower_value_0": values.0,
            "wifi_txpower_value_1": values.1,
            "wifi_txpower_value_2": values.2
        ]
        let res = try await postWriteJSON(path: "action/wifi_set_ap_txpower", bodyObj: payload)
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setWifiPrivacySeparator(isolate: String, priSwitch: String) async throws -> Bool {
        let reqs: [[String: Any]] = [
            [
                "action": "/action/wifi_set_basic_params",
                "data": [
                    "wifi_ap_isolate_0": isolate,
                    "wifi_ap_isolate_1": isolate,
                    "wifi_ap_isolate_2": isolate
                ]
            ],
            [
                "action": "/action/router_set_privacy_separator_params",
                "data": [
                    "rt_wifi_pri_switch": priSwitch,
                    "rt_all_pri_switch": "disable"
                ]
            ]
        ]
        let res = try await postWriteJSON(path: "goform/schedule_process", bodyObj: ["reqs": reqs])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setWifiTotalSwitch(enabled: Bool) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/wifi_set_total_switch", bodyObj: ["wifi_total_switch": enabled ? "1" : "0"])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    /// Multi-step Wi-Fi recovery without factory reset: exits ECO mode, enables total switch, and re-enables 5GHz AP (`wifi_state_0 = ap_enable`)
    public func forceRecoverWifi(ssid: String) async throws -> Bool {
        _ = try? await setPowerSavingMode("normal")
        let r1 = (try? await setWifiTotalSwitch(enabled: true)) ?? false
        let r2 = ((try? await postWriteJSON(
            path: "action/wifi_set_basic_params",
            bodyObj: [
                "wifi_work_status": "open",
                "wifi_work_band": "5g",
                "wifi_state_0": "ap_enable"
            ]
        ))?["retcode"]?.intValue ?? -1) == 0
        let r3 = ((try? await postWriteJSON(
            path: "action/wifi_set_ap_params",
            bodyObj: [
                "wifi_work_band": "5g",
                "wifi_state_0": "ap_enable",
                "wifi_ssid_0": ssid.isEmpty ? "Zero" : ssid
            ]
        ))?["retcode"]?.intValue ?? -1) == 0
        lastControlConfigData.removeAll()
        return r1 || r2 || r3
    }

    public func setUSBTethering(enabled: Bool) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/device_set_usb_tethering", bodyObj: ["device_usb_tethering_status": enabled ? "enable" : "disable"])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setUSBSpeedType(_ speed: String) async throws -> Bool {
        let res = try await postWriteJSON(path: "action/device_set_usb_speed_type", bodyObj: ["device_usb_speed_type": speed])
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setIPPassthrough(enabled: Bool, lanType: String) async throws -> Bool {
        let payload: [String: String] = [
            "rt_ip_passthrough_switch": enabled ? "enable" : "disable",
            "rt_ip_passthrough_lan_type": lanType
        ]
        let res = try await postWriteJSON(path: "action/router_set_ip_passthrough_params", bodyObj: payload)
        return (res["retcode"]?.intValue ?? -1) == 0
    }

    public func setDHCPServerEnabled(_ enabled: Bool) async throws -> Bool {
        let keys = [
            "rt_dhcp_v4_switch", "rt_dhcp_v4_gw", "rt_dhcp_v4_mask",
            "rt_dhcp_v4_start", "rt_dhcp_v4_end", "rt_dhcp_lease_time",
            "rt_dhcp_dns_proxy", "rt_dhcp_dns_addr"
        ]
        let (cfgRes, _, _) = try await postJSON(path: "action/get_mgdb_params", bodyObj: ["keys": keys])
        let data = cfgRes["data"]?.objectValue ?? [:]

        func str(_ key: String, fallback: String) -> String {
            if let s = data[key]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                return s
            }
            return fallback
        }

        let gw = str("rt_dhcp_v4_gw", fallback: "192.168.0.1")
        let mask = str("rt_dhcp_v4_mask", fallback: "255.255.255.0")
        let start = str("rt_dhcp_v4_start", fallback: "192.168.0.100")
        let end = str("rt_dhcp_v4_end", fallback: "192.168.0.200")
        let leaseTime = data["rt_dhcp_lease_time"]?.intValue
            ?? Int(data["rt_dhcp_lease_time"]?.stringValue ?? "")
            ?? 86400
        let dnsProxy = str("rt_dhcp_dns_proxy", fallback: "true")
        let dnsAddr = data["rt_dhcp_dns_addr"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        var payload: [String: Any] = [
            "rt_dhcp_v4_switch": enabled ? "enable" : "disable",
            "rt_dhcp_v4_gw": gw,
            "rt_dhcp_v4_mask": mask,
            "rt_dhcp_v4_start": start,
            "rt_dhcp_v4_end": end,
            "rt_dhcp_lease_time": leaseTime,
            "rt_dhcp_dns_proxy": dnsProxy
        ]
        if dnsProxy.lowercased() == "false" && !dnsAddr.isEmpty {
            payload["rt_dhcp_dns_addr"] = dnsAddr
        }

        let res = try await postWriteJSON(path: "action/router_set_dhcp_params", bodyObj: payload)
        guard (res["retcode"]?.intValue ?? -1) == 0 else { return false }
        lastControlConfigData.removeAll()
        _ = try await rebootDevice()
        return true
    }

    public func setIPv6Enabled(_ enabled: Bool) async throws -> Bool {
        let (idxRes, _, _) = try await postJSON(
            path: "action/get_mgdb_params",
            bodyObj: ["keys": ["dialup_profile_default", "mnet_sim_slot"]]
        )
        let idxData = idxRes["data"]?.objectValue ?? [:]
        let rawIdx = idxData["dialup_profile_default"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? idxData["dialup_profile_default"]?.intValue.map { String($0) }
            ?? "1"
        let defaultIdx = rawIdx.isEmpty ? "1" : rawIdx

        let profileKey = "dialup_profile_\(defaultIdx)"
        let (profRes, _, _) = try await postJSON(path: "action/get_mgdb_params", bodyObj: ["keys": [profileKey]])
        guard let rawProfile = profRes["data"]?.objectValue?[profileKey]?.stringValue,
              !rawProfile.isEmpty else {
            return false
        }

        var parts = rawProfile.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 7 else { return false }
        parts[5] = enabled ? "ipv4v6" : "ipv4"
        let updatedCSV = parts.joined(separator: ",")

        let payload: [String: String] = [
            "index": defaultIdx,
            "dialup_profile": updatedCSV
        ]
        let res = try await postWriteJSON(path: "action/dialup_set_profile", bodyObj: payload)
        guard (res["retcode"]?.intValue ?? -1) == 0 else { return false }
        lastControlConfigData.removeAll()
        return true
    }

    private func convertRSRP(_ raw: Int, is5G: Bool) -> Int? {
        if raw < 0 { return raw }
        if raw > 0 { return is5G ? (raw - 156) : (raw - 140) }
        return nil
    }

    private func convertRSRQ(_ raw: Double, is5G: Bool) -> Double? {
        if raw < 0 { return raw }
        if raw > 0 { return is5G ? ((raw - 87.0) * 0.5) : ((raw - 39.0) * 0.5) }
        return nil
    }

    public func probeRadioMetrics() async throws -> (
        sysmode: String,
        subSysmode: String,
        sigLevel: Int,
        rsrp: Int?,
        rsrq: Double?,
        sinr: Double?,
        dialStatus: String
    ) {
        let keys = [
            "mnet_sysmode", "mnet_sub_sysmode", "mnet_sig_level",
            "mnet_rsrp", "mnet_rsrq", "mnet_sinr", "dialup_dial_status"
        ]
        let (res, _, _) = try await postJSON(path: "action/get_mgdb_params", bodyObj: ["keys": keys])
        let data = res["data"]?.objectValue ?? [:]
        let sysmode = data["mnet_sysmode"]?.stringValue ?? ""
        let subSysmode = data["mnet_sub_sysmode"]?.stringValue ?? ""
        let sigLevel = parseSignalLevel(data["mnet_sig_level"])
        let lowerSys = sysmode.lowercased()
        let is5G = lowerSys.contains("nr") || lowerSys.contains("5g")
        let rsrp = data["mnet_rsrp"]?.intValue.flatMap { convertRSRP($0, is5G: is5G) }
        let rsrq = data["mnet_rsrq"]?.doubleValue.flatMap { convertRSRQ($0, is5G: is5G) }
        let sinr = data["mnet_sinr"]?.doubleValue
        let dialStatus = data["dialup_dial_status"]?.stringValue ?? ""
        return (sysmode, subSysmode, sigLevel, rsrp, rsrq, sinr, dialStatus)
    }
}
