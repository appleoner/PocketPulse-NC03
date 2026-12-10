import SwiftUI
import Charts
import AppKit

public struct FrostedVisualEffectView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material = .popover
    public var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    public init(material: NSVisualEffectView.Material = .popover, blendingMode: NSVisualEffectView.BlendingMode = .behindWindow) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blendingMode
        v.state = .active
        return v
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

extension View {
    func bentoGlassCard(cornerRadius: CGFloat = 16) -> some View {
        self.glisseCard(cornerRadius: cornerRadius, padding: 12)
    }
}

public struct PopoverDashboardView: View {
    @ObservedObject var vm: DashboardViewModel
    public var isStandaloneWindow: Bool = false

    @State private var maskIPs: Bool = true
    @State private var showSettings: Bool = false
    @State private var showControlCenter: Bool = false
    @State private var controlCenterTab: ControlCenterTab = .radio
    @State private var showInspector: Bool = false
    @State private var showClientsSheet: Bool = false
    @State private var passwordInput: String = ""
    @State private var inspectorSearch: String = ""
    @State private var hoveredDay: DayThroughputRecord? = nil

    public init(vm: DashboardViewModel, isStandaloneWindow: Bool = false) {
        self.vm = vm
        self.isStandaloneWindow = isStandaloneWindow
    }

    public var body: some View {
        ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            GlisseContainer(spacing: 10) {
                VStack(spacing: 10) {
                    headerZone
                    speedHeroZone
                    unlimitedArenaZone
                    dualTelemetryGridZone
                    hardwareTelemetryBarZone
                    quickActionDockZone
                }
                .padding(13)
            }
        }
        .frame(width: 382)
        .sheet(isPresented: $showControlCenter) {
            ControlCenterSheet(vm: vm, initialTab: controlCenterTab)
                .clampSheetToScreen()
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView(vm: vm)
                .clampSheetToScreen()
        }
        .sheet(isPresented: $showInspector) {
            mgdbInspectorSheet
                .clampSheetToScreen()
        }
        .sheet(isPresented: $showClientsSheet) {
            clientsSheet
                .clampSheetToScreen()
        }
    }

    // MARK: - Zone 1: Header Bar
    private var headerZone: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 5) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.snapshot.isConnectedToNC03 ? (vm.snapshot.isLoggedIn ? Color.green : Color.orange) : Color.secondary)
                        .frame(width: 7.5, height: 7.5)
                    Text(vm.snapshot.productName)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 4)

                HStack(spacing: 5) {
                    if vm.snapshot.isConnectedToNC03 {
                        Text(vm.snapshot.cellularModeTag)
                            .font(.system(size: 9.2, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 3)
                            .foregroundStyle(GlissePalette.fill)
                            .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.fill)

                        if let band = vm.snapshot.band {
                            Button {
                                controlCenterTab = .radio
                                showControlCenter = true
                            } label: {
                                Text(band)
                                    .font(.system(size: 9.2, weight: .semibold, design: .monospaced))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 3)
                                    .foregroundStyle(GlissePalette.cyan)
                                    .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.cyan)
                            }
                            .buttonStyle(GlissePressButtonStyle())
                            .help(vm.t("当前频段 \(band)，点击调整 5G/4G 锁频", "Current band \(band); click to adjust 5G/4G band lock"))
                        }
                    } else {
                        Text(vm.t("未连 NC03", "Offline"))
                            .font(.system(size: 9.2, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 3)
                            .foregroundStyle(.orange)
                            .glisseInteractiveSurface(in: Capsule(), tint: .orange)
                    }

                    HStack(spacing: 3) {
                        let batIcon = vm.snapshot.isCharging
                            ? "battery.100.bolt"
                            : (vm.snapshot.isOTGCharging ? "bolt.horizontal.fill" : "battery.75")
                        let batTint: Color = vm.snapshot.isCharging
                            ? GlissePalette.onGreen
                            : (vm.snapshot.isOTGCharging ? .orange : GlissePalette.cyan)
                        Image(systemName: batIcon)
                            .font(.system(size: 10.5))
                            .foregroundStyle(batTint)
                        Text(vm.snapshot.batteryPercent.map { "\($0)%" } ?? "--%")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        if vm.snapshot.batterySafeChargeEnabled {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 9.5))
                                .foregroundStyle(GlissePalette.onGreen)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .glisseInteractiveSurface(in: Capsule())
                    .help(
                        vm.snapshot.isOTGCharging
                        ? vm.t("正在反向供电 (OTG Charging)", "Reverse charging active (OTG)")
                        : (vm.snapshot.batterySafeChargeEnabled
                           ? vm.t("电池寿命保护模式已开启（防止长期插电鼓包）", "Battery safe-charge active")
                           : vm.t("电池电量", "Battery Level"))
                    )

                    Button {
                        if let url = URL(string: "http://192.168.0.1/html/settings.html#status") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .help(vm.t("在浏览器打开 192.168.0.1 管理后台", "Open 192.168.0.1 WebUI in browser"))
                }
            }

            HStack(alignment: .center, spacing: 5) {
                HStack(spacing: 5) {
                    badgePill(vm.snapshot.localizedSimSlotBadge, tint: .cyan)
                    badgePill(vm.snapshot.networkTypeBadge, tint: .blue)
                    badgePill(vm.linkMedium.displayTitle, tint: .indigo)
                    if vm.isDemoBoostMode {
                        badgePill("DEMO", tint: .purple)
                    }
                }

                Spacer(minLength: 4)

                if vm.snapshot.isConnectedToNC03 {
                    let opName = vm.snapshot.localizedOperatorName
                    let opText = opName == "-" ? vm.snapshot.networkTypeBadge : opName
                    Text(vm.t("连接时长 \(vm.snapshot.localizedUptimeText) · \(opText)", "Up \(vm.snapshot.localizedUptimeText) · \(opText)"))
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                } else {
                    Text(vm.t("当前网络 \(vm.localIP) · 请切回 NC03", "Current Net \(vm.localIP) · Switch to NC03"))
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.orange.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
        }
    }

    // MARK: - Zone 2: Live Dual-Waveform Speed Hero
    private var speedHeroZone: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(vm.snapshot.isConnectedToNC03 ? vm.t("↓ 整机下行", "↓ Router Down") : vm.t("↓ 实时下行", "↓ Download"))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Text("Peak \(ByteFormatter.mbpsString(vm.peakDownloadBps))")
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.cyan.opacity(0.16), in: Capsule())
                            .foregroundStyle(.cyan)
                    }
                    Text(ByteFormatter.speedString(vm.currentDownloadBps))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(vm.snapshot.isConnectedToNC03 ? vm.t("↑ 整机上行", "↑ Router Up") : vm.t("↑ 实时上行", "↑ Upload"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Text(ByteFormatter.speedString(vm.currentUploadBps))
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .foregroundStyle(.primary.opacity(0.88))
                        .contentTransition(.numericText())
                }
            }

            Chart {
                ForEach(Array(vm.speedHistory.enumerated()), id: \.offset) { idx, item in
                    AreaMark(
                        x: .value("Sec", idx),
                        y: .value("Down", item.downloadBps / (1024.0 * 1024.0))
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.cyan.opacity(0.42), Color.cyan.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Sec", idx),
                        y: .value("Down", item.downloadBps / (1024.0 * 1024.0)),
                        series: .value("Type", "Download")
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 1.8))
                    .foregroundStyle(Color.cyan)

                    LineMark(
                        x: .value("Sec", idx),
                        y: .value("Up", item.uploadBps / (1024.0 * 1024.0)),
                        series: .value("Type", "Upload")
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 1.3, dash: [3, 2]))
                    .foregroundStyle(Color.indigo)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.4, dash: [2, 3]))
                        .foregroundStyle(Color.primary.opacity(0.12))
                    AxisValueLabel {
                        if let mb = val.as(Double.self) {
                            Text(String(format: "%.1fM", mb))
                                .font(.system(size: 8.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 86)
        }
        .bentoGlassCard()
    }

    // MARK: - Zone 3: 1-Day & 1-Month Router Traffic + Future-Safe Heatmap
    private var unlimitedArenaZone: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(vm.t("流量统计", "Data Usage"), systemImage: "infinity.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .lineLimit(1)
                Spacer()
                if let hovered = hoveredDay {
                    if hovered.isFuture {
                        Text("\(hovered.dateKey.suffix(5)): \(vm.t("未到日期", "Upcoming"))")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text("\(hovered.dateKey.suffix(5)): \(ByteFormatter.volumeString(hovered.effectiveTotalBytes))")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.cyan)
                            .lineLimit(1)
                    }
                } else {
                    Text(vm.t("当月日度热力晶格", "Monthly Heatmap"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 8) {
                metricBox(
                    title: vm.t("1天用量 (今日)", "Today"),
                    value: ByteFormatter.volumeString(vm.effectiveDayBytes),
                    sub: vm.snapshot.routerDayUsedBytes != nil ? vm.t("NC03 整机统计", "Router Total") : vm.t("本机实时累计", "Mac Live Total")
                )
                metricBox(
                    title: vm.t("1个月总流量", "This Month"),
                    value: ByteFormatter.volumeString(vm.effectiveMonthBytes),
                    sub: vm.snapshot.routerMonthUsedBytes != nil ? vm.t("NC03 当月总计", "Router Monthly") : vm.t("当月累计账本", "Monthly Ledger")
                )
                metricBox(
                    title: vm.t("本机实测吞吐", "This Mac"),
                    value: ByteFormatter.volumeString(vm.monthMacBytes),
                    sub: vm.t("Mac 网卡直采", "Local NIC")
                )
            }

            let maxDay = max(vm.monthGrid.map { Double($0.effectiveTotalBytes) }.max() ?? 1.0, 100 * 1024 * 1024.0)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 11), spacing: 4) {
                ForEach(vm.monthGrid) { day in
                    let ratio = min(1.0, Double(day.effectiveTotalBytes) / maxDay)
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(
                            day.isFuture
                            ? Color.primary.opacity(0.025)
                            : (day.effectiveTotalBytes == 0
                               ? Color.primary.opacity(0.08)
                               : Color.cyan.opacity(0.26 + 0.70 * ratio))
                        )
                        .frame(height: 11)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                .strokeBorder(
                                    day.isFuture
                                    ? Color.primary.opacity(0.06)
                                    : Color.white.opacity(day.effectiveTotalBytes > 0 ? 0.28 : 0.07),
                                    lineWidth: 0.45
                                )
                        )
                        .onHover { inside in
                            hoveredDay = inside ? day : nil
                        }
                }
            }

            if let total = vm.snapshot.lifetimeTotalBytes, total > 0 {
                let rx = vm.snapshot.lifetimeRxBytes ?? 0
                let tx = vm.snapshot.lifetimeTxBytes ?? 0
                let denom = max(1.0, Double(rx + tx))
                let rxRatio = Double(rx) / denom
                let rxPct = Int((rxRatio * 100.0).rounded())
                let txPct = max(0, 100 - rxPct)

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("\(vm.t("生涯总吞吐", "Lifetime Traffic")) \(ByteFormatter.volumeString(total))")
                            .font(.system(size: 9.2, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text("↓ \(rxPct)% / ↑ \(txPct)%")
                            .font(.system(size: 9, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        let rxW = max(5, w * CGFloat(rxRatio))
                        HStack(spacing: 2) {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [GlissePalette.cyan, GlissePalette.fill],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: min(w, rxW))
                                .shadow(color: GlissePalette.cyan.opacity(0.35), radius: 3)
                            Capsule()
                                .fill(GlissePalette.indigo.opacity(0.88))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 5)
                }
                .padding(.top, 2)
            }

            if vm.fupSuspected {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                        .font(.system(size: 11))
                    Text(vm.t("信号良好但持续满载速率受限，疑似触发运营商时段 QoS 软限流", "Strong signal but sustained low throughput; carrier FUP throttling suspected"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.orange)
                }
                .padding(.top, 2)
            }
        }
        .bentoGlassCard()
    }

    // MARK: - Zone 4: Dual Bento Grid (IP/Ping + RF/Clients, No Unsupported SMS Row)
    private var dualTelemetryGridZone: some View {
        HStack(alignment: .top, spacing: 9) {
            // Left Card: Dual-Hop Ping + 3-Tier IP
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label(vm.t("双跳延迟 & IP", "Latency & IP"), systemImage: "point.3.connected.trianglepath.dotted")
                        .font(.system(size: 10.5, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        maskIPs.toggle()
                    } label: {
                        Image(systemName: maskIPs ? "eye.slash" : "eye")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help(vm.t("切换敏感 IP 隐私打码", "Toggle sensitive IP masking"))
                }

                pingRow(label: vm.t("内网网关", "Gateway LAN"), valueMs: vm.lanLatencyMs, thresholdGood: 8, thresholdWarn: 25)
                pingRow(label: vm.t("5G 基站公网", "5G WAN Hop"), valueMs: vm.wanLatencyMs, thresholdGood: 45, thresholdWarn: 95)

                Divider().opacity(0.4)

                ipCopyRow(title: vm.t("本机 LAN", "Local LAN"), raw: vm.localIP, mask: false)
                ipCopyRow(
                    title: vm.snapshot.isCGNAT ? vm.t("WAN (内网)", "CGNAT WAN") : "WAN IP",
                    raw: vm.snapshot.wanIP,
                    mask: maskIPs
                )
                ipCopyRow(
                    title: "\(vm.publicIP.flagEmoji) \(vm.t("公网出口", "Public Exit"))",
                    raw: vm.publicIP.displayIP,
                    mask: maskIPs
                )
                if !vm.publicIP.locationSummary.isEmpty {
                    Text(vm.publicIP.locationSummary)
                        .font(.system(size: 8.8))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bentoGlassCard()

            // Right Card: RF Signal (Bottom-Aligned Blue Bars!) & Connected Clients & IPv6
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label(vm.t("射频终端", "Radio"), systemImage: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer()
                    if vm.snapshot.shouldShowSTPA {
                        Text("\(vm.snapshot.localizedComModeBadge)")
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.mint.opacity(0.16), in: Capsule())
                            .foregroundStyle(.mint)
                    } else if let sinr = vm.snapshot.sinr {
                        let sinrColor: Color = sinr >= 13 ? .green : (sinr >= 5 ? .cyan : (sinr >= 0 ? .orange : .red))
                        Text(String(format: "SINR %.1f dB", sinr))
                            .font(.system(size: 8.8, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(sinrColor.opacity(0.16), in: Capsule())
                            .foregroundStyle(sinrColor)
                    } else {
                        Text(vm.snapshot.networkTypeBadge)
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.blue.opacity(0.16), in: Capsule())
                            .foregroundStyle(.blue)
                    }
                }

                HStack(alignment: .center) {
                    Text(vm.t("信号强度", "Signal"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    // FIXED: alignment: .bottom ensures ascending left-to-right stairs (▂▄▆█), identical to status bar
                    let activeCount = vm.snapshot.isConnectedToNC03 ? max(0, min(4, vm.snapshot.signalLevel)) : 0
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(0..<4, id: \.self) { idx in
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(idx < activeCount
                                      ? Color(red: 0.14, green: 0.70, blue: 1.0)
                                      : Color.blue.opacity(0.18))
                                .frame(width: 4.2, height: CGFloat(4.5 + Double(idx) * 2.5))
                        }
                    }
                    .frame(height: 13, alignment: .bottom)
                }

                if let band = vm.snapshot.band {
                    let rfDetail = vm.snapshot.rsrp.map { "\(band) · \($0) dBm" } ?? band
                    kvRow(vm.t("驻留频段", "Locked Band"), rfDetail)
                } else if let rsrp = vm.snapshot.rsrp {
                    let rsrpText = vm.snapshot.rsrq.map { "\(rsrp)dBm / \(String(format: "%.0f", $0))dB" } ?? "\(rsrp) dBm"
                    kvRow("RSRP/Q", rsrpText)
                } else {
                    let opName = vm.snapshot.localizedOperatorName
                    let op = opName == "-" ? vm.snapshot.networkTypeBadge : "\(opName) \(vm.snapshot.networkTypeBadge)"
                    kvRow(vm.t("运营商制式", "Carrier"), op)
                }

                kvRow(vm.t("Wi-Fi 频段", "Wi-Fi Band"), vm.snapshot.activeWifiBandSummary)

                Divider().opacity(0.4)

                Button {
                    showClientsSheet = true
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(vm.t("在线终端设备", "Connected Devices"))
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text(vm.t("\(vm.effectiveClientCount) / 64 台接入", "\(vm.effectiveClientCount) / 64 Online"))
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)

                ipCopyRow(
                    title: "WAN IPv6",
                    raw: vm.snapshot.wanIPv6,
                    mask: maskIPs
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bentoGlassCard()
        }
    }

    // MARK: - Compact Hardware Telemetry Bar
    private var hardwareTelemetryBarZone: some View {
        HStack(spacing: 8) {
            Image(systemName: "cpu")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(GlissePalette.cyan)
            let cpuStr = vm.snapshot.cpuUsagePercent.map { "\($0)%" } ?? "--%"
            let procStr = vm.snapshot.processCount.map { "\($0)" } ?? "--"
            Text(vm.t("CPU \(cpuStr) · RAM \(vm.snapshot.ramUsageText) · 进程 \(procStr)", "CPU \(cpuStr) · RAM \(vm.snapshot.ramUsageText) · \(procStr) procs"))
                .font(.system(size: 9.2, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer()
            if vm.snapshot.carrierAggregationActive {
                Text("CA")
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(GlissePalette.cyan.opacity(0.18), in: Capsule())
                    .foregroundStyle(GlissePalette.cyan)
            }
            if vm.snapshot.temperatureC != nil || vm.snapshot.batteryVoltageText != nil {
                let hot = (vm.snapshot.temperatureC ?? 0) >= 45.0
                let parts = [
                    vm.snapshot.temperatureC.map { String(format: "%.0f°C", $0) },
                    vm.snapshot.batteryVoltageText
                ].compactMap { $0 }
                HStack(spacing: 3) {
                    Image(systemName: "thermometer.medium")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text(parts.joined(separator: " · "))
                        .font(.system(size: 9.2, weight: .medium, design: .monospaced))
                        .lineLimit(1)
                }
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(hot ? .orange : .secondary)
            }
        }
        .glisseCard(cornerRadius: 12, padding: 8)
    }

    // MARK: - Zone 5: Quick Action Dock
    private var quickActionDockZone: some View {
        VStack(spacing: 6) {
            if let banner = vm.toastMessage, !showControlCenter && !showSettings && !showInspector && !showClientsSheet {
                Text(banner)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(GlissePalette.cyan)
                    .transition(.opacity)
            }

            HStack(spacing: 6) {
                dockButton(icon: "slider.horizontal.3", title: vm.t("硬件控制", "Controls"), tint: GlissePalette.cyan) {
                    controlCenterTab = .radio
                    showControlCenter = true
                }

                if vm.snapshot.shouldShowSTPA {
                    dockButton(icon: "arrow.triangle.2.circlepath", title: vm.t("切 ST/PA", "ST/PA")) {
                        Task { await vm.switchSTPAMode() }
                    }
                }

                dockButton(icon: "camera.aperture", title: vm.t("脱敏晒图", "Share Card")) {
                    vm.exportShowcaseToClipboard()
                }

                dockButton(icon: "waveform.path.ecg.rectangle", title: vm.t("底层探针", "Probes")) {
                    showInspector = true
                }

                dockButton(icon: "gearshape.fill", title: vm.t("设置", "Settings")) {
                    passwordInput = vm.savedPassword
                    showSettings = true
                }
            }
        }
    }

    // MARK: - Helper Subviews
    private func badgePill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(tint.opacity(0.16), in: Capsule())
            .foregroundStyle(tint)
    }

    private func metricBox(title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.2))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(sub)
                .font(.system(size: 8.2))
                .foregroundStyle(.secondary.opacity(0.8))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(7)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
        )
    }

    private func pingRow(label: String, valueMs: Double?, thresholdGood: Double, thresholdWarn: Double) -> some View {
        let color: Color = {
            guard let v = valueMs else { return .secondary }
            if v <= thresholdGood { return .green }
            if v <= thresholdWarn { return .orange }
            return .red
        }()
        return HStack {
            Text(label)
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 5.5, height: 5.5)
                Text(valueMs.map { String(format: "%.1f ms", $0) } ?? "-- ms")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private func ipCopyRow(title: String, raw: String, mask: Bool) -> some View {
        let isProbing = (raw == "探测中..." || raw == "Probing...")
        let shown = (mask && raw != "-" && !isProbing) ? ByteFormatter.maskedIP(raw) : raw
        return Button {
            guard raw != "-" else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(raw, forType: .string)
            vm.showToast(vm.t("已复制 \(title): \(raw)", "Copied \(title): \(raw)"))
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 9.2))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(shown)
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .help(vm.t("点击复制完整地址", "Click to copy full address"))
    }

    private func kvRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k)
                .font(.system(size: 9.3))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Text(v)
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }

    private func dockButton(icon: String, title: String, tint: Color = .primary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 9.5, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7.5)
            .glisseInteractiveSurface(
                in: RoundedRectangle(cornerRadius: 12, style: .continuous),
                tint: tint == .primary ? nil : tint
            )
        }
        .buttonStyle(GlissePressButtonStyle())
    }

    // MARK: - Sheets
    private var mgdbInspectorSheet: some View {
        let filteredKeys = vm.snapshot.rawMGDBPreview.keys.sorted().filter { k in
            guard !inspectorSearch.isEmpty else { return true }
            let val = vm.snapshot.rawMGDBPreview[k] ?? ""
            return k.localizedCaseInsensitiveContains(inspectorSearch) || val.localizedCaseInsensitiveContains(inspectorSearch)
        }

        return ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                GlisseContainer(spacing: 8) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(vm.t("NC03 底层接口实时探针 (MGDB Inspector)", "NC03 Live Probe Inspector (MGDB)"))
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                Text(vm.t("透视 192.168.0.1 返回的全部原始硬件字段", "Inspect all raw hardware fields returned by 192.168.0.1"))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            GlissePillButton(vm.t("复制全部", "Copy All"), icon: "doc.on.doc", variant: .glass) {
                                let dump = vm.snapshot.rawMGDBPreview.keys.sorted()
                                    .map { "\($0) = \(vm.snapshot.rawMGDBPreview[$0] ?? "")" }
                                    .joined(separator: "\n")
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(dump, forType: .string)
                                vm.showToast(vm.t("已复制全部 \(vm.snapshot.rawMGDBPreview.count) 个 MGDB 字段", "Copied all \(vm.snapshot.rawMGDBPreview.count) MGDB fields"))
                            }
                            GlissePillButton(vm.t("关闭", "Close"), variant: .filled) {
                                showInspector = false
                            }
                        }

                        Text("\(vm.t("诊断状态：", "Status: "))\(vm.snapshot.localizedDiagnosticStatus)")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(vm.snapshot.isLoggedIn ? GlissePalette.onGreen : .orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glisseCard(cornerRadius: 10, padding: 8)

                        TextField(vm.t("搜索字段名或数值（如 band / used / battery / ip）...", "Search keys or values (e.g. band / used / battery / ip)..."), text: $inspectorSearch)
                            .textFieldStyle(.roundedBorder)
                    }
                }
                .zIndex(2)

                if filteredKeys.isEmpty {
                    VStack(spacing: 10) {
                        Text(vm.snapshot.rawMGDBPreview.isEmpty
                             ? vm.t("暂未读到 MGDB 字段，请点击下方「立即重连抓取」或检查 192.168.0.1 密码。", "No MGDB fields loaded yet. Tap Reconnect below or verify 192.168.0.1 password.")
                             : vm.t("没有匹配「\(inspectorSearch)」的字段。", "No fields matching \"\(inspectorSearch)\"."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        GlissePillButton(vm.t("立即重连抓取", "Reconnect & Fetch"), icon: "arrow.clockwise", variant: .filled) {
                            Task { await vm.forceRefreshNow() }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .glisseCard(cornerRadius: 14, padding: 12)
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(filteredKeys, id: \.self) { key in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(key)
                                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(GlissePalette.cyan)
                                        .textSelection(.enabled)
                                    Spacer()
                                    Text(vm.snapshot.rawMGDBPreview[key] ?? "")
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .multilineTextAlignment(.trailing)
                                        .textSelection(.enabled)
                                }
                                Divider().opacity(0.28)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .clipped()
                    .glisseCard(cornerRadius: 14, padding: 11)
                }
            }
            .padding(16)
        }
        .frame(width: 480, height: 440)
    }

    private var clientsSheet: some View {
        let displayClients: [ConnectedClient] = {
            if !vm.snapshot.connectedClients.isEmpty {
                return vm.snapshot.connectedClients
            }
            if vm.localIP != "-" && vm.localIP.hasPrefix("192.168.0.") {
                return [ConnectedClient(hostname: Host.current().localizedName ?? vm.t("当前 Mac", "This Mac"), ip: vm.localIP, mac: vm.t("本机直连", "Direct Link"), band: vm.linkMedium.displayTitle)]
            }
            return []
        }()

        return ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                GlisseContainer(spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(vm.t("在线终端设备 (\(vm.effectiveClientCount) 台)", "Connected Devices (\(vm.effectiveClientCount))"))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Text("\(vm.t("当前启用频段：", "Active Band: "))\(vm.snapshot.activeWifiBandSummary)")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        GlissePillButton(vm.t("关闭", "Close"), variant: .filled) {
                            showClientsSheet = false
                        }
                    }
                }
                .zIndex(2)

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(displayClients) { c in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.hostname)
                                        .font(.system(size: 12, weight: .semibold))
                                    let ssidSuffix = c.ssid.map { " (\($0))" } ?? ""
                                    Text("\(c.mac) · \(c.band)\(ssidSuffix)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(c.ip)
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    if c.uptimeSeconds != nil {
                                        Text("\(vm.t("在线", "Online")) \(c.uptimeDisplay)")
                                            .font(.system(size: 9.5, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .glisseCard(cornerRadius: 12, padding: 10)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .clipped()
            }
            .padding(16)
        }
        .frame(width: 400, height: 330)
    }
}

public struct SettingsSheetView: View {
    @ObservedObject var vm: DashboardViewModel
    public var isPreviewMode: Bool = false

    @Environment(\.dismiss) private var dismiss
    @State private var passwordInput: String = ""

    public init(vm: DashboardViewModel, isPreviewMode: Bool = false) {
        self.vm = vm
        self.isPreviewMode = isPreviewMode
        self._passwordInput = State(initialValue: vm.savedPassword)
    }

    public var body: some View {
        ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            GlisseContainer(spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("PocketPulse v1.6 偏好设置", "PocketPulse v1.6 Settings"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        Text(vm.t("HYBRID Wi-Fi 5G NC03 状态栏伴侣", "HYBRID Wi-Fi 5G NC03 Menu Bar Companion"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(vm.t("HYBRID NC03 管理密码（本地 0600 权限保存，直连绕过系统代理）", "NC03 Admin Password (Stored locally 0600 · bypasses VPN/TUN)"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if isPreviewMode {
                            HStack {
                                Text("••••••••••••")
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(vm.t("已保存本地凭据 (0600)", "Saved Locally (0600)"))
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(GlissePalette.onGreen)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(GlissePalette.onGreen.opacity(0.16), in: Capsule())
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)
                            )
                        } else {
                            SecureField(vm.t("输入 192.168.0.1 登录密码", "Enter 192.168.0.1 login password"), text: $passwordInput)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                    .glisseCard(cornerRadius: 14, padding: 11)

                    VStack(alignment: .leading, spacing: 7) {
                        Text(vm.t("设备与 SIM 信息", "Device & SIM Info"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(GlissePalette.cyan)

                        let acqLabel = vm.snapshot.acqOrder.isEmpty ? "-" : vm.snapshot.acqOrder.capitalized
                        let nrLabel = vm.snapshot.nr5gConfigMode.isEmpty ? "-" : vm.snapshot.nr5gConfigMode.uppercased()
                        let strategyText = (acqLabel == "-" && nrLabel == "-") ? "-" : "\(acqLabel) · SA/NSA \(nrLabel)"

                        HStack {
                            Text(vm.t("固件版本", "Firmware"))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(vm.snapshot.softwareVersion)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                        }
                        HStack {
                            Text(vm.t("5G 驻留策略", "5G Policy"))
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(strategyText)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                        }
                        HStack {
                            Text("SIM ICCID")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(ByteFormatter.maskedICCID(vm.snapshot.simICCID))
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                            if !vm.snapshot.simICCID.isEmpty {
                                Button {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(vm.snapshot.simICCID, forType: .string)
                                    vm.showToast(vm.t("已复制完整 SIM ICCID", "Copied full SIM ICCID"))
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(GlissePalette.cyan)
                                }
                                .buttonStyle(.plain)
                                .help(vm.t("复制完整 SIM ICCID", "Copy full SIM ICCID"))
                            }
                        }
                    }
                    .glisseCard(cornerRadius: 14, padding: 11)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(vm.t("界面语言 / Language", "Language / 语言"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            GlisseOptionStrip(
                                options: [
                                    (AppLanguage.system, vm.t("跟随系统", "System")),
                                    (AppLanguage.zhHans, "简体中文"),
                                    (AppLanguage.en, "English")
                                ],
                                selection: $vm.appLanguage
                            )
                        }

                        Divider().opacity(0.28)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(vm.t("顶部状态栏尺寸模式", "Menu Bar Density"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            GlisseOptionStrip(
                                options: [
                                    (MenuBarDensityMode.ultraCompact, vm.t("超窄 (48pt)", "Compact (48pt)")),
                                    (MenuBarDensityMode.compact, vm.t("标准 (82pt)", "Standard (82pt)")),
                                    (MenuBarDensityMode.full, vm.t("波形全开 (108pt)", "Sparkline (108pt)"))
                                ],
                                selection: $vm.densityMode
                            )
                        }

                        Divider().opacity(0.28)

                        GlisseToggleRow(
                            vm.t("隐藏程序坞 (Dock) 图标", "Hide Dock Icon"),
                            subtitle: vm.t("开启后仅常驻顶部状态栏", "Keep app strictly in the macOS menu bar"),
                            isOn: $vm.hideDockIcon
                        )
                        GlisseToggleRow(
                            vm.t("仿真波形演示模式", "Demo Waveform Boost"),
                            subtitle: vm.t("模拟 5G 高速波形（仅视觉演示）", "Synthesizes high-speed 5G curves for UI preview"),
                            isOn: $vm.isDemoBoostMode
                        )

                        Divider().opacity(0.28)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(vm.t("本机实测流量账本", "Local Usage Ledger"))
                                    .font(.system(size: 11, weight: .medium))
                                Text(vm.t("仅在已验证直连 NC03 时累计本机流量", "Only counts verified NC03 NIC traffic"))
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            GlissePillButton(vm.t("重置", "Reset"), icon: "arrow.counterclockwise", variant: .glass) {
                                vm.resetLocalMacLedger()
                            }
                        }
                    }
                    .glisseCard(cornerRadius: 14, padding: 11)

                    HStack(spacing: 8) {
                        GlissePillButton(vm.t("退出插件", "Quit"), variant: .destructive) {
                            NSApplication.shared.terminate(nil)
                        }
                        Spacer()
                        GlissePillButton(vm.t("取消", "Cancel"), variant: .glass) {
                            dismiss()
                        }
                        GlissePillButton(vm.t("保存并同步", "Save & Sync"), icon: "checkmark", variant: .filled) {
                            vm.updatePassword(passwordInput)
                            dismiss()
                        }
                    }
                }
                .padding(18)
            }
        }
        .frame(width: 432)
        .onAppear {
            passwordInput = vm.savedPassword
        }
    }
}

private extension View {
    func clampSheetToScreen(margin: CGFloat = 12) -> some View {
        background(SheetScreenClamper(margin: margin))
    }
}

private struct SheetScreenClamper: NSViewRepresentable {
    var margin: CGFloat = 12

    func makeNSView(context: Context) -> SheetScreenClamperNSView {
        let view = SheetScreenClamperNSView()
        view.margin = margin
        return view
    }

    func updateNSView(_ nsView: SheetScreenClamperNSView, context: Context) {
        nsView.margin = margin
        nsView.clampWindowToVisibleScreen()
    }
}

private final class SheetScreenClamperNSView: NSView {
    var margin: CGFloat = 12
    private var isClamping = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard let win = window else { return }

        let names: [Notification.Name] = [
            NSWindow.didMoveNotification,
            NSWindow.didResizeNotification,
            NSWindow.didBecomeKeyNotification
        ]
        for name in names {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleWindowChanged(_:)),
                name: name,
                object: win
            )
        }

        clampWindowToVisibleScreen()
        DispatchQueue.main.async { [weak self] in
            self?.clampWindowToVisibleScreen()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            self?.clampWindowToVisibleScreen()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.clampWindowToVisibleScreen()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleWindowChanged(_ note: Notification) {
        clampWindowToVisibleScreen()
    }

    func clampWindowToVisibleScreen() {
        guard !isClamping,
              let win = window,
              let screen = win.screen ?? win.sheetParent?.screen ?? NSScreen.main else {
            return
        }
        let visible = screen.visibleFrame
        let frame = win.frame
        guard frame.width > 0 && frame.height > 0 else { return }

        let targetX: CGFloat
        if frame.width + margin * 2 >= visible.width {
            targetX = visible.minX + max(0, (visible.width - frame.width) * 0.5)
        } else {
            targetX = min(max(frame.origin.x, visible.minX + margin), visible.maxX - frame.width - margin)
        }

        let targetY: CGFloat
        if frame.height + margin * 2 >= visible.height {
            targetY = visible.minY + max(0, (visible.height - frame.height) * 0.5)
        } else {
            targetY = min(max(frame.origin.y, visible.minY + margin), visible.maxY - frame.height - margin)
        }

        if abs(targetX - frame.origin.x) > 0.5 || abs(targetY - frame.origin.y) > 0.5 {
            isClamping = true
            win.setFrameOrigin(NSPoint(x: targetX, y: targetY))
            isClamping = false
        }
    }
}
