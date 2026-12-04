import SwiftUI
import AppKit

@MainActor
public enum PreviewShowcaseRenderer {
    public static func renderAll(to outputDir: String) throws {
        GlisseRenderMode.isSnapshotExport = true
        defer { GlisseRenderMode.isSnapshotExport = false }

        let dirURL = URL(fileURLWithPath: outputDir, isDirectory: true)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let vm = buildShowcaseViewModel()

        for (prefix, lang) in [("zh", AppLanguage.zhHans), ("en", AppLanguage.en)] {
            vm.appLanguage = lang
            L10n.current = lang

            try renderView(
                PopoverDashboardView(vm: vm, isStandaloneWindow: true),
                to: dirURL.appendingPathComponent("\(prefix)_dashboard.png")
            )
            try renderView(
                ControlCenterSheet(vm: vm, initialTab: .radio, isPreviewMode: true),
                to: dirURL.appendingPathComponent("\(prefix)_control_radio.png")
            )
            try renderView(
                ControlCenterSheet(vm: vm, initialTab: .power, isPreviewMode: true),
                to: dirURL.appendingPathComponent("\(prefix)_control_power.png")
            )
            try renderView(
                ControlCenterSheet(vm: vm, initialTab: .link, isPreviewMode: true),
                to: dirURL.appendingPathComponent("\(prefix)_control_link.png")
            )
            try renderView(
                ControlCenterSheet(vm: vm, initialTab: .system, isPreviewMode: true),
                to: dirURL.appendingPathComponent("\(prefix)_control_system.png")
            )
            try renderView(
                SettingsSheetView(vm: vm, isPreviewMode: true),
                to: dirURL.appendingPathComponent("\(prefix)_settings.png")
            )
        }
    }

    private static func renderView<V: View>(_ content: V, to url: URL) throws {
        let framed = studioFramed(content)
        let renderer = ImageRenderer(content: framed)
        renderer.scale = 2.0
        guard let cgImage = renderer.cgImage else {
            throw NSError(
                domain: "PreviewShowcaseRenderer",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to render CGImage for \(url.lastPathComponent)"]
            )
        }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            throw NSError(
                domain: "PreviewShowcaseRenderer",
                code: -2,
                userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG for \(url.lastPathComponent)"]
            )
        }
        try pngData.write(to: url, options: .atomic)
        print("Rendered: \(url.path) (\(cgImage.width)x\(cgImage.height))")
    }

    private static func studioFramed<V: View>(_ content: V) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.035, green: 0.055, blue: 0.102), // #090E1A
                    Color(red: 0.059, green: 0.102, blue: 0.176)  // #0F1A2D
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [GlissePalette.cyan.opacity(0.14), Color.clear],
                center: UnitPoint(x: 0.14, y: 0.12),
                startRadius: 0,
                endRadius: 360
            )

            RadialGradient(
                colors: [GlissePalette.indigo.opacity(0.14), Color.clear],
                center: UnitPoint(x: 0.88, y: 0.88),
                startRadius: 0,
                endRadius: 360
            )

            content
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(Color.white.opacity(0.22), lineWidth: 0.85)
                )
                .shadow(color: Color.black.opacity(0.55), radius: 22, y: 12)
                .padding(32)
        }
        .fixedSize()
        .environment(\.colorScheme, .dark)
    }

    private static func buildShowcaseViewModel() -> DashboardViewModel {
        let vm = DashboardViewModel(startLoops: false)
        vm.isPreviewInstance = true
        vm.densityMode = .full
        vm.hideDockIcon = false
        vm.isDemoBoostMode = false
        vm.toastMessage = nil

        var snap = NC03Snapshot()
        snap.isConnectedToNC03 = true
        snap.isLoggedIn = true
        snap.productName = "NC03"
        snap.softwareVersion = "NC03_8.00.46"
        snap.manufacturer = "MeiG"
        snap.hardwareVersion = "V1.0"
        snap.modemVersion = "SDX65-NR"
        snap.apVersion = "AP_8.00.46"
        snap.operatorName = "中国移动"
        snap.networkTypeBadge = "5G"
        snap.subSysmode = "nr5g"
        snap.simSlotBadge = "实体 SIM"
        snap.comModeBadge = "ST 标准"
        snap.signalLevel = 4
        snap.rsrp = -86
        snap.rsrq = -9.5
        snap.sinr = 16.2
        snap.band = "n41"
        snap.carrierAggregationActive = true

        snap.batteryPercent = 76
        snap.batterySafeChargeEnabled = true
        snap.isCharging = true
        snap.isOTGCharging = false
        snap.temperatureC = 31
        snap.batteryVoltageMv = 3990
        snap.batteryCapacityMah = 4700
        snap.rawUptimeSeconds = "21840"
        snap.uptimeText = "21840"

        snap.wanInterfaceName = "rmnet_data0"
        snap.wanIP = "10.128.42.19"
        snap.wanNetmask = "255.255.255.252"
        snap.wanGateway = "10.128.42.1"
        snap.wanDNS = "223.5.5.5"
        snap.wanDNS2 = "119.29.29.29"
        snap.wanIPv6 = "2409:8929:3a10::1"
        snap.wanIPv6DNS1 = "2400:3200::1"
        snap.wanIPv6DNS2 = "240C::6666"
        snap.wanMAC = "AA:BB:CC:11:22:33"

        snap.deviceIMEI = "860123456789012"
        snap.deviceSN = "NC03202600008888"
        snap.deviceMAC = "AA:BB:CC:44:55:66"
        snap.simICCID = "89860081092026001234"
        snap.simIMSI = "460001234567890"
        snap.simSPN = "CMCC"

        snap.wifiWorkStatus = "open"
        snap.wifiWorkBand = "5g"
        snap.wifi5GModeLabel = "802.11be"
        snap.wifi5GSubFreq = "w5_23"
        snap.wifiSecurityMode = "wpa2_wpa3"
        snap.wifiCountry = "cn"
        snap.wifiDFSState = "NO_RADAR_DETECTED"
        snap.clientCount5G = 2
        snap.routerHostsCount = 2
        snap.connectedClients = [
            ConnectedClient(hostname: "MacBook Pro", ip: "192.168.0.25", mac: "AA:BB:CC:10:01:25", band: "USB-C"),
            ConnectedClient(hostname: "iPhone 16 Pro", ip: "192.168.0.108", mac: "AA:BB:CC:10:02:08", band: "5GHz")
        ]

        snap.routerDayUsedBytes = 3_680_000_000
        snap.routerMonthUsedBytes = 98_420_000_000
        snap.lifetimeTotalBytes = 562_800_000_000
        snap.lifetimeRxBytes = 444_612_000_000
        snap.lifetimeTxBytes = 118_188_000_000

        snap.cpuUsagePercent = 18
        snap.totalRamBytes = 632 * 1024 * 1024
        snap.usedRamBytes = 476 * 1024 * 1024
        snap.processCount = 748

        snap.nr5gConfigMode = "sa"
        snap.acqOrder = "5g only"
        snap.availableNR5GBands = ["N1", "N2", "N3", "N5", "N7", "N8", "N12", "N20", "N28", "N38", "N41", "N77", "N78", "N79"]
        snap.availableLTEBands = ["B1", "B2", "B3", "B5", "B7", "B8", "B12", "B17", "B18", "B19", "B20", "B26", "B28", "B38", "B41", "B42"]
        snap.lockedNR5GBands = ["N41"]
        snap.lockedLTEBands = []

        snap.powerSavingMode = "normal"
        snap.autoSleepTimer = "0"
        snap.lcdTurnOffSeconds = "30"
        snap.acAutoStartEnabled = true
        snap.fastBootEnabled = true
        snap.wifiTxPowerLevel = "20"
        snap.wifiApIsolate = "non_isolate"
        snap.wifiPrivacySwitch = "disable"
        snap.usbTetheringEnabled = true
        snap.usbSpeedType = "3.0"
        snap.isBridgeMode = false
        snap.ipPassthroughLanType = "USB/Cradle"
        snap.mobileDataEnabled = true
        snap.dataRoamingEnabled = false

        vm.snapshot = snap
        vm.linkMedium = .usbDirect
        vm.localIP = "192.168.0.25"
        vm.lanLatencyMs = 2.4
        vm.wanLatencyMs = 14.8
        vm.publicIP = PublicIPInfo(
            ip: "203.0.113.42",
            countryCode: "HK",
            city: "Hong Kong",
            isp: "Cloudflare Edge",
            asn: "AS13335"
        )

        vm.currentDownloadBps = 42.6 * 1024 * 1024
        vm.currentUploadBps = 9.4 * 1024 * 1024
        vm.peakDownloadBps = 54.25 * 1024 * 1024 // 434 Mbps
        vm.todayMacBytes = 1_940_000_000
        vm.monthMacBytes = 41_200_000_000
        vm.monthLedgerTotalBytes = 98_420_000_000

        // Smooth organic dual waveform across 60 seconds
        let now = Date()
        vm.speedHistory = (0..<60).map { idx in
            let t = Double(idx)
            let wave1 = sin(t * 0.22) * 0.35 + cos(t * 0.11) * 0.25 + 0.55
            let wave2 = sin(t * 0.31 + 0.8) * 0.18 + 0.25
            let ramp = idx > 42 ? 1.0 + Double(idx - 42) * 0.045 : 0.72
            let downMB = max(1.8, (14.5 + wave1 * 21.0) * ramp)
            let upMB = max(0.8, (3.2 + wave2 * 6.5) * (idx > 42 ? 1.12 : 0.85))
            return SpeedSample(
                timestamp: now.addingTimeInterval(Double(idx - 60)),
                downloadBps: downMB * 1024.0 * 1024.0,
                uploadBps: upMB * 1024.0 * 1024.0
            )
        }

        // Realistic 31-day monthly heatmap (days 1..18 populated, 19..31 future)
        let dailyGBs: [Double] = [
            2.1, 4.8, 3.2, 6.5, 1.4, 8.9, 5.1, 2.7, 7.4, 4.3, 9.6,
            6.1, 3.8, 10.4, 5.9, 2.5, 11.2, 3.68
        ]
        vm.monthGrid = (1...31).map { day in
            let dateKey = String(format: "2026-12-%02d", day)
            if day <= dailyGBs.count {
                let bytes = UInt64(dailyGBs[day - 1] * 1_000_000_000.0)
                return DayThroughputRecord(
                    dateKey: dateKey,
                    macRxBytes: UInt64(Double(bytes) * 0.78),
                    macTxBytes: UInt64(Double(bytes) * 0.22),
                    routerDeltaBytes: bytes,
                    peakDownloadBps: 45_000_000,
                    isFuture: false
                )
            } else {
                return DayThroughputRecord(
                    dateKey: dateKey,
                    macRxBytes: 0,
                    macTxBytes: 0,
                    routerDeltaBytes: 0,
                    peakDownloadBps: 0,
                    isFuture: true
                )
            }
        }

        vm.bandScanResults = [
            BandScanResult(band: "N41", is5G: true, isCovered: true, rsrp: -86, rsrq: -9.5, sinr: 16.2, signalLevel: 4, sysmode: "nr5g", score: -61.7),
            BandScanResult(band: "N28", is5G: true, isCovered: true, rsrp: -94, rsrq: -11.0, sinr: 11.4, signalLevel: 3, sysmode: "nr5g", score: -76.9),
            BandScanResult(band: "N79", is5G: true, isCovered: true, rsrp: -103, rsrq: -13.0, sinr: 5.8, signalLevel: 2, sysmode: "nr5g", score: -94.3)
        ]

        return vm
    }
}
