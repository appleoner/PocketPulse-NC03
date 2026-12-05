import SwiftUI
import Charts
import UIKit

public struct IOSDashboardView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor
    public var isDualPane: Bool = false
    public var stackLatencyAndRadio: Bool = false
    public var bottomInset: CGFloat = 24
    public var onOpenControls: ((IOSControlCenterTab) -> Void)? = nil

    @State private var maskIPs: Bool = true
    @State private var selectedDay: DayThroughputRecord? = nil
    @State private var showClientsSheet: Bool = false
    @State private var shareImageItem: ShareImageWrapper? = nil

    public init(
        vm: IOSDashboardViewModel,
        hinge: DuoHingeMonitor,
        isDualPane: Bool = false,
        stackLatencyAndRadio: Bool = false,
        bottomInset: CGFloat = 24,
        onOpenControls: ((IOSControlCenterTab) -> Void)? = nil
    ) {
        self.vm = vm
        self.hinge = hinge
        self.isDualPane = isDualPane
        self.stackLatencyAndRadio = stackLatencyAndRadio
        self.bottomInset = bottomInset
        self.onOpenControls = onOpenControls
    }

    public var body: some View {
        ScrollView {
            GlisseIOSContainer(spacing: 12) {
                VStack(spacing: 12) {
                    statusHeaderCard
                    speedHeroCard
                    dataUsageCard
                    latencyAndRFSection
                    hardwareBarCard
                    if !isDualPane {
                        quickActionRow
                    }
                    if let banner = vm.toastMessage {
                        Text(banner)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .glisseInteractiveSurface(in: RoundedRectangle(cornerRadius: 14, style: .continuous), tint: GlissePalette.cyan)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, isDualPane ? 4 : 18)
                .padding(.top, isDualPane ? 7 : 12)
                .padding(.bottom, bottomInset)
            }
        }
        .refreshable {
            await vm.forceRefreshNow()
        }
        .sheet(isPresented: $showClientsSheet) {
            IOSClientsSheetView(vm: vm)
        }
        .sheet(item: $shareImageItem) { wrapper in
            IOSShareSheet(activityItems: [wrapper.image])
        }
    }

    // MARK: - Header Status Card
    private var statusHeaderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(vm.snapshot.isConnectedToNC03 ? (vm.snapshot.isLoggedIn ? Color.green : Color.orange) : Color.secondary)
                        .frame(width: 8.5, height: 8.5)
                    Text(vm.snapshot.productName)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    if vm.snapshot.isConnectedToNC03 {
                        Text(vm.snapshot.cellularModeTag)
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .foregroundStyle(GlissePalette.fill)
                            .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.fill)

                        if let band = vm.snapshot.band {
                            Button {
                                Haptics.tap()
                                onOpenControls?(.radio)
                            } label: {
                                Text(band)
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .foregroundStyle(GlissePalette.cyan)
                                    .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.cyan)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        Text(vm.t("未连 NC03", "Offline"))
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .foregroundStyle(.orange)
                            .glisseInteractiveSurface(in: Capsule(), tint: .orange)
                    }

                    HStack(spacing: 3.5) {
                        let batIcon = vm.snapshot.isCharging
                            ? "battery.100.bolt"
                            : (vm.snapshot.isOTGCharging ? "bolt.horizontal.fill" : "battery.75")
                        let batTint: Color = vm.snapshot.isCharging
                            ? GlissePalette.onGreen
                            : (vm.snapshot.isOTGCharging ? .orange : GlissePalette.cyan)
                        Image(systemName: batIcon)
                            .font(.system(size: 11))
                            .foregroundStyle(batTint)
                        Text(vm.snapshot.batteryPercent.map { "\($0)%" } ?? "--%")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        if vm.snapshot.batterySafeChargeEnabled {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(GlissePalette.onGreen)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .glisseInteractiveSurface(in: Capsule())
                }
            }

            HStack(spacing: 4.5) {
                badgePill(vm.snapshot.localizedSimSlotBadge, tint: .cyan)
                badgePill(vm.snapshot.networkTypeBadge, tint: .blue)
                badgePill(vm.linkMedium.displayTitle, tint: .indigo)

                if !isDualPane && hinge.isHingeHardwareDetected {
                    badgePill(hinge.localizedPostureLabel(vm.t), tint: .mint)
                } else if !isDualPane && vm.isDemoMode {
                    badgePill("DEMO", tint: .purple)
                }

                Spacer(minLength: 4)

                if vm.snapshot.isConnectedToNC03 {
                    let opName = vm.snapshot.localizedOperatorName
                    let opText = opName == "-" ? vm.snapshot.networkTypeBadge : opName
                    Text("\(vm.snapshot.localizedUptimeText) · \(opText)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                } else {
                    Text(vm.localIP == "-" ? vm.t("请连 NC03 Wi-Fi", "Join NC03 Wi-Fi") : vm.localIP)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                }
            }
        }
        .glisseIOSCard(cornerRadius: 18, padding: 13)
    }

    // MARK: - Speed Hero Card
    private var speedHeroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(vm.snapshot.isConnectedToNC03 ? vm.t("↓ 整机下行", "↓ Down") : vm.t("↓ 实时下行", "↓ Download"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Text("Peak \(ByteFormatter.mbpsString(vm.peakDownloadBps))")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(Color.cyan.opacity(0.18), in: Capsule())
                            .foregroundStyle(.cyan)
                    }
                    Text(ByteFormatter.speedString(vm.currentDownloadBps))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text(vm.snapshot.isConnectedToNC03 ? vm.t("↑ 整机上行", "↑ Up") : vm.t("↑ 实时上行", "↑ Upload"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    Text(ByteFormatter.speedString(vm.currentUploadBps))
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .foregroundStyle(.primary.opacity(0.9))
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
                    .lineStyle(StrokeStyle(lineWidth: 2.0))
                    .foregroundStyle(Color.cyan)

                    LineMark(
                        x: .value("Sec", idx),
                        y: .value("Up", item.uploadBps / (1024.0 * 1024.0)),
                        series: .value("Type", "Upload")
                    )
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 1.4, dash: [3, 2]))
                    .foregroundStyle(Color.indigo)
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { val in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.4, dash: [2, 3]))
                        .foregroundStyle(Color.white.opacity(0.14))
                    AxisValueLabel {
                        if let mb = val.as(Double.self) {
                            Text(String(format: "%.1fM", mb))
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 102)
        }
        .glisseIOSCard()
    }

    // MARK: - Traffic Stats & Monthly Heatmap
    private var dataUsageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(vm.t("流量统计", "Data Usage"), systemImage: "infinity.circle.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.cyan)
                Spacer()
                if let picked = selectedDay {
                    Text(picked.isFuture
                         ? "\(picked.dateKey.suffix(5)): \(vm.t("未到日期", "Upcoming"))"
                         : "\(picked.dateKey.suffix(5)): \(ByteFormatter.volumeString(picked.effectiveTotalBytes))")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(picked.isFuture ? Color.secondary : Color.cyan)
                } else {
                    Text(vm.t("当月日度热力晶格", "Monthly Heatmap"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                metricBox(
                    title: vm.t("1天用量 (今日)", "Today"),
                    value: ByteFormatter.volumeString(vm.effectiveDayBytes),
                    sub: vm.snapshot.routerDayUsedBytes != nil ? vm.t("NC03 整机", "Router Total") : vm.t("本机实时", "Device Live")
                )
                metricBox(
                    title: vm.t("1个月总流量", "This Month"),
                    value: ByteFormatter.volumeString(vm.effectiveMonthBytes),
                    sub: vm.snapshot.routerMonthUsedBytes != nil ? vm.t("NC03 当月", "Router Monthly") : vm.t("累计账本", "Ledger")
                )
                metricBox(
                    title: vm.t("本机实测吞吐", "This Device"),
                    value: ByteFormatter.volumeString(vm.monthMacBytes),
                    sub: vm.t("本机直采", "Local NIC")
                )
            }

            let maxDay = max(vm.monthGrid.map { Double($0.effectiveTotalBytes) }.max() ?? 1.0, 100 * 1024 * 1024.0)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4.5), count: 11), spacing: 4.5) {
                ForEach(vm.monthGrid) { day in
                    let ratio = min(1.0, Double(day.effectiveTotalBytes) / maxDay)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(
                            day.isFuture
                            ? Color.white.opacity(0.03)
                            : (day.effectiveTotalBytes == 0
                               ? Color.white.opacity(0.09)
                               : Color.cyan.opacity(0.28 + 0.70 * ratio))
                        )
                        .frame(height: 13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(
                                    selectedDay?.id == day.id
                                    ? Color.white
                                    : (day.isFuture ? Color.white.opacity(0.06) : Color.white.opacity(day.effectiveTotalBytes > 0 ? 0.28 : 0.08)),
                                    lineWidth: selectedDay?.id == day.id ? 1.2 : 0.5
                                )
                        )
                        .onTapGesture {
                            Haptics.tap()
                            selectedDay = (selectedDay?.id == day.id) ? nil : day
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

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("\(vm.t("生涯总吞吐", "Lifetime Traffic")) \(ByteFormatter.volumeString(total))")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("↓ \(rxPct)% / ↑ \(txPct)%")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        let rxW = max(6, w * CGFloat(rxRatio))
                        HStack(spacing: 2.5) {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [GlissePalette.cyan, GlissePalette.fill],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: min(w, rxW))
                            Capsule()
                                .fill(GlissePalette.indigo.opacity(0.9))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 6)
                }
            }

            if vm.fupSuspected {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                        .font(.system(size: 12))
                    Text(vm.t("信号良好但持续满载速率受限，疑似触发运营商时段 QoS 软限流", "Strong signal with capped throughput; carrier FUP suspected"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.orange)
                }
            }
        }
        .glisseIOSCard()
    }

    // MARK: - Dual Latency & RF Cards
    @ViewBuilder
    private var latencyAndRFSection: some View {
        if stackLatencyAndRadio {
            VStack(spacing: 12) {
                latencyCard
                radioCard
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                latencyCard
                radioCard
            }
        }
    }

    private var latencyCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(vm.t("双跳延迟 & IP", "Latency & IP"), systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Button {
                    Haptics.tap()
                    maskIPs.toggle()
                } label: {
                    Image(systemName: maskIPs ? "eye.slash" : "eye")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            pingRow(label: vm.t("内网网关", "Gateway LAN"), valueMs: vm.lanLatencyMs, thresholdGood: 8, thresholdWarn: 25)
            pingRow(label: vm.t("5G 基站公网", "5G WAN Hop"), valueMs: vm.wanLatencyMs, thresholdGood: 45, thresholdWarn: 95)

            Divider().opacity(0.35)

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
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glisseIOSCard(cornerRadius: 16, padding: 12)
    }

    private var radioCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(vm.t("射频", "Radio"), systemImage: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer()
                if let sinr = vm.snapshot.sinr {
                    let sinrColor: Color = sinr >= 13 ? .green : (sinr >= 5 ? .cyan : (sinr >= 0 ? .orange : .red))
                    Text(String(format: "SINR %.1fdB", sinr))
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(sinrColor.opacity(0.18), in: Capsule())
                        .foregroundStyle(sinrColor)
                } else {
                    Text(vm.snapshot.networkTypeBadge)
                        .font(.system(size: 9.5, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.18), in: Capsule())
                        .foregroundStyle(.blue)
                }
            }

            HStack(alignment: .center) {
                Text(vm.t("信号强度", "Signal"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                let activeCount = vm.snapshot.isConnectedToNC03 ? max(0, min(4, vm.snapshot.signalLevel)) : 0
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<4, id: \.self) { idx in
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(idx < activeCount ? Color(red: 0.14, green: 0.70, blue: 1.0) : Color.blue.opacity(0.18))
                            .frame(width: 4.5, height: CGFloat(5.0 + Double(idx) * 2.7))
                    }
                }
                .frame(height: 14, alignment: .bottom)
            }

            if let band = vm.snapshot.band {
                let rfDetail = vm.snapshot.rsrp.map { "\(band) · \($0) dBm" } ?? band
                kvRow(vm.t("驻留频段", "Band"), rfDetail)
            } else if let rsrp = vm.snapshot.rsrp {
                let rsrpText = vm.snapshot.rsrq.map { "\(rsrp)dBm / \(String(format: "%.0f", $0))dB" } ?? "\(rsrp) dBm"
                kvRow("RSRP/Q", rsrpText)
            } else {
                kvRow(vm.t("运营商", "Carrier"), vm.snapshot.localizedOperatorName)
            }

            kvRow("Wi-Fi", vm.snapshot.activeWifiBandSummary)

            Divider().opacity(0.35)

            Button {
                Haptics.tap()
                showClientsSheet = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(vm.t("在线终端", "Devices"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(vm.t("\(vm.effectiveClientCount) / 64 台", "\(vm.effectiveClientCount) / 64"))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            ipCopyRow(title: "IPv6", raw: vm.snapshot.wanIPv6, mask: maskIPs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glisseIOSCard(cornerRadius: 16, padding: 12)
    }

    // MARK: - Hardware Telemetry Bar
    private var hardwareBarCard: some View {
        HStack(spacing: 8) {
            Image(systemName: "cpu")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(GlissePalette.cyan)
            let cpuStr = vm.snapshot.cpuUsagePercent.map { "\($0)%" } ?? "--%"
            let procStr = vm.snapshot.processCount.map { "\($0)" } ?? "--"
            let hwText = stackLatencyAndRadio
                ? vm.t("CPU \(cpuStr) · 内存 \(vm.snapshot.ramUsageText)", "CPU \(cpuStr) · RAM \(vm.snapshot.ramUsageText)")
                : vm.t("CPU \(cpuStr) · RAM \(vm.snapshot.ramUsageText) · 进程 \(procStr)", "CPU \(cpuStr) · RAM \(vm.snapshot.ramUsageText) · \(procStr) procs")
            Text(hwText)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer()
            if vm.snapshot.carrierAggregationActive {
                Text("CA")
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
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
                        .font(.system(size: 10.5, weight: .semibold))
                    Text(parts.joined(separator: " · "))
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .lineLimit(1)
                }
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(hot ? .orange : .secondary)
            }
        }
        .glisseIOSCard(cornerRadius: 14, padding: 10)
    }

    // MARK: - Quick Actions
    private var quickActionRow: some View {
        HStack(spacing: 8) {
            GlisseIOSPillButton(vm.t("5G 锁频", "5G Band"), icon: "slider.horizontal.3", variant: .filled) {
                onOpenControls?(.radio)
            }
            GlisseIOSPillButton(vm.t("脱敏晒图", "Share 2x"), icon: "camera.aperture", variant: .glass) {
                if let img = vm.renderShowcaseImage() {
                    shareImageItem = ShareImageWrapper(image: img)
                }
            }
            GlisseIOSPillButton(vm.t("刷新", "Sync"), icon: "arrow.clockwise", variant: .glass) {
                Task { await vm.forceRefreshNow() }
            }
        }
    }

    // MARK: - Helper Subviews
    private func badgePill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(tint.opacity(0.18), in: Capsule())
            .foregroundStyle(tint)
    }

    private func metricBox(title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2.5) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 9))
                .foregroundStyle(.secondary.opacity(0.8))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.55)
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
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(valueMs.map { String(format: "%.1f ms", $0) } ?? "-- ms")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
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
            Haptics.tap()
            UIPasteboard.general.string = raw
            vm.showToast(vm.t("已复制 \(title): \(raw)", "Copied \(title): \(raw)"))
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(shown)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(.plain)
    }

    private func kvRow(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Text(v)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

/// iPhone Duo Flex / Partially-Open Desk Stand Top Screen Telemetry HUD
public struct IOSFlexTopHUDView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 7) {
                    Circle()
                        .fill(vm.snapshot.isConnectedToNC03 ? Color.green : Color.orange)
                        .frame(width: 9, height: 9)
                    Text("\(vm.snapshot.productName) · \(vm.snapshot.cellularModeTag)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    if let band = vm.snapshot.band {
                        Text(band)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .foregroundStyle(GlissePalette.cyan)
                            .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.cyan)
                    }
                }
                Spacer()
                Text(hinge.localizedPostureLabel(vm.t))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.mint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .glisseInteractiveSurface(in: Capsule(), tint: .mint)
                Text(vm.snapshot.batteryPercent.map { "🔋 \($0)%" } ?? "🔋 --%")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
            }

            HStack(alignment: .bottom, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(vm.t("↓ 整机实时下行", "↓ Router Download"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text(ByteFormatter.speedString(vm.currentDownloadBps))
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(vm.t("↑ 实时上行", "↑ Upload"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text(ByteFormatter.speedString(vm.currentUploadBps))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.cyan)
                }
            }

            HStack(spacing: 10) {
                flexStatChip(vm.t("今日流量", "Today"), ByteFormatter.volumeString(vm.effectiveDayBytes))
                flexStatChip(vm.t("本月总计", "Month"), ByteFormatter.volumeString(vm.effectiveMonthBytes))
                flexStatChip("SINR", vm.snapshot.sinr.map { String(format: "%.1f dB", $0) } ?? "--")
                flexStatChip(vm.t("基站延迟", "5G Ping"), vm.wanLatencyMs.map { String(format: "%.0f ms", $0) } ?? "--")
            }
        }
        .glisseIOSCard(cornerRadius: 20, padding: 16)
    }

    private func flexStatChip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
