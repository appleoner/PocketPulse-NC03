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
        }
        .sheet(isPresented: $showSettings) {
            settingsSheet
        }
        .sheet(isPresented: $showInspector) {
            mgdbInspectorSheet
        }
        .sheet(isPresented: $showClientsSheet) {
            clientsSheet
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
                            .help("当前频段 \(band)，点击调整 5G/4G 锁频")
                        }
                    } else {
                        Text("未连 NC03")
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
                        ? "正在反向供电 (OTG Charging)"
                        : (vm.snapshot.batterySafeChargeEnabled ? "电池寿命保护模式已开启（防止长期插电鼓包）" : "电池电量")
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
                    .help("在浏览器打开 192.168.0.1 管理后台")
                }
            }

            HStack(alignment: .center, spacing: 5) {
                HStack(spacing: 5) {
                    badgePill(vm.snapshot.simSlotBadge, tint: .cyan)
                    badgePill(vm.snapshot.networkTypeBadge, tint: .blue)
                    badgePill(vm.linkMedium.rawValue, tint: .indigo)
                    if vm.isDemoBoostMode {
                        badgePill("DEMO", tint: .purple)
                    }
                }

                Spacer(minLength: 4)

                if vm.snapshot.isConnectedToNC03 {
                    let opText = vm.snapshot.operatorName == "-" ? vm.snapshot.networkTypeBadge : vm.snapshot.operatorName
                    Text("连接时长 \(vm.snapshot.uptimeText) · \(opText)")
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                } else {
                    Text("当前网络 \(vm.localIP) · 请切回 NC03")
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
                        Text(vm.snapshot.isConnectedToNC03 ? "↓ 整机下行" : "↓ 实时下行")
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
                    Text(vm.snapshot.isConnectedToNC03 ? "↑ 整机上行" : "↑ 实时上行")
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
                Label("流量统计", systemImage: "infinity.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .lineLimit(1)
                Spacer()
                if let hovered = hoveredDay {
                    if hovered.isFuture {
                        Text("\(hovered.dateKey.suffix(5)): 未到日期")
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
                    Text("当月日度热力晶格")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 8) {
                metricBox(
                    title: "1天用量 (今日)",
                    value: ByteFormatter.volumeString(vm.effectiveDayBytes),
                    sub: vm.snapshot.routerDayUsedBytes != nil ? "NC03 整机统计" : "本机实时累计"
                )
                metricBox(
                    title: "1个月总流量",
                    value: ByteFormatter.volumeString(vm.effectiveMonthBytes),
                    sub: vm.snapshot.routerMonthUsedBytes != nil ? "NC03 当月总计" : "当月累计账本"
                )
                metricBox(
                    title: "本机实测吞吐",
                    value: ByteFormatter.volumeString(vm.monthMacBytes),
                    sub: "Mac 网卡直采"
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
                        Text("生涯总吞吐 \(ByteFormatter.volumeString(total))")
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
                    Text("信号良好但持续满载速率受限，疑似触发运营商时段 QoS 软限流")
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
                    Label("双跳延迟 & IP", systemImage: "point.3.connected.trianglepath.dotted")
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
                    .help("切换敏感 IP 隐私打码")
                }

                pingRow(label: "内网网关", valueMs: vm.lanLatencyMs, thresholdGood: 8, thresholdWarn: 25)
                pingRow(label: "5G 基站公网", valueMs: vm.wanLatencyMs, thresholdGood: 45, thresholdWarn: 95)

                Divider().opacity(0.4)

                ipCopyRow(title: "本机 LAN", raw: vm.localIP, mask: false)
                ipCopyRow(
                    title: vm.snapshot.isCGNAT ? "WAN (内网)" : "WAN IP",
                    raw: vm.snapshot.wanIP,
                    mask: maskIPs
                )
                ipCopyRow(
                    title: "\(vm.publicIP.flagEmoji) 公网出口",
                    raw: vm.publicIP.ip,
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
                    Label("射频终端", systemImage: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                    if vm.snapshot.shouldShowSTPA {
                        Text("\(vm.snapshot.comModeBadge)")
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
                    Text("信号强度")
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
                    kvRow("驻留频段", rfDetail)
                } else if let rsrp = vm.snapshot.rsrp {
                    let rsrpText = vm.snapshot.rsrq.map { "\(rsrp)dBm / \(String(format: "%.0f", $0))dB" } ?? "\(rsrp) dBm"
                    kvRow("RSRP/Q", rsrpText)
                } else {
                    let op = vm.snapshot.operatorName == "-" ? vm.snapshot.networkTypeBadge : "\(vm.snapshot.operatorName) \(vm.snapshot.networkTypeBadge)"
                    kvRow("运营商制式", op)
                }

                kvRow("Wi-Fi 频段", vm.snapshot.activeWifiBandSummary)

                Divider().opacity(0.4)

                Button {
                    showClientsSheet = true
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("在线终端设备")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text("\(vm.effectiveClientCount) / 64 台接入")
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
            Text("CPU \(cpuStr) · RAM \(vm.snapshot.ramUsageText) · 进程 \(procStr)")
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
                dockButton(icon: "slider.horizontal.3", title: "硬件控制", tint: GlissePalette.cyan) {
                    controlCenterTab = .radio
                    showControlCenter = true
                }

                if vm.snapshot.shouldShowSTPA {
                    dockButton(icon: "arrow.triangle.2.circlepath", title: "切 ST/PA") {
                        Task { await vm.switchSTPAMode() }
                    }
                }

                dockButton(icon: "camera.aperture", title: "脱敏晒图") {
                    vm.exportShowcaseToClipboard()
                }

                dockButton(icon: "waveform.path.ecg.rectangle", title: "底层探针") {
                    showInspector = true
                }

                dockButton(icon: "gearshape.fill", title: "设置") {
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
        let shown = (mask && raw != "-" && raw != "探测中...") ? ByteFormatter.maskedIP(raw) : raw
        return Button {
            guard raw != "-" else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(raw, forType: .string)
            vm.showToast("已复制 \(title): \(raw)")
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
        .help("点击复制完整地址")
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
    private var settingsSheet: some View {
        ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            GlisseContainer(spacing: 12) {
                VStack(alignment: .leading, spacing: 13) {
                    Text("PocketPulse v1.4 偏好设置")
                        .font(.system(size: 16, weight: .bold, design: .rounded))

                    VStack(alignment: .leading, spacing: 6) {
                        Text("HYBRID NC03 管理密码（本地 0600 权限保存，直连绕过系统代理）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        SecureField("输入 192.168.0.1 登录密码", text: $passwordInput)
                            .textFieldStyle(.roundedBorder)
                    }
                    .glisseCard(cornerRadius: 14, padding: 11)

                    VStack(alignment: .leading, spacing: 7) {
                        Text("设备与 SIM 信息")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(GlissePalette.cyan)

                        let acqLabel = vm.snapshot.acqOrder.isEmpty ? "-" : vm.snapshot.acqOrder.capitalized
                        let nrLabel = vm.snapshot.nr5gConfigMode.isEmpty ? "-" : vm.snapshot.nr5gConfigMode.uppercased()
                        let strategyText = (acqLabel == "-" && nrLabel == "-") ? "-" : "\(acqLabel) · SA/NSA \(nrLabel)"

                        HStack {
                            Text("固件版本")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(vm.snapshot.softwareVersion)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                        }
                        HStack {
                            Text("5G 驻留策略")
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
                                    vm.showToast("已复制完整 SIM ICCID")
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(GlissePalette.cyan)
                                }
                                .buttonStyle(.plain)
                                .help("复制完整 SIM ICCID")
                            }
                        }
                    }
                    .glisseCard(cornerRadius: 14, padding: 11)

                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("顶部状态栏尺寸模式")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            GlisseOptionStrip(
                                options: [
                                    (MenuBarDensityMode.ultraCompact, "超窄 (48pt)"),
                                    (MenuBarDensityMode.compact, "标准 (82pt)"),
                                    (MenuBarDensityMode.full, "波形全开 (108pt)")
                                ],
                                selection: $vm.densityMode
                            )
                        }

                        Divider().opacity(0.28)

                        GlisseToggleRow("隐藏程序坞 (Dock) 图标", subtitle: "开启后仅常驻顶部状态栏", isOn: $vm.hideDockIcon)
                        GlisseToggleRow("炫技仿真加速模式", subtitle: "模拟 5G 高速波形（仅视觉演示）", isOn: $vm.isDemoBoostMode)
                    }
                    .glisseCard(cornerRadius: 14, padding: 11)

                    HStack(spacing: 8) {
                        GlissePillButton("退出插件", variant: .destructive) {
                            NSApplication.shared.terminate(nil)
                        }
                        Spacer()
                        GlissePillButton("取消", variant: .glass) {
                            showSettings = false
                        }
                        GlissePillButton("保存并同步", icon: "checkmark", variant: .filled) {
                            vm.updatePassword(passwordInput)
                            showSettings = false
                        }
                    }
                }
                .padding(18)
            }
        }
        .frame(width: 416)
    }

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
                                Text("NC03 底层接口实时探针 (MGDB Inspector)")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                Text("透视 192.168.0.1 返回的全部原始硬件字段")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            GlissePillButton("复制全部", icon: "doc.on.doc", variant: .glass) {
                                let dump = vm.snapshot.rawMGDBPreview.keys.sorted()
                                    .map { "\($0) = \(vm.snapshot.rawMGDBPreview[$0] ?? "")" }
                                    .joined(separator: "\n")
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(dump, forType: .string)
                                vm.showToast("已复制全部 \(vm.snapshot.rawMGDBPreview.count) 个 MGDB 字段")
                            }
                            GlissePillButton("关闭", variant: .filled) {
                                showInspector = false
                            }
                        }

                        Text("诊断状态：\(vm.snapshot.diagnosticStatus)")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(vm.snapshot.isLoggedIn ? GlissePalette.onGreen : .orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glisseCard(cornerRadius: 10, padding: 8)

                        TextField("搜索字段名或数值（如 band / used / battery / ip）...", text: $inspectorSearch)
                            .textFieldStyle(.roundedBorder)
                    }
                }
                .zIndex(2)

                if filteredKeys.isEmpty {
                    VStack(spacing: 10) {
                        Text(vm.snapshot.rawMGDBPreview.isEmpty
                             ? "暂未读到 MGDB 字段，请点击下方「立即重连抓取」或检查 192.168.0.1 密码。"
                             : "没有匹配「\(inspectorSearch)」的字段。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        GlissePillButton("立即重连抓取", icon: "arrow.clockwise", variant: .filled) {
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
                return [ConnectedClient(hostname: Host.current().localizedName ?? "当前 Mac", ip: vm.localIP, mac: "本机直连", band: vm.linkMedium.rawValue)]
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
                            Text("在线终端设备 (\(vm.effectiveClientCount) 台)")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Text("当前启用频段：\(vm.snapshot.activeWifiBandSummary)")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        GlissePillButton("关闭", variant: .filled) {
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
                                        Text("在线 \(c.uptimeDisplay)")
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
