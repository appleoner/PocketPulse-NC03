import Foundation
import Darwin
import Network

public struct InterfaceCounters: Sendable {
    public let interfaceName: String
    public let localIP: String
    public let rxBytes: UInt64
    public let txBytes: UInt64
    public let timestamp: TimeInterval
}

public final class SystemTelemetry: @unchecked Sendable {
    private var previousCounters: InterfaceCounters?

    public init() {}

    public func sampleSpeed(preferredSubnetPrefix: String = "192.168.0.") -> (
        downloadBps: Double,
        uploadBps: Double,
        deltaRx: UInt64,
        deltaTx: UInt64,
        localIP: String,
        interfaceName: String,
        onNC03Subnet: Bool
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        guard let current = readActiveInterface(preferredPrefix: preferredSubnetPrefix, timestamp: now) else {
            return (0, 0, 0, 0, "-", "-", false)
        }

        let onSubnet = current.localIP.hasPrefix(preferredSubnetPrefix)
        defer { previousCounters = current }

        guard let prev = previousCounters,
              prev.interfaceName == current.interfaceName,
              prev.localIP == current.localIP,
              now > prev.timestamp,
              (now - prev.timestamp) <= 10.0 else {
            return (0, 0, 0, 0, current.localIP, current.interfaceName, onSubnet)
        }

        let dt = now - prev.timestamp
        let dRx = current.rxBytes >= prev.rxBytes ? (current.rxBytes - prev.rxBytes) : 0
        let dTx = current.txBytes >= prev.txBytes ? (current.txBytes - prev.txBytes) : 0

        let downBps = Double(dRx) / dt
        let upBps = Double(dTx) / dt
        return (downBps, upBps, dRx, dTx, current.localIP, current.interfaceName, onSubnet)
    }

    private func readActiveInterface(preferredPrefix: String, timestamp: TimeInterval) -> InterfaceCounters? {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else { return nil }
        defer { freeifaddrs(ifaddrPtr) }

        var ipv4ByInterface: [String: String] = [:]
        var bytesByInterface: [String: (rx: UInt64, tx: UInt64)] = [:]

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            let flags = Int32(addr.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_LOOPBACK) == 0
            let name = String(cString: addr.pointee.ifa_name)

            if isUp, let sa = addr.pointee.ifa_addr {
                let family = Int32(sa.pointee.sa_family)
                if family == AF_INET {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(sa, socklen_t(sa.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                        let ip = String(cString: hostname)
                        if !ip.hasPrefix("169.254.") {
                            ipv4ByInterface[name] = ip
                        }
                    }
                } else if family == AF_LINK, let dataPtr = addr.pointee.ifa_data {
                    let ifData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                    let prev = bytesByInterface[name] ?? (0, 0)
                    bytesByInterface[name] = (
                        rx: max(prev.rx, UInt64(ifData.ifi_ibytes)),
                        tx: max(prev.tx, UInt64(ifData.ifi_obytes))
                    )
                }
            }
            cursor = addr.pointee.ifa_next
        }

        let subnetKeys = ipv4ByInterface
            .filter { $0.value.hasPrefix(preferredPrefix) }
            .keys
            .sorted { a, b in
                if a == "en0" { return false }
                if b == "en0" { return true }
                return a < b
            }
        if let matchKey = subnetKeys.first,
           let matchIP = ipv4ByInterface[matchKey],
           let counters = bytesByInterface[matchKey] {
            return InterfaceCounters(interfaceName: matchKey, localIP: matchIP, rxBytes: counters.rx, txBytes: counters.tx, timestamp: timestamp)
        }

        let sortedCandidates = ipv4ByInterface.keys.sorted { a, b in
            if a == "en0" { return true }
            if b == "en0" { return false }
            return a < b
        }
        if let firstKey = sortedCandidates.first(where: { $0.hasPrefix("en") || $0.hasPrefix("bridge") }),
           let ip = ipv4ByInterface[firstKey],
           let counters = bytesByInterface[firstKey] {
            return InterfaceCounters(interfaceName: firstKey, localIP: ip, rxBytes: counters.rx, txBytes: counters.tx, timestamp: timestamp)
        }

        return nil
    }

    public static func inferPhysicalMedium(interfaceName: String, onNC03Subnet: Bool, snapshot: NC03Snapshot) -> PhysicalLinkMedium {
        guard onNC03Subnet || snapshot.isConnectedToNC03 else { return .standby }
        if interfaceName != "en0" && interfaceName.hasPrefix("en") {
            if snapshot.rawMGDBPreview["rt_internet_mode"]?.lowercased().contains("eth") == true {
                return .cradleLAN
            }
            return .usbDirect
        }
        if snapshot.supports6G && snapshot.is6GEnabled {
            return .wifi7_6GHz
        }
        if snapshot.is5GEnabled {
            return .wifi_5GHz
        }
        if snapshot.is24GEnabled {
            return .wifi_24GHz
        }
        return interfaceName == "en0" ? .wifi_5GHz : .lanConnected
    }

    public static func findSubnetInterfaceName(prefix: String = "192.168.0.") -> String? {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else { return nil }
        defer { freeifaddrs(ifaddrPtr) }

        var matches: [String] = []
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            let flags = Int32(addr.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_LOOPBACK) == 0
            let name = String(cString: addr.pointee.ifa_name)
            if isUp, !name.hasPrefix("utun"), let sa = addr.pointee.ifa_addr, Int32(sa.pointee.sa_family) == AF_INET {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(sa, socklen_t(sa.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: hostname)
                    if ip.hasPrefix(prefix) {
                        matches.append(name)
                    }
                }
            }
            cursor = addr.pointee.ifa_next
        }
        // Prefer physical/USB en* interface if multiple exist
        return matches.sorted { a, b in
            if a == "en0" { return false }
            if b == "en0" { return true }
            return a < b
        }.first
    }

    /// Direct kernel-level TCP latency check bound via IP_BOUND_IF to bypass Shadowrocket/Clash TUN (`utun*`)
    public static func measureDirectTCPLatencyMs(
        host: String,
        port: UInt16,
        bindSubnetPrefix: String = "192.168.0.",
        timeout: TimeInterval = 1.5
    ) async -> Double? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
                guard fd >= 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                defer { Darwin.close(fd) }

                if let ifName = findSubnetInterfaceName(prefix: bindSubnetPrefix) {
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
                addr.sin_port = port.bigEndian
                guard inet_pton(AF_INET, host, &addr.sin_addr) == 1 else {
                    continuation.resume(returning: nil)
                    return
                }

                let start = ProcessInfo.processInfo.systemUptime
                let connRes = withUnsafePointer(to: &addr) {
                    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                        Darwin.connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }

                if connRes == 0 {
                    continuation.resume(returning: (ProcessInfo.processInfo.systemUptime - start) * 1000.0)
                    return
                }
                if errno != EINPROGRESS {
                    continuation.resume(returning: nil)
                    return
                }

                var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
                let waitMs = Int32(max(100, timeout * 1000.0))
                let pr = Darwin.poll(&pfd, 1, waitMs)
                guard pr > 0 else {
                    continuation.resume(returning: nil)
                    return
                }

                var soErr: Int32 = 0
                var len = socklen_t(MemoryLayout<Int32>.size)
                if getsockopt(fd, SOL_SOCKET, SO_ERROR, &soErr, &len) == 0, soErr == 0 {
                    continuation.resume(returning: (ProcessInfo.processInfo.systemUptime - start) * 1000.0)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private final class LatencyResumeBox: @unchecked Sendable {
        let lock = NSLock()
        var finished = false
    }

    public static func measureTCPLatencyMs(host: String, port: UInt16, timeout: TimeInterval = 2.0) async -> Double? {
        await withCheckedContinuation { continuation in
            let queue = DispatchQueue(label: "com.pocketpulse.ping.\(host)")
            let endpointHost = NWEndpoint.Host(host)
            guard let endpointPort = NWEndpoint.Port(rawValue: port) else {
                continuation.resume(returning: nil)
                return
            }
            let conn = NWConnection(host: endpointHost, port: endpointPort, using: .tcp)
            let box = LatencyResumeBox()
            let start = ProcessInfo.processInfo.systemUptime

            let complete: @Sendable (Double?) -> Void = { value in
                box.lock.lock()
                defer { box.lock.unlock() }
                guard !box.finished else { return }
                box.finished = true
                conn.cancel()
                continuation.resume(returning: value)
            }

            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let elapsedMs = (ProcessInfo.processInfo.systemUptime - start) * 1000.0
                    complete(elapsedMs)
                case .failed, .cancelled:
                    complete(nil)
                default:
                    break
                }
            }
            conn.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                complete(nil)
            }
        }
    }

    public static func fetchPublicIPInfo() async -> PublicIPInfo? {
        guard let url = URL(string: "https://ipwho.is/") else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 4.0
        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let ip = json["ip"] as? String {
                let cc = (json["country_code"] as? String) ?? ""
                let city = (json["city"] as? String) ?? ""
                var isp = ""
                var asn = ""
                if let conn = json["connection"] as? [String: Any] {
                    isp = (conn["isp"] as? String) ?? (conn["org"] as? String) ?? ""
                    if let asnNum = conn["asn"] as? Int {
                        asn = "AS\(asnNum)"
                    }
                }
                return PublicIPInfo(ip: ip, countryCode: cc, city: city, isp: isp, asn: asn)
            }
        } catch {}
        return nil
    }
}
