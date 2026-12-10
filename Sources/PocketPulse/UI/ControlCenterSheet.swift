import SwiftUI

public enum ControlCenterTab: String, CaseIterable, Identifiable {
    case radio  = "5G 锁频/制式"
    case power  = "电源/屏幕"
    case link   = "Wi-Fi/USB/桥接"
    case system = "硬件/重拨/系统"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .radio:  return L10n.t("5G 锁频/制式", "5G Band/Mode")
        case .power:  return L10n.t("电源/屏幕", "Power/Screen")
        case .link:   return L10n.t("Wi-Fi/USB/桥接", "Wi-Fi/USB/Bridge")
        case .system: return L10n.t("硬件/重拨/系统", "System/Redial")
        }
    }
}

public struct ControlCenterSheet: View {
    @ObservedObject var vm: DashboardViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: ControlCenterTab
    public var isPreviewMode: Bool = false

    // Local editable state for Band Lock & IP Passthrough
    @State private var selectedNRBands: Set<String>
    @State private var selectedLTEBands: Set<String>
    @State private var passthroughEnabled: Bool
    @State private var passthroughLanType: String

    // Confirmation dialogs for disruptive actions
    @State private var confirmPassthrough: Bool = false
    @State private var confirmReboot: Bool = false
    @State private var confirmDHCPToggle: Bool = false
    @State private var pendingDHCPTarget: Bool = false

    public init(vm: DashboardViewModel, initialTab: ControlCenterTab = .radio, isPreviewMode: Bool = false) {
        self.vm = vm
        self.isPreviewMode = isPreviewMode
        self._selectedTab = State(initialValue: initialTab)
        self._selectedNRBands = State(initialValue: Set(vm.snapshot.lockedNR5GBands))
        self._selectedLTEBands = State(initialValue: Set(vm.snapshot.lockedLTEBands))
        self._passthroughEnabled = State(initialValue: vm.snapshot.isBridgeMode)
        self._passthroughLanType = State(initialValue: vm.snapshot.ipPassthroughLanType)
    }

    public var body: some View {
        ZStack {
            GlisseBackdrop()
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                GlisseContainer(spacing: 10) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(vm.t("NC03 硬件控制中心", "NC03 Hardware Control Center"))
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                Text(vm.t("直连 192.168.0.1 底层参数 · 部分设置（如锁频/桥接）可能引发短时重连", "Direct 192.168.0.1 low-level controls · Band lock or bridge changes may trigger a brief reconnect"))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            GlissePillButton(vm.t("关闭", "Close"), variant: .filled) {
                                dismiss()
                            }
                        }

                        GlisseSegmentedControl(
                            items: ControlCenterTab.allCases,
                            selection: $selectedTab
                        ) { $0.title }

                        if !vm.snapshot.isConnectedToNC03 || !vm.snapshot.isLoggedIn {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.orange)
                                Text(!vm.snapshot.isConnectedToNC03
                                     ? vm.t("未连接到 NC03 (192.168.0.1) · 请重新插拔 USB-C 线或切回 NC03 Wi-Fi", "Not connected to NC03 (192.168.0.1) · Replug USB-C cable or join NC03 Wi-Fi")
                                     : vm.t("尚未登录 NC03 · 请在「设置」中确认管理密码", "Not logged in to NC03 · Confirm admin password in Settings"))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.orange)
                                    .lineLimit(2)
                                Spacer()
                                GlissePillButton(vm.t("重试连接", "Retry"), variant: .glass) {
                                    Task { await vm.forceRefreshNow() }
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .glisseInteractiveSurface(in: RoundedRectangle(cornerRadius: 11, style: .continuous), tint: .orange)
                        }

                        if vm.isScanningBands {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .controlSize(.small)
                                Text(vm.bandScanProgressText ?? vm.t("正在扫描周边频段...", "Scanning nearby bands..."))
                                    .font(.system(size: 10.2, weight: .semibold))
                                    .foregroundStyle(GlissePalette.cyan)
                                    .lineLimit(1)
                                Spacer()
                                GlissePillButton(vm.t("停止扫描", "Stop"), variant: .destructive) {
                                    vm.stopBandScan()
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.fill)
                            .transition(.opacity)
                        } else if let busy = vm.activeControlTaskTitle {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .controlSize(.small)
                                Text(busy)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(GlissePalette.cyan)
                                    .lineLimit(1)
                                Spacer()
                                Text(vm.t("处理中", "Busy"))
                                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.fill)
                            .transition(.opacity)
                        } else if let banner = vm.toastMessage {
                            Text(banner)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(GlissePalette.cyan)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.cyan)
                                .transition(.opacity)
                        }
                    }
                }
                .zIndex(2)

                if isPreviewMode {
                    tabContentStack
                        .padding(.vertical, 4)
                } else {
                    ScrollView {
                        tabContentStack
                            .padding(.vertical, 4)
                            .disabled(vm.isControlBusy || vm.isScanningBands)
                            .opacity((vm.isControlBusy || vm.isScanningBands) ? 0.65 : 1.0)
                            .animation(.easeInOut(duration: 0.18), value: vm.isControlBusy || vm.isScanningBands)
                    }
                    .clipped()
                    .scrollIndicators(.hidden)
                }
            }
            .padding(16)
        }
        .modifier(PreviewSheetFrameModifier(width: 500, height: isPreviewMode ? nil : 550))
        .onAppear {
            syncLocalDraftsFromSnapshot()
        }
        .alert(vm.t("确认应用 IP 透传（桥接模式）？", "Apply IP Passthrough (Bridge Mode)?"), isPresented: $confirmPassthrough) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("确认并重启生效", "Apply & Reboot"), role: .destructive) {
                Task { await vm.applyIPPassthrough(enabled: passthroughEnabled, lanType: passthroughLanType) }
            }
        } message: {
            Text(vm.t(
                "切换 IP 透传模式将使 NC03 自动重启，并将公网/运营商 IP 直接透传给所选下游接口（\(passthroughLanType)）。",
                "Switching IP passthrough will automatically reboot NC03 and pass the carrier WAN IP directly to \(passthroughLanType)."
            ))
        }
        .alert(vm.t("确认重启 NC03 随身 Wi-Fi？", "Reboot NC03 Pocket Router?"), isPresented: $confirmReboot) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("立即重启", "Reboot Now"), role: .destructive) {
                Task { await vm.rebootRouter() }
            }
        } message: {
            Text(vm.t("设备将在约 30 秒内完成软重启，期间所有网络将短暂中断。", "The router will reboot within ~30s, briefly interrupting connectivity."))
        }
        .alert(
            pendingDHCPTarget
                ? vm.t("确认开启 NC03 DHCP 服务器？", "Enable NC03 DHCP Server?")
                : vm.t("确认关闭 NC03 DHCP 服务器？", "Disable NC03 DHCP Server?"),
            isPresented: $confirmDHCPToggle
        ) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("确认并重启生效", "Confirm & Reboot"), role: .destructive) {
                let target = pendingDHCPTarget
                Task { await vm.setDHCPServerEnabled(target) }
            }
        } message: {
            Text(
                pendingDHCPTarget
                    ? vm.t("开启后 NC03 将自动重启约 30 秒，并恢复为客户端分配 192.168.0.x IP 地址。", "NC03 will reboot for ~30s and resume assigning 192.168.0.x leases to clients.")
                    : vm.t("关闭后 NC03 将自动重启约 30 秒，由 Surge 或旁路由接管 DHCP；请确保 Surge DHCP 已开启或已配置静态网关 192.168.0.1。", "NC03 will reboot for ~30s so Surge or a side router can take over DHCP. Ensure Surge DHCP is active or use static gateway 192.168.0.1.")
            )
        }
    }

    @ViewBuilder
    private var tabContentStack: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch selectedTab {
            case .radio:
                radioTab
            case .power:
                powerTab
            case .link:
                linkTab
            case .system:
                systemTab
            }
        }
    }

    private func syncLocalDraftsFromSnapshot() {
        selectedNRBands = Set(vm.snapshot.lockedNR5GBands)
        selectedLTEBands = Set(vm.snapshot.lockedLTEBands)
        passthroughEnabled = vm.snapshot.isBridgeMode
        passthroughLanType = vm.snapshot.ipPassthroughLanType
    }

    // MARK: - Tab 1: 5G Band Lock & Mode
    private var radioTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("5G NR 模式与网络制式", "5G NR Mode & Network Preference"), icon: "antenna.radiowaves.left.and.right") {
                HStack {
                    Text(vm.t("5G 组网模式", "5G Architecture"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("auto", "Auto"),
                            ("nsa", vm.t("仅 NSA", "NSA Only")),
                            ("sa", vm.t("仅 SA", "SA Only"))
                        ],
                        selection: Binding(
                            get: { vm.snapshot.nr5gConfigMode.isEmpty ? "auto" : vm.snapshot.nr5gConfigMode.lowercased() },
                            set: { val in Task { await vm.updateNR5GConfigMode(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("网络制式偏好", "RAT Preference"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("5g only", vm.t("仅 5G", "5G Only")),
                            ("auto", vm.t("5G/4G 自动", "5G/4G Auto")),
                            ("4g only", vm.t("仅 4G", "4G Only"))
                        ],
                        selection: Binding(
                            get: {
                                let cur = vm.snapshot.acqOrder.lowercased()
                                if cur == "5g only" || cur == "sa" { return "5g only" }
                                if cur == "4g only" { return "4g only" }
                                return "auto"
                            },
                            set: { val in Task { await vm.updatePreferredNetworkMode(val) } }
                        )
                    )
                }
            }

            controlCard(title: vm.t("隐藏功能解锁 · 5G / 4G 频段锁定", "Hidden Feature Unlock · 5G / 4G Band Lock"), icon: "lock.shield") {
                Text(vm.t(
                    "官方网页端隐藏了此入口；当前硬件实际开放以下频段。多选后点击锁定（顶部胶囊将同步展示已锁频段），或留空一键解锁全部频段。",
                    "Hidden in the stock WebUI; the bands below are exposed by firmware. Select bands to lock (displayed in the header pill), or clear all to unlock."
                ))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        GlissePillButton(
                            vm.t("扫描周边最优 5G", "Scan Best 5G Band"),
                            icon: "dot.radiowaves.left.and.right",
                            variant: .filled,
                            isLoading: vm.isScanningBands
                        ) {
                            vm.startBandScan(scan5G: true)
                        }
                        GlissePillButton(
                            vm.t("测 4G", "Scan 4G"),
                            icon: "waveform.path.ecg",
                            variant: .glass,
                            disabled: vm.isScanningBands
                        ) {
                            vm.startBandScan(scan5G: false)
                        }
                        Spacer()
                    }
                    Text(vm.t(
                        "将依次单锁运营商常用频段并等待基带重新驻留（每频段约 8~12 秒，测完自动恢复原锁频）；锁定单一频段后顶部胶囊将实时显示该频段（如 N41 / N79）。",
                        "Probes candidate carrier bands sequentially (~8–12s each) and restores your prior lock automatically; single-band locks display live in the top pill (e.g. N41 / N79)."
                    ))
                        .font(.system(size: 9.2))
                        .foregroundStyle(.secondary.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)

                bandGridSection(
                    title: vm.t("5G NR 频段", "5G NR Bands"),
                    available: vm.snapshot.availableNR5GBands.isEmpty
                        ? ["N1", "N3", "N28", "N41", "N77", "N78", "N79"]
                        : vm.snapshot.availableNR5GBands,
                    selection: $selectedNRBands,
                    tint: GlissePalette.cyan
                )

                Divider().opacity(0.28)

                bandGridSection(
                    title: vm.t("4G LTE 频段", "4G LTE Bands"),
                    available: vm.snapshot.availableLTEBands.isEmpty
                        ? ["B1", "B3", "B5", "B8", "B38", "B41"]
                        : vm.snapshot.availableLTEBands,
                    selection: $selectedLTEBands,
                    tint: GlissePalette.indigo
                )

                if !vm.bandScanResults.isEmpty {
                    Divider().opacity(0.28)
                    bandScanRankingSection
                }

                HStack(spacing: 8) {
                    GlissePillButton(vm.t("一键全解锁", "Unlock All"), variant: .glass) {
                        selectedNRBands.removeAll()
                        selectedLTEBands.removeAll()
                        Task { await vm.unlockAllBands() }
                    }
                    Spacer()
                    let currentStatus = (vm.snapshot.lockedNR5GBands.isEmpty && vm.snapshot.lockedLTEBands.isEmpty)
                        ? vm.t("当前: 未锁频", "Current: Unlocked")
                        : vm.t("已锁: ", "Locked: ") + (vm.snapshot.lockedNR5GBands + vm.snapshot.lockedLTEBands).joined(separator: ",")
                    Text(currentStatus)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    GlissePillButton(vm.t("应用频段锁定", "Apply Band Lock"), icon: "lock.fill", variant: .filled) {
                        let nr = orderedSelection(selectedNRBands, against: vm.snapshot.availableNR5GBands)
                        let lte = orderedSelection(selectedLTEBands, against: vm.snapshot.availableLTEBands)
                        Task { await vm.applyBandLock(lteBands: lte, nr5gBands: nr) }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private var bandScanRankingSection: some View {
        let bestBand = vm.bandScanResults.first(where: { $0.isCovered })?.band
        return VStack(alignment: .leading, spacing: 6) {
            Text(vm.t("实测频段信号排行", "Measured Band Signal Ranking"))
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(GlissePalette.cyan)
                .lineLimit(1)

            ForEach(vm.bandScanResults) { item in
                let isBest = (item.band == bestBand)
                HStack(spacing: 8) {
                    Text(item.band)
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isBest ? GlissePalette.onGreen : (item.isCovered ? .primary : .secondary))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(width: 34, alignment: .leading)

                    if isBest {
                        Text(vm.t("最优推荐", "Best"))
                            .font(.system(size: 8.8, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(GlissePalette.onGreen.opacity(0.18), in: Capsule())
                            .foregroundStyle(GlissePalette.onGreen)
                    }

                    Spacer()

                    if item.isCovered {
                        let rsrpStr = item.rsrp.map { "\($0) dBm" } ?? "-- dBm"
                        let sinrStr = item.sinr.map { String(format: "SINR %.1f dB", $0) } ?? "SINR --"
                        Text("\(rsrpStr) · \(sinrStr)")
                            .font(.system(size: 9.8, weight: .medium, design: .monospaced))
                            .foregroundStyle(isBest ? .primary : .secondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    } else {
                        Text(vm.t("无覆盖", "No Signal"))
                            .font(.system(size: 9.8, design: .monospaced))
                            .foregroundStyle(.secondary.opacity(0.7))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }

                    if item.isCovered {
                        GlissePillButton(vm.t("锁此频段", "Lock"), variant: isBest ? .filled : .glass) {
                            if item.is5G {
                                selectedNRBands = [item.band]
                                selectedLTEBands.removeAll()
                            } else {
                                selectedLTEBands = [item.band]
                                selectedNRBands.removeAll()
                            }
                            Task {
                                await vm.applyBandLock(
                                    lteBands: item.is5G ? [] : [item.band],
                                    nr5gBands: item.is5G ? [item.band] : []
                                )
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func bandGridSection(
        title: String,
        available: [String],
        selection: Binding<Set<String>>,
        tint: Color
    ) -> some View {
        let bestBand = vm.bandScanResults.first(where: { $0.isCovered })?.band
        let scannedMap = Dictionary(uniqueKeysWithValues: vm.bandScanResults.map { ($0.band, $0) })

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Text(selection.wrappedValue.isEmpty ? vm.t("自动 (未锁)", "Auto (Unlocked)") : vm.t("已选 \(selection.wrappedValue.count) 个", "\(selection.wrappedValue.count) Selected"))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(selection.wrappedValue.isEmpty ? Color.secondary : tint)
                    .lineLimit(1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(available, id: \.self) { band in
                    let isSelected = selection.wrappedValue.contains(band)
                    let scanned = scannedMap[band]
                    let isBest = (band == bestBand)
                    let label = isBest ? "★ \(band)" : band
                    let chipTint: Color = isBest && !isSelected ? GlissePalette.onGreen : tint
                    let tip: String = {
                        guard let scanned else { return band }
                        if scanned.isCovered {
                            let rsrpTxt = scanned.rsrp.map { "\($0)dBm" } ?? "--"
                            let sinrTxt = scanned.sinr.map { String(format: "%.1fdB", $0) } ?? "--"
                            return "\(band) \(vm.t("实测", "Measured")): RSRP \(rsrpTxt) / SINR \(sinrTxt)"
                        }
                        return "\(band) \(vm.t("实测: 无覆盖", "Measured: No Signal"))"
                    }()

                    GlisseChoiceChip(label: label, isSelected: isSelected, tint: chipTint) {
                        if isSelected {
                            selection.wrappedValue.remove(band)
                        } else {
                            selection.wrappedValue.insert(band)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(isBest ? GlissePalette.onGreen.opacity(0.9) : Color.clear, lineWidth: 1.2)
                            .allowsHitTesting(false)
                    )
                    .opacity(scanned?.isCovered == false ? 0.45 : 1.0)
                    .help(tip)
                }
            }
        }
    }

    private func orderedSelection(_ set: Set<String>, against reference: [String]) -> [String] {
        guard !reference.isEmpty else { return set.sorted() }
        return reference.filter { set.contains($0) }
    }

    // MARK: - Tab 2: Power & Screen
    private var powerTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("电池与充电保护", "Battery & Charge Protection"), icon: "battery.100.bolt") {
                GlisseToggleRow(
                    vm.t("电池寿命保护模式", "Battery Safe-Charge Mode"),
                    subtitle: vm.t("长期插电限充，防止电池高温鼓包", "Limits charge threshold when plugged in continuously"),
                    isOn: Binding(
                        get: { vm.snapshot.batterySafeChargeEnabled },
                        set: { newVal in
                            if newVal != vm.snapshot.batterySafeChargeEnabled {
                                Task { await vm.toggleBatterySafeCharge() }
                            }
                        }
                    )
                )

                Divider().opacity(0.28)

                GlisseToggleRow(
                    vm.t("插电自动开机", "Auto Power-On with AC"),
                    subtitle: vm.t("接入电源即自动启动路由器", "Automatically boots router when USB power connects"),
                    isOn: Binding(
                        get: { vm.snapshot.acAutoStartEnabled },
                        set: { val in Task { await vm.toggleACAutoStart(val) } }
                    )
                )
            }

            controlCard(title: vm.t("功耗策略与屏幕控制", "Power Policy & Display"), icon: "display") {
                HStack {
                    Text(vm.t("电源运行策略", "Power Profile"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("normal", vm.t("标准性能", "Normal")),
                            ("eco", vm.t("ECO 省电", "ECO Saver"))
                        ],
                        selection: Binding(
                            get: { vm.snapshot.powerSavingMode },
                            set: { val in Task { await vm.updatePowerSavingMode(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("无设备自动休眠", "Idle Auto-Sleep"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("0", vm.t("永不", "Never")),
                            ("5m", "5m"),
                            ("10m", "10m"),
                            ("30m", "30m"),
                            ("60m", "60m")
                        ],
                        selection: Binding(
                            get: { vm.snapshot.autoSleepTimer },
                            set: { val in Task { await vm.updateAutoSleep(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("屏幕熄屏时间", "Screen Timeout"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("15", "15s"),
                            ("30", "30s"),
                            ("60", "60s"),
                            ("120", "120s")
                        ],
                        selection: Binding(
                            get: { vm.snapshot.lcdTurnOffSeconds },
                            set: { val in Task { await vm.updateLCDTurnOffTime(val) } }
                        )
                    )
                }
            }
        }
    }

    // MARK: - Tab 3: Wi-Fi, USB-C Tethering & IP Passthrough
    private var linkTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("Wi-Fi 射频与无线总开关", "Wi-Fi Radio & AP Recovery"), icon: "wifi") {
                HStack {
                    Text(vm.t("发射功率", "TX Power"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("20", "100%"),
                            ("10", "50%"),
                            ("7", "25%"),
                            ("4", "12%")
                        ],
                        selection: Binding(
                            get: { vm.snapshot.wifiTxPowerLevel },
                            set: { val in Task { await vm.updateWifiTxPower(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("访问隔离", "Client Isolation"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("non_isolate&disable", vm.t("关闭", "Off")),
                            ("non_isolate&enable", vm.t("禁后台", "No Admin")),
                            ("isolate&disable", vm.t("AP 隔离", "AP Isolate"))
                        ],
                        selection: Binding(
                            get: { "\(vm.snapshot.wifiApIsolate)&\(vm.snapshot.wifiPrivacySwitch)" },
                            set: { val in
                                let parts = val.split(separator: "&").map(String.init)
                                if parts.count == 2 {
                                    Task { await vm.updateWifiPrivacy(isolate: parts[0], priSwitch: parts[1]) }
                                }
                            }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("Wi-Fi 无线广播恢复", "Wi-Fi Broadcast Rescue"))
                            .font(.system(size: 11.5, weight: .medium))
                        Text(vm.t("退出 ECO 省电并强制重新启用 5GHz AP (wifi_state_0 = ap_enable)", "Exits ECO mode & forces 5GHz AP broadcast back on (wifi_state_0 = ap_enable)"))
                            .font(.system(size: 9.8))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    GlissePillButton(vm.t("强制开启 Wi-Fi", "Force Enable Wi-Fi"), icon: "wifi", variant: .filled) {
                        Task { await vm.recoverWifiNow() }
                    }
                }

                let wifiMeta: [String] = [
                    vm.snapshot.wifi5GSubFreqDisplay.isEmpty ? nil : vm.snapshot.wifi5GSubFreqDisplay,
                    vm.snapshot.wifiSecurityMode.isEmpty ? nil : vm.snapshot.wifiSecurityMode.uppercased().replacingOccurrences(of: "_", with: "/"),
                    vm.snapshot.wifiCountry.isEmpty ? nil : vm.snapshot.wifiCountry.uppercased(),
                    vm.snapshot.wifiDFSState == "NO_RADAR_DETECTED" ? vm.t("无雷达干扰", "DFS Clear") : (vm.snapshot.wifiDFSState.isEmpty ? nil : vm.snapshot.wifiDFSState)
                ].compactMap { $0 }
                if !wifiMeta.isEmpty {
                    Divider().opacity(0.28)
                    Text("\(vm.t("5GHz 参数", "5GHz Radio")): \(wifiMeta.joined(separator: " · "))")
                        .font(.system(size: 9.8, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            controlCard(title: vm.t("USB-C 直连有线共享", "USB-C Wired Tethering"), icon: "cable.connector") {
                GlisseToggleRow(
                    vm.t("启用 USB-C 网络共享", "Enable USB-C Tethering"),
                    subtitle: vm.t("原生支持数据线直连 Mac 当有线网卡（无需底座）", "Use USB-C cable directly as a wired NIC on Mac (no cradle required)"),
                    isOn: Binding(
                        get: { vm.snapshot.usbTetheringEnabled },
                        set: { val in Task { await vm.toggleUSBTethering(val) } }
                    )
                )

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("USB 控制器速率", "USB Controller Speed"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("3.0", "USB 3.0"),
                            ("2.0", "USB 2.0")
                        ],
                        selection: Binding(
                            get: { vm.snapshot.usbSpeedType },
                            set: { val in Task { await vm.updateUSBSpeedType(val) } }
                        )
                    )
                }
            }

            controlCard(title: vm.t("DHCP 服务器 & IPv6（Surge / 旁路由接管）", "DHCP Server & IPv6 (Surge / Side Router)"), icon: "server.rack") {
                GlisseToggleRow(
                    vm.t("启用 NC03 DHCP 服务器", "Enable NC03 DHCP Server"),
                    subtitle: vm.t("关闭后可将 DHCP 与网关分配权交给 Surge（旁路由模式）；修改需重启 NC03 生效", "Disable to let Surge or another side router serve DHCP & gateway leases (reboots NC03)"),
                    isOn: Binding(
                        get: { vm.snapshot.dhcpServerEnabled },
                        set: { val in
                            if val != vm.snapshot.dhcpServerEnabled {
                                pendingDHCPTarget = val
                                confirmDHCPToggle = true
                            }
                        }
                    )
                )

                Text(
                    vm.snapshot.dhcpServerEnabled
                        ? (vm.snapshot.dhcpPoolSummary.isEmpty
                           ? vm.t("当前状态: DHCP 已开启", "Status: DHCP Enabled")
                           : vm.t("当前状态: DHCP 已开启 (\(vm.snapshot.dhcpPoolSummary))", "Status: DHCP Enabled (\(vm.snapshot.dhcpPoolSummary))"))
                        : vm.t("当前状态: DHCP 已关闭（Surge / 旁路由接管模式）", "Status: DHCP Disabled (Surge / Side-Router Mode)")
                )
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(vm.snapshot.dhcpServerEnabled ? Color.secondary : Color.orange)
                .lineLimit(1)

                Divider().opacity(0.28)

                GlisseToggleRow(
                    vm.t("启用蜂窝 IPv6（IPv4/IPv6 双栈）", "Enable Cellular IPv6 (Dual-Stack)"),
                    subtitle: vm.t("关闭后将 APN 切为仅 IPv4，停止下发 IPv6 RA/DNS 以防绕过 Surge（触发短时重拨，无需重启）", "Switches APN to IPv4-only so IPv6 RA/DNS cannot bypass Surge (brief redial, no reboot)"),
                    isOn: Binding(
                        get: { vm.snapshot.ipv6Enabled },
                        set: { val in
                            if val != vm.snapshot.ipv6Enabled {
                                Task { await vm.setIPv6Enabled(val) }
                            }
                        }
                    )
                )

                Text(
                    vm.snapshot.ipv6Enabled
                        ? vm.t("当前协议: IPv4 / IPv6 双栈", "Active Protocol: IPv4 / IPv6 Dual-Stack")
                        : vm.t("当前协议: 仅 IPv4（IPv6 已关闭）", "Active Protocol: IPv4 Only (IPv6 Disabled)")
                )
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(vm.snapshot.ipv6Enabled ? Color.secondary : GlissePalette.onGreen)
                .lineLimit(1)
            }

            controlCard(title: vm.t("IP 透传（桥接模式）", "IP Passthrough (Bridge Mode)"), icon: "arrow.left.arrow.right.circle") {
                GlisseToggleRow(
                    vm.t("开启 IP 透传", "Enable IP Passthrough"),
                    subtitle: vm.t("关闭本地 NAT，直接把运营商 IP 透传给下游设备", "Disables local NAT and passes carrier IP directly to downstream host"),
                    isOn: $passthroughEnabled
                )

                HStack {
                    Text(vm.t("透传出口介质", "Passthrough Target"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("USB/Cradle", vm.t("USB / 底座", "USB / Cradle")),
                            ("WIFI", "Wi-Fi")
                        ],
                        selection: $passthroughLanType
                    )
                }

                HStack {
                    Text(vm.snapshot.isBridgeMode ? vm.t("当前状态: 已开启桥接", "Status: Bridge Active") : vm.t("当前状态: NAT 路由模式", "Status: NAT Router Mode"))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    GlissePillButton(vm.t("应用并重启生效", "Apply & Reboot"), icon: "checkmark.circle", variant: .filled) {
                        confirmPassthrough = true
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Hardware Health, Redial & System
    private var systemTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("NC03 实时硬件性能监视", "NC03 Live Hardware Telemetry"), icon: "cpu") {
                let cpu = vm.snapshot.cpuUsagePercent ?? 0
                let ramRatio = vm.snapshot.ramUsageRatio
                let ramPct = Int((ramRatio * 100.0).rounded())

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(vm.t("CPU 负载", "CPU Load"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text(vm.snapshot.cpuUsagePercent.map { "\($0)%" } ?? "--%")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                    }
                    GlisseProgressBar(
                        value: Double(min(100, max(0, cpu))) / 100.0,
                        startColor: cpu >= 80 ? .orange : GlissePalette.cyan,
                        endColor: cpu >= 80 ? .red : GlissePalette.fill
                    )
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(vm.t("内存占用", "Memory Usage"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text("\(vm.snapshot.ramUsageText) (\(ramPct)%)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                    }
                    GlisseProgressBar(
                        value: ramRatio,
                        startColor: ramRatio >= 0.9 ? .orange : GlissePalette.indigo,
                        endColor: ramRatio >= 0.9 ? .red : GlissePalette.fill
                    )
                }

                HStack {
                    Text(vm.t("活跃系统进程数", "Active Processes"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Text(vm.snapshot.processCount.map { "\($0) procs" } ?? "--")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .lineLimit(1)
                }

                let batMetrics: [String] = [
                    vm.snapshot.temperatureC.map { String(format: "%.0f°C", $0) },
                    vm.snapshot.batteryVoltageText,
                    vm.snapshot.batteryCapacityMah.map { "\($0)mAh" }
                ].compactMap { $0 }
                if !batMetrics.isEmpty {
                    HStack {
                        Text(vm.t("电池温度 / 电压 / 容量", "Battery Temp / Voltage / Cap"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text(batMetrics.joined(separator: " · "))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                    }
                }

                HStack {
                    Text(vm.t("载波聚合 (CA) 状态", "Carrier Aggregation (CA)"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Text(vm.snapshot.carrierAggregationActive ? vm.t("已激活", "Active") : vm.t("未激活", "Inactive"))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(vm.snapshot.carrierAggregationActive ? GlissePalette.onGreen : .secondary)
                        .lineLimit(1)
                }
            }

            controlCard(title: vm.t("蜂窝重拨与数据开关", "Cellular Redial & Data Controls"), icon: "arrow.triangle.2.circlepath") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("一键断网重拨（刷新公网 IP）", "One-Click Redial (New Public IP)"))
                            .font(.system(size: 11.5, weight: .medium))
                        Text(vm.t("关闭移动数据 2.5 秒后自动恢复并重测出口 IP", "Cycles cellular data off for 2.5s and re-probes exit IP"))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlissePillButton(
                        vm.isRedialing ? vm.t("重拨中...", "Redialing...") : vm.t("立即重拨", "Redial Now"),
                        icon: "arrow.clockwise",
                        variant: .filled,
                        isLoading: vm.isRedialing
                    ) {
                        Task { await vm.redialForNewIP() }
                    }
                }

                Divider().opacity(0.28)

                GlisseToggleRow(
                    vm.t("移动蜂窝数据开关", "Cellular Mobile Data"),
                    isOn: Binding(
                        get: { vm.snapshot.mobileDataEnabled },
                        set: { val in Task { await vm.toggleMobileData(val) } }
                    )
                )

                GlisseToggleRow(
                    vm.t("国际 / 跨区数据漫游", "Data Roaming"),
                    isOn: Binding(
                        get: { vm.snapshot.dataRoamingEnabled },
                        set: { val in Task { await vm.toggleDataRoaming(val) } }
                    )
                )
            }

            controlCard(title: vm.t("电源状态与系统维护", "Standby & Maintenance"), icon: "power") {
                GlisseToggleRow(
                    vm.t("快启待机模式", "Fast Boot Standby"),
                    subtitle: vm.t("启用伪关机状态以实现秒级唤醒", "Uses low-power suspend for instant wake-up"),
                    isOn: Binding(
                        get: { vm.snapshot.fastBootEnabled },
                        set: { val in Task { await vm.toggleFastBoot(val) } }
                    )
                )

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("远程软重启 NC03 路由器", "Remote Reboot NC03 Router"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    GlissePillButton(vm.t("重启设备", "Reboot"), icon: "arrow.counterclockwise", variant: .destructive) {
                        confirmReboot = true
                    }
                }
            }

            controlCard(title: vm.t("WAN 底座与运营商链路明细", "WAN & Carrier Link Details"), icon: "network") {
                copyableDetailRow(vm.t("蜂窝网卡", "WWAN Interface"), value: vm.snapshot.wanInterfaceName)
                copyableDetailRow("WAN IPv4", value: vm.snapshot.wanIP)
                copyableDetailRow(vm.t("子网掩码", "Netmask"), value: vm.snapshot.wanNetmask)
                copyableDetailRow(vm.t("默认网关", "Gateway"), value: vm.snapshot.wanGateway)
                copyableDetailRow("IPv4 DNS 1", value: vm.snapshot.wanDNS)
                copyableDetailRow("IPv4 DNS 2", value: vm.snapshot.wanDNS2)
                copyableDetailRow("IPv6 DNS 1", value: vm.snapshot.wanIPv6DNS1)
                copyableDetailRow("IPv6 DNS 2", value: vm.snapshot.wanIPv6DNS2)
                copyableDetailRow("WAN MAC", value: vm.snapshot.wanMAC)
            }

            controlCard(title: vm.t("设备硬件指纹 & eSIM", "Hardware Fingerprint & eSIM"), icon: "cpu.fill") {
                let modelLine = [vm.snapshot.manufacturer, vm.snapshot.productName, vm.snapshot.hardwareVersion]
                    .filter { !$0.isEmpty && $0 != "-" }
                    .joined(separator: " · ")
                copyableDetailRow(vm.t("设备型号", "Model"), value: modelLine.isEmpty ? vm.snapshot.productName : modelLine)
                copyableDetailRow(vm.t("固件版本", "Firmware"), value: vm.snapshot.softwareVersion)
                if !vm.snapshot.modemVersion.isEmpty {
                    copyableDetailRow(vm.t("基带版本", "Modem FW"), value: vm.snapshot.modemVersion)
                }
                if !vm.snapshot.apVersion.isEmpty {
                    copyableDetailRow(vm.t("AP 版本", "AP FW"), value: vm.snapshot.apVersion)
                }
                copyableDetailRow("IMEI", value: vm.snapshot.deviceIMEI, maskPrefix: 6, maskSuffix: 4)
                copyableDetailRow(vm.t("序列号 SN", "Serial No."), value: vm.snapshot.deviceSN, maskPrefix: 4, maskSuffix: 4)
                copyableDetailRow(vm.t("设备 MAC", "Device MAC"), value: vm.snapshot.deviceMAC)
                if !vm.snapshot.simMSISDN.isEmpty {
                    copyableDetailRow(vm.t("SIM 号码", "MSISDN"), value: vm.snapshot.simMSISDN)
                }
                if !vm.snapshot.simIMSI.isEmpty {
                    copyableDetailRow("SIM IMSI", value: vm.snapshot.simIMSI, maskPrefix: 5, maskSuffix: 4)
                }
                if !vm.snapshot.simSPN.isEmpty {
                    copyableDetailRow(vm.t("SPN 标识", "SIM SPN"), value: vm.snapshot.simSPN)
                }
                copyableDetailRow("eSIM EID", value: vm.snapshot.esimEID.isEmpty ? vm.t("未读取", "Unavailable") : vm.snapshot.esimEID, maskPrefix: 6, maskSuffix: 4)

                Divider().opacity(0.28)

                if vm.snapshot.esimProfiles.isEmpty {
                    Text(vm.t("当前未写入 eSIM 配置文件", "No eSIM profiles installed"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.snapshot.esimProfiles) { p in
                        HStack {
                            Text("\(p.id). \(p.name)")
                                .font(.system(size: 10.5, weight: p.isActive ? .semibold : .medium))
                                .lineLimit(1)
                            Spacer()
                            Text(ByteFormatter.maskedICCID(p.iccid))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            if p.isActive {
                                Text(vm.t("启用中", "Active"))
                                    .font(.system(size: 9, weight: .semibold))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(GlissePalette.onGreen.opacity(0.18), in: Capsule())
                                    .foregroundStyle(GlissePalette.onGreen)
                            }
                        }
                    }
                }
            }
        }
    }

    private func copyableDetailRow(_ title: String, value: String, maskPrefix: Int = 0, maskSuffix: Int = 0) -> some View {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let unavailableStr = vm.t("未读取", "Unavailable")
        let displayVal: String = {
            guard !trimmed.isEmpty, trimmed != "-", trimmed != "未读取", trimmed != "Unavailable" else {
                return trimmed.isEmpty ? "-" : (trimmed == "未读取" ? unavailableStr : trimmed)
            }
            if maskPrefix > 0 && maskSuffix > 0 && trimmed.count > (maskPrefix + maskSuffix + 2) {
                return "\(trimmed.prefix(maskPrefix))••••\(trimmed.suffix(maskSuffix))"
            }
            return trimmed
        }()
        return Button {
            guard !trimmed.isEmpty, trimmed != "-", trimmed != "未读取", trimmed != "Unavailable" else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(trimmed, forType: .string)
            vm.showToast(vm.t("已复制 \(title): \(trimmed)", "Copied \(title): \(trimmed)"))
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(displayVal)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .lineLimit(1)
                    .textSelection(.enabled)
            }
        }
        .buttonStyle(.plain)
        .help(vm.t("点击复制完整 \(title)", "Click to copy \(title)"))
    }

    private func controlCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(GlissePalette.cyan)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glisseCard(cornerRadius: 16, padding: 13)
    }
}

private struct PreviewSheetFrameModifier: ViewModifier {
    let width: CGFloat
    let height: CGFloat?

    func body(content: Content) -> some View {
        if let height {
            content.frame(width: width, height: height)
        } else {
            content.frame(width: width).fixedSize(horizontal: false, vertical: true)
        }
    }
}
