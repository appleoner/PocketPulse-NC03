import Foundation
import SwiftUI

public struct SpeedSample: Identifiable, Sendable {
    public let id = UUID()
    public let timestamp: Date
    public let downloadBps: Double
    public let uploadBps: Double
}

public struct ConnectedClient: Identifiable, Codable, Sendable, Equatable {
    public var id: String { mac.isEmpty ? ip : mac }
    public let hostname: String
    public let ip: String
    public let mac: String
    public let band: String
    public let uptimeSeconds: Int?
    public let ssid: String?

    public init(
        hostname: String,
        ip: String,
        mac: String,
        band: String,
        uptimeSeconds: Int? = nil,
        ssid: String? = nil
    ) {
        self.hostname = hostname
        self.ip = ip
        self.mac = mac
        self.band = band
        self.uptimeSeconds = uptimeSeconds
        self.ssid = ssid
    }

    public var uptimeDisplay: String {
        guard let secs = uptimeSeconds, secs >= 0 else { return "-" }
        return ByteFormatter.formatDurationHMS(secs)
    }
}

public struct BandScanResult: Identifiable, Sendable, Equatable {
    public var id: String { band }
    public let band: String
    public let is5G: Bool
    public let isCovered: Bool
    public let rsrp: Int?
    public let rsrq: Double?
    public let sinr: Double?
    public let signalLevel: Int
    public let sysmode: String
    public let score: Double

    public init(
        band: String,
        is5G: Bool,
        isCovered: Bool,
        rsrp: Int? = nil,
        rsrq: Double? = nil,
        sinr: Double? = nil,
        signalLevel: Int = 0,
        sysmode: String = "",
        score: Double = -999.0
    ) {
        self.band = band
        self.is5G = is5G
        self.isCovered = isCovered
        self.rsrp = rsrp
        self.rsrq = rsrq
        self.sinr = sinr
        self.signalLevel = signalLevel
        self.sysmode = sysmode
        self.score = score
    }
}

public struct ESIMProfileEntry: Identifiable, Sendable, Equatable {
    public let id: Int
    public let iccid: String
    public let name: String
    public let isActive: Bool
    public let raw: String

    public init(id: Int, iccid: String, name: String, isActive: Bool, raw: String) {
        self.id = id
        self.iccid = iccid
        self.name = name
        self.isActive = isActive
        self.raw = raw
    }
}

public enum PhysicalLinkMedium: String, Sendable {
    case wifi7_6GHz = "Wi-Fi 7 · 6GHz"
    case wifi_5GHz  = "Wi-Fi · 5GHz"
    case wifi_24GHz = "Wi-Fi · 2.4GHz"
    case usbDirect  = "USB-C 直连"
    case cradleLAN  = "Cradle 千兆底座"
    case lanConnected = "已连接 NC03"
    case standby    = "未连接"

    public var displayTitle: String {
        switch self {
        case .wifi7_6GHz:   return "Wi-Fi 7 · 6GHz"
        case .wifi_5GHz:    return "Wi-Fi · 5GHz"
        case .wifi_24GHz:   return "Wi-Fi · 2.4GHz"
        case .usbDirect:    return L10n.t("USB-C 直连", "USB-C Direct")
        case .cradleLAN:    return L10n.t("Cradle 千兆底座", "Cradle 1G LAN")
        case .lanConnected: return L10n.t("已连接 NC03", "NC03 Connected")
        case .standby:      return L10n.t("未连接", "Offline")
        }
    }
}

public enum MenuBarDensityMode: String, CaseIterable, Identifiable {
    case ultraCompact = "超窄紧凑 (48pt)"
    case compact      = "标准双行 (82pt)"
    case full         = "炫技波形全开 (108pt)"

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .ultraCompact: return L10n.t("超窄紧凑 (48pt)", "Ultra Compact (48pt)")
        case .compact:      return L10n.t("标准双行 (82pt)", "Standard Dual (82pt)")
        case .full:         return L10n.t("波形全开 (108pt)", "Full Sparkline (108pt)")
        }
    }
}

public struct NC03Snapshot: Sendable {
    public var isConnectedToNC03: Bool = false
    public var isLoggedIn: Bool = false
    public var productName: String = "HYBRID Wi-Fi 5G NC03"
    public var softwareVersion: String = "-"
    public var operatorName: String = "-"
    public var networkTypeBadge: String = "5G"
    public var simSlotBadge: String = "实体 SIM"
    public var comModeBadge: String = "ST 标准"
    public var rawComMode: String = "0"
    public var signalLevel: Int = 0
    public var rsrp: Int? = nil
    public var rsrq: Double? = nil
    public var sinr: Double? = nil
    public var band: String? = nil
    public var cellId: String? = nil
    public var simICCID: String = ""
    public var acqOrder: String = ""
    public var nr5gConfigMode: String = ""
    public var subSysmode: String = ""
    public var uqState: String = ""
    public var batterySafeChargeEnabled: Bool = false
    public var batteryPercent: Int? = nil      // nil until real value read (never fake 100%)
    public var isCharging: Bool = false
    public var isOTGCharging: Bool = false
    public var temperatureC: Double? = nil
    public var uptimeText: String = "--"
    public var rawUptimeSeconds: String = ""
    public var wanIP: String = "-"
    public var wanNetmask: String = "-"
    public var wanGateway: String = "-"
    public var wanDNS: String = "-"
    public var wanDNS2: String = "-"
    public var wanIPv6: String = "-"
    public var wanIPv6DNS1: String = "-"
    public var wanIPv6DNS2: String = "-"
    public var wanMAC: String = "-"
    public var wanInterfaceName: String = "-"
    public var isBridgeMode: Bool = false
    public var supports6G: Bool = false
    public var wifiWorkStatus: String = "open"
    public var wifiWorkBand: String = ""
    public var wifi5GModeLabel: String = ""
    public var clientCount2G: Int = 0
    public var clientCount5G: Int = 0
    public var clientCount6G: Int = 0
    public var routerHostsCount: Int? = nil
    public var connectedClients: [ConnectedClient] = []
    public var routerDayUsedBytes: UInt64? = nil    // NC03 1天总流量
    public var routerMonthUsedBytes: UInt64? = nil  // NC03 1个月总流量
    public var routerDayUsedDisplay: String? = nil
    public var routerMonthUsedDisplay: String? = nil
    public var lifetimeTotalBytes: UInt64? = nil
    public var lifetimeRxBytes: UInt64? = nil
    public var lifetimeTxBytes: UInt64? = nil

    // Hardware Performance (/action/get_device_state)
    public var cpuUsagePercent: Int? = nil
    public var totalRamBytes: UInt64? = nil
    public var usedRamBytes: UInt64? = nil
    public var processCount: Int? = nil

    // 5G/4G Band Lock & Network Mode
    public var acqOrderOptions: [String] = ["auto", "4g only"]
    public var availableLTEBands: [String] = []
    public var availableNR5GBands: [String] = []
    public var lockedLTEBands: [String] = []
    public var lockedNR5GBands: [String] = []
    public var bandLockTypeRaw: String = "unlock,unlock"

    // Power & Screen
    public var powerSavingMode: String = "normal"
    public var autoSleepSwitch: String = "disable"
    public var autoSleepTimer: String = "0"
    public var lcdTurnOffSeconds: String = "30"
    public var acAutoStartEnabled: Bool = false
    public var fastBootEnabled: Bool = false

    // Wi-Fi Advanced / USB / Bridge / Dialup
    public var wifiTxPowerLevel: String = "20"
    public var wifiTotalSwitchEnabled: Bool = true
    public var wifiApIsolate: String = "non_isolate"
    public var wifiPrivacySwitch: String = "disable"
    public var usbTetheringEnabled: Bool = true
    public var usbSpeedType: String = "3.0"
    public var ipPassthroughLanType: String = "USB/Cradle"
    public var dhcpServerEnabled: Bool = true
    public var dhcpPoolSummary: String = ""
    public var ipv6Enabled: Bool = true
    public var activeProfileIPType: String = "ipv4v6"
    public var mobileDataEnabled: Bool = true
    public var dataRoamingEnabled: Bool = false

    // Live Hardware & Radio Telemetry Probes (v1.5.0)
    public var batteryVoltageMv: Int? = nil
    public var batteryCurrentMa: Int? = nil
    public var batteryCapacityMah: Int? = nil
    public var carrierAggregationActive: Bool = false
    public var simIMSI: String = ""
    public var simSPN: String = ""
    public var wifi5GSubFreq: String = ""
    public var wifiSecurityMode: String = ""
    public var wifiCountry: String = ""
    public var wifiDFSState: String = ""
    public var isCradleConnected: Bool = false

    // Device Hardware Fingerprint & eSIM (Feature 4)
    public var manufacturer: String = ""
    public var hardwareVersion: String = ""
    public var modemVersion: String = ""
    public var apVersion: String = ""
    public var deviceIMEI: String = ""
    public var deviceSN: String = ""
    public var deviceMAC: String = ""
    public var simMSISDN: String = ""
    public var esimEID: String = ""
    public var esimDefaultIndex: String = ""
    public var esimProfiles: [ESIMProfileEntry] = []

    public var rawMGDBPreview: [String: String] = [:]
    public var diagnosticStatus: String = "等待首次轮询..."

    public var localizedDiagnosticStatus: String {
        diagnosticStatus == "等待首次轮询..." ? L10n.t("等待首次轮询...", "Waiting for initial poll...") : diagnosticStatus
    }

    public var localizedSimSlotBadge: String {
        if simSlotBadge == "实体 SIM" {
            return L10n.t("实体 SIM", "Physical SIM")
        }
        return simSlotBadge
    }

    public var localizedComModeBadge: String {
        if comModeBadge == "ST 标准" {
            return L10n.t("ST 标准", "ST Standard")
        } else if comModeBadge == "PA 广域" || comModeBadge == "PA 增强" {
            return L10n.t("PA 增强", "PA Boost")
        }
        return comModeBadge
    }

    public var localizedUptimeText: String {
        if !rawUptimeSeconds.isEmpty {
            return ByteFormatter.formatUptime(rawUptimeSeconds)
        }
        return ByteFormatter.formatUptime(uptimeText)
    }

    public var localizedOperatorName: String {
        guard L10n.isEnglish else { return operatorName }
        switch operatorName.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "中国移动": return "China Mobile"
        case "中国联通": return "China Unicom"
        case "中国电信": return "China Telecom"
        case "中国广电": return "China Broadnet"
        default:         return operatorName
        }
    }

    public var isChineseCarrierSIM: Bool {
        if simICCID.hasPrefix("8986") { return true }
        let upper = operatorName.uppercased()
        let markers = ["中国移动", "中国联通", "中国电信", "中国广电", "CMCC", "CUCC", "CTCC", "CBN"]
        return markers.contains { upper.contains($0) }
    }

    public var cellularModeTag: String {
        if networkTypeBadge.contains("5G") {
            let sub = subSysmode.lowercased()
            if sub.contains("lte") || sub.contains("4g") {
                return "5G NSA"
            } else if !sub.isEmpty {
                return "5G SA"
            }
        }
        return networkTypeBadge
    }

    public var headerBandOrModeBadge: String {
        band ?? cellularModeTag
    }

    public var batteryVoltageText: String? {
        guard let mv = batteryVoltageMv, mv > 0 else { return nil }
        return String(format: "%.2fV", Double(mv) / 1000.0)
    }

    public var wifi5GSubFreqDisplay: String {
        let lower = wifi5GSubFreq.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch lower {
        case "w5_23": return "W52/W53"
        case "w52":   return "W52"
        case "w58":   return "W58"
        case "":      return ""
        default:      return lower.uppercased()
        }
    }

    public var ramUsageRatio: Double {
        guard let used = usedRamBytes, let total = totalRamBytes, total > 0 else { return 0 }
        return min(1.0, max(0.0, Double(used) / Double(total)))
    }

    public var ramUsageText: String {
        guard let used = usedRamBytes, let total = totalRamBytes, total > 0 else { return "--" }
        let usedMB = Int((Double(used) / (1024.0 * 1024.0)).rounded())
        let totalMB = Int((Double(total) / (1024.0 * 1024.0)).rounded())
        return "\(usedMB)/\(totalMB)M"
    }

    public var shouldShowSTPA: Bool {
        !isChineseCarrierSIM && uqState.lowercased() == "yes"
    }

    private var effectiveWifiBand: String {
        let band = wifiWorkBand.lowercased()
        if !supports6G && (band == "6g" || band == "2_6_g") {
            return "2.4g"
        }
        return band
    }

    public var is24GEnabled: Bool {
        guard wifiWorkStatus.lowercased() == "open" else { return false }
        let eff = effectiveWifiBand
        return eff == "2.4g" || eff == "2_5_g" || eff == "2_6_g"
    }

    public var is5GEnabled: Bool {
        guard wifiWorkStatus.lowercased() == "open" else { return false }
        let eff = effectiveWifiBand
        return eff == "5g" || eff == "2_5_g"
    }

    public var is6GEnabled: Bool {
        guard wifiWorkStatus.lowercased() == "open" && supports6G else { return false }
        let eff = effectiveWifiBand
        return eff == "6g" || eff == "2_6_g"
    }

    public var activeWifiBandSummary: String {
        if wifiWorkStatus.lowercased() == "close" {
            return L10n.t("已关闭", "Off")
        }
        let unitSuffix = L10n.t("台", " dev")
        let enabledCount = (is24GEnabled ? 1 : 0) + (is5GEnabled ? 1 : 0) + (is6GEnabled ? 1 : 0)
        if enabledCount <= 1 {
            if is5GEnabled {
                return wifi5GModeLabel.isEmpty ? "5GHz · \(clientCount5G)\(unitSuffix)" : "5GHz · \(wifi5GModeLabel)"
            }
            if is6GEnabled {
                return "6GHz · \(clientCount6G)\(unitSuffix)"
            }
            if is24GEnabled {
                return "2.4GHz · \(clientCount2G)\(unitSuffix)"
            }
        }
        var parts: [String] = []
        if is24GEnabled { parts.append("2.4G: \(clientCount2G)") }
        if is5GEnabled { parts.append("5G: \(clientCount5G)") }
        if is6GEnabled { parts.append("6G: \(clientCount6G)") }
        return parts.isEmpty ? "5GHz · \(clientCount5G)\(unitSuffix)" : parts.joined(separator: "  ")
    }

    public var totalClientCount: Int {
        if !connectedClients.isEmpty { return connectedClients.count }
        if let hostsCount = routerHostsCount { return hostsCount }
        return isConnectedToNC03 ? 1 : 0
    }

    public var isCGNAT: Bool {
        if wanIP.hasPrefix("10.") || wanIP.hasPrefix("172.") || wanIP.hasPrefix("192.168.") {
            return true
        }
        let parts = wanIP.split(separator: ".").compactMap { Int($0) }
        if parts.count == 4, parts[0] == 100, (64...127).contains(parts[1]) {
            return true
        }
        return false
    }
}

public struct PublicIPInfo: Codable, Sendable {
    public var ip: String = "探测中..."
    public var countryCode: String = ""
    public var city: String = ""
    public var isp: String = ""
    public var asn: String = ""

    public var displayIP: String {
        ip == "探测中..." ? L10n.t("探测中...", "Probing...") : ip
    }

    public var flagEmoji: String {
        guard countryCode.count == 2 else { return "🌐" }
        let base: UInt32 = 127397
        var s = ""
        for v in countryCode.uppercased().unicodeScalars {
            if let scalar = UnicodeScalar(base + v.value) {
                s.unicodeScalars.append(scalar)
            }
        }
        return s.isEmpty ? "🌐" : s
    }

    public var locationSummary: String {
        let parts = [city, isp].filter { !$0.isEmpty }
        return parts.isEmpty ? asn : parts.joined(separator: " · ")
    }
}

public struct DayThroughputRecord: Codable, Identifiable, Sendable {
    public var id: String { dateKey }
    public var dateKey: String // yyyy-MM-dd
    public var macRxBytes: UInt64
    public var macTxBytes: UInt64
    public var routerDeltaBytes: UInt64
    public var peakDownloadBps: Double
    public var isFuture: Bool = false

    public var effectiveTotalBytes: UInt64 {
        if isFuture { return 0 }
        return max(macRxBytes + macTxBytes, routerDeltaBytes)
    }
}

public enum ByteFormatter {
    public static func speedString(_ bytesPerSec: Double, compact: Bool = false) -> String {
        if bytesPerSec < 1024 {
            return compact ? "0.0 KB/s" : "0 KB/s"
        } else if bytesPerSec < 1024 * 1024 {
            return String(format: "%5.1f KB/s", bytesPerSec / 1024.0)
        } else {
            return String(format: "%5.1f MB/s", bytesPerSec / (1024.0 * 1024.0))
        }
    }

    public static func ultraShortSpeed(_ bytesPerSec: Double) -> String {
        if bytesPerSec < 1024 {
            return "0K"
        } else if bytesPerSec < 1024 * 1024 {
            let kb = bytesPerSec / 1024.0
            return kb >= 100 ? String(format: "%.0fK", kb) : String(format: "%.1fK", kb)
        } else {
            let mb = bytesPerSec / (1024.0 * 1024.0)
            return mb >= 100 ? String(format: "%.0fM", mb) : String(format: "%.1fM", mb)
        }
    }

    public static func mbpsString(_ bytesPerSec: Double) -> String {
        let mbps = (bytesPerSec * 8.0) / 1_000_000.0
        return String(format: "%.0f Mbps", mbps)
    }

    /// Strictly returns "0 MB" for 0 bytes (fixes hover showing 0.1 MB on zero/future days)
    public static func volumeString(_ bytes: UInt64) -> String {
        if bytes == 0 { return "0 MB" }
        let b = Double(bytes)
        let kb = 1024.0
        let mb = kb * 1024.0
        let gb = mb * 1024.0
        let tb = gb * 1024.0
        if b >= tb {
            return String(format: "%.2f TB", b / tb)
        } else if b >= gb {
            return String(format: "%.2f GB", b / gb)
        } else if b >= mb {
            return String(format: "%.1f MB", b / mb)
        } else {
            return String(format: "%.0f KB", max(1.0, b / kb))
        }
    }

    public static func formatUptime(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "0", trimmed != "-" else { return "--" }
        if let secs = Int(trimmed), secs > 0 {
            let days = secs / 86400
            let hours = (secs % 86400) / 3600
            let mins = (secs % 3600) / 60
            if L10n.isEnglish {
                if days > 0 {
                    return "\(days)d \(hours)h \(mins)m"
                } else if hours > 0 {
                    return "\(hours)h \(mins)m"
                } else {
                    return "\(max(1, mins))m"
                }
            }
            if days > 0 {
                return "\(days)天 \(hours)小时\(mins)分"
            } else if hours > 0 {
                return "\(hours)小时 \(mins)分钟"
            } else {
                return "\(max(1, mins))分钟"
            }
        }
        return trimmed
    }

    public static func maskedIP(_ ip: String) -> String {
        let parts = ip.split(separator: ".")
        if parts.count == 4 {
            return "\(parts[0]).\(parts[1]).***.***"
        }
        if ip.contains(":") {
            let v6 = ip.split(separator: ":")
            if v6.count >= 2 {
                return "\(v6[0]):\(v6[1]):****:****"
            }
        }
        return "***.***.***.***"
    }

    public static func maskedICCID(_ iccid: String) -> String {
        let trimmed = iccid.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 10 else {
            return trimmed.isEmpty ? "-" : trimmed
        }
        return "\(trimmed.prefix(6))••••••\(trimmed.suffix(4))"
    }

    public static func formatDurationHMS(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        return String(format: "%02d:%02d:%02d", h, m, sec)
    }
}
