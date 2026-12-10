import SwiftUI
import UIKit

public enum IOSControlCenterTab: String, CaseIterable, Identifiable {
    case radio  = "5G 锁频/制式"
    case power  = "电源/屏幕"
    case link   = "Wi-Fi/USB/桥接"
    case system = "硬件/重拨/系统"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .radio:  return L10n.t("5G 锁频", "5G Band")
        case .power:  return L10n.t("电源屏幕", "Power")
        case .link:   return L10n.t("无线桥接", "Wi-Fi/USB")
        case .system: return L10n.t("硬件重拨", "System")
        }
    }
}

public struct IOSControlCenterView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @Binding public var selectedTab: IOSControlCenterTab
    public var isWideLayout: Bool = false
    public var bandGridColumns: Int = 5
    public var bottomInset: CGFloat = 24

    @State private var selectedNRBands: Set<String> = []
    @State private var selectedLTEBands: Set<String> = []
    @State private var passthroughEnabled: Bool = false
    @State private var passthroughLanType: String = "USB/Cradle"
    @State private var confirmPassthrough: Bool = false
    @State private var confirmReboot: Bool = false
    @State private var confirmDHCPToggle: Bool = false
    @State private var pendingDHCPTarget: Bool = false

    public init(
        vm: IOSDashboardViewModel,
        selectedTab: Binding<IOSControlCenterTab> = .constant(.radio),
        isWideLayout: Bool = false,
        bandGridColumns: Int = 5,
        bottomInset: CGFloat = 24
    ) {
        self.vm = vm
        self._selectedTab = selectedTab
        self.isWideLayout = isWideLayout
        self.bandGridColumns = bandGridColumns
        self.bottomInset = bottomInset
        self._selectedNRBands = State(initialValue: Set(vm.snapshot.lockedNR5GBands))
        self._selectedLTEBands = State(initialValue: Set(vm.snapshot.lockedLTEBands))
        self._passthroughEnabled = State(initialValue: vm.snapshot.isBridgeMode)
        self._passthroughLanType = State(initialValue: vm.snapshot.ipPassthroughLanType)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("NC03 硬件控制中心", "NC03 Hardware Control Center"))
                            .font(.system(size: isWideLayout ? 17 : 18, weight: .bold, design: .rounded))
                        Text(vm.t("直连 192.168.0.1 底层参数 · 锁频/桥接可能触发短时重连", "Direct 192.168.0.1 low-level controls"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                GlisseIOSSegmentedControl(
                    items: IOSControlCenterTab.allCases,
                    selection: $selectedTab
                ) { $0.title }

                if !vm.snapshot.isConnectedToNC03 || !vm.snapshot.isLoggedIn {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(!vm.snapshot.isConnectedToNC03
                             ? vm.t("未连接到 NC03 (192.168.0.1) · 请连接 NC03 热点或打开「设置」开启演示模式", "Not connected to NC03 (192.168.0.1)")
                             : vm.t("尚未登录 NC03 · 请在「设置」确认管理密码", "Confirm admin password in Settings"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        GlisseIOSPillButton(vm.t("重试", "Retry"), variant: .glass) {
                            Task { await vm.forceRefreshNow() }
                        }
                    }
                    .padding(10)
                    .glisseInteractiveSurface(in: RoundedRectangle(cornerRadius: 12, style: .continuous), tint: .orange)
                }

                if vm.isScanningBands {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small).tint(GlissePalette.cyan)
                        Text(vm.bandScanProgressText ?? vm.t("正在扫描周边频段...", "Scanning nearby bands..."))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan)
                            .lineLimit(1)
                        Spacer()
                        GlisseIOSPillButton(vm.t("停止", "Stop"), variant: .destructive) {
                            vm.stopBandScan()
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.fill)
                } else if let busy = vm.activeControlTaskTitle {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small).tint(GlissePalette.cyan)
                        Text(busy)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.fill)
                } else if let banner = vm.toastMessage {
                    Text(banner)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(GlissePalette.cyan)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .glisseInteractiveSurface(in: Capsule(), tint: GlissePalette.cyan)
                }
            }
            .padding(.horizontal, isWideLayout ? 4 : 18)
            .padding(.top, isWideLayout ? 7 : 12)

            ScrollView {
                GlisseIOSContainer(spacing: 12) {
                    VStack(alignment: .leading, spacing: 12) {
                        switch selectedTab {
                        case .radio:  radioTab
                        case .power:  powerTab
                        case .link:   linkTab
                        case .system: systemTab
                        }
                    }
                    .padding(.horizontal, isWideLayout ? 4 : 18)
                    .padding(.top, 6)
                    .padding(.bottom, bottomInset)
                    .disabled(vm.isControlBusy || vm.isScanningBands)
                    .opacity((vm.isControlBusy || vm.isScanningBands) ? 0.68 : 1.0)
                }
            }
        }
        .onAppear {
            selectedNRBands = Set(vm.snapshot.lockedNR5GBands)
            selectedLTEBands = Set(vm.snapshot.lockedLTEBands)
            passthroughEnabled = vm.snapshot.isBridgeMode
            passthroughLanType = vm.snapshot.ipPassthroughLanType
        }
        .onChange(of: vm.snapshot.lockedNR5GBands) { _, newVal in
            if !vm.isScanningBands && !vm.isControlBusy {
                selectedNRBands = Set(newVal)
            }
        }
        .onChange(of: vm.snapshot.lockedLTEBands) { _, newVal in
            if !vm.isScanningBands && !vm.isControlBusy {
                selectedLTEBands = Set(newVal)
            }
        }
        .alert(vm.t("确认应用 IP 透传（桥接模式）？", "Apply IP Passthrough (Bridge)?"), isPresented: $confirmPassthrough) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("确认并重启", "Apply & Reboot"), role: .destructive) {
                Task { await vm.applyIPPassthrough(enabled: passthroughEnabled, lanType: passthroughLanType) }
            }
        } message: {
            Text(vm.t("切换 IP 透传模式将使 NC03 自动重启，并将运营商 IP 透传给 \(passthroughLanType)。", "NC03 will reboot and pass carrier IP to \(passthroughLanType)."))
        }
        .alert(vm.t("确认重启 NC03 随身 Wi-Fi？", "Reboot NC03 Router?"), isPresented: $confirmReboot) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("立即重启", "Reboot"), role: .destructive) {
                Task { await vm.rebootRouter() }
            }
        } message: {
            Text(vm.t("设备将在约 30 秒内完成软重启，期间网络短暂中断。", "Router will reboot in ~30s."))
        }
        .alert(
            pendingDHCPTarget
                ? vm.t("确认开启 NC03 DHCP 服务器？", "Enable NC03 DHCP Server?")
                : vm.t("确认关闭 NC03 DHCP 服务器？", "Disable NC03 DHCP Server?"),
            isPresented: $confirmDHCPToggle
        ) {
            Button(vm.t("取消", "Cancel"), role: .cancel) {}
            Button(vm.t("确认并重启", "Confirm & Reboot"), role: .destructive) {
                let target = pendingDHCPTarget
                Task { await vm.setDHCPServerEnabled(target) }
            }
        } message: {
            Text(
                pendingDHCPTarget
                    ? vm.t("开启后 NC03 将自动重启约 30 秒，并恢复分配 192.168.0.x 地址。", "NC03 will reboot for ~30s and resume assigning 192.168.0.x leases.")
                    : vm.t("关闭后 NC03 将自动重启约 30 秒，由 Surge 或旁路由接管 DHCP；请确保已开启 Surge DHCP 或已设置静态网关 192.168.0.1。", "NC03 will reboot for ~30s so Surge or a side router can take over DHCP. Ensure Surge DHCP is running or use static gateway 192.168.0.1.")
            )
        }
    }

    // MARK: - Tab 1: Radio
    private var radioTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("5G NR 模式与网络制式", "5G NR Mode & RAT"), icon: "antenna.radiowaves.left.and.right") {
                HStack {
                    Text(vm.t("5G 组网模式", "5G Mode"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [
                            ("auto", "Auto"),
                            ("nsa", vm.t("仅 NSA", "NSA")),
                            ("sa", vm.t("仅 SA", "SA"))
                        ],
                        selection: Binding(
                            get: { vm.snapshot.nr5gConfigMode.isEmpty ? "auto" : vm.snapshot.nr5gConfigMode.lowercased() },
                            set: { val in Task { await vm.updateNR5GConfigMode(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("制式偏好", "RAT Mode"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [
                            ("5g only", vm.t("仅 5G", "5G Only")),
                            ("auto", vm.t("5G/4G", "Auto")),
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

            controlCard(title: vm.t("隐藏功能解锁 · 5G / 4G 锁频", "Hidden 5G / 4G Band Lock"), icon: "lock.shield") {
                Text(vm.t(
                    "解锁官方网页端隐藏的锁频入口；支持一键扫描周边最强 5G/4G 频段并自动恢复原设置。",
                    "Exposes stock-hidden band lock; scans nearby bands for peak RSRP/SINR."
                ))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    GlisseIOSPillButton(
                        vm.t("扫描最优 5G", "Scan Best 5G"),
                        icon: "dot.radiowaves.left.and.right",
                        variant: .filled,
                        isLoading: vm.isScanningBands
                    ) {
                        vm.startBandScan(scan5G: true)
                    }
                    GlisseIOSPillButton(
                        vm.t("测 4G", "Scan 4G"),
                        icon: "waveform.path.ecg",
                        variant: .glass,
                        disabled: vm.isScanningBands
                    ) {
                        vm.startBandScan(scan5G: false)
                    }
                    Spacer()
                }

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

                let isLocked = !vm.snapshot.lockedNR5GBands.isEmpty || !vm.snapshot.lockedLTEBands.isEmpty
                let statusTxt = isLocked
                    ? vm.t("当前锁定: ", "Locked: ") + (vm.snapshot.lockedNR5GBands + vm.snapshot.lockedLTEBands).joined(separator: ",")
                    : vm.t("当前状态: 未锁频 (自动)", "Status: Unlocked (Auto)")

                VStack(alignment: .leading, spacing: 8) {
                    Text(statusTxt)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(isLocked ? GlissePalette.cyan : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    HStack(spacing: 8) {
                        GlisseIOSPillButton(vm.t("全解锁", "Unlock All"), variant: .glass) {
                            selectedNRBands.removeAll()
                            selectedLTEBands.removeAll()
                            Task { await vm.unlockAllBands() }
                        }
                        Spacer()
                        GlisseIOSPillButton(vm.t("应用锁定", "Apply Lock"), icon: "lock.fill", variant: .filled) {
                            let nr = orderedSelection(selectedNRBands, against: vm.snapshot.availableNR5GBands)
                            let lte = orderedSelection(selectedLTEBands, against: vm.snapshot.availableLTEBands)
                            Task { await vm.applyBandLock(lteBands: lte, nr5gBands: nr) }
                        }
                    }
                }
            }
        }
    }

    private var bandScanRankingSection: some View {
        let bestBand = vm.bandScanResults.first(where: { $0.isCovered })?.band
        return VStack(alignment: .leading, spacing: 8) {
            Text(vm.t("实测频段信号排行", "Measured Band Ranking"))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(GlissePalette.cyan)

            ForEach(vm.bandScanResults) { item in
                let isBest = (item.band == bestBand)
                HStack(spacing: 8) {
                    Text(item.band)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(isBest ? GlissePalette.onGreen : (item.isCovered ? .white : .secondary))
                        .frame(width: 38, alignment: .leading)

                    if isBest {
                        Text(vm.t("最优", "Best"))
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(GlissePalette.onGreen.opacity(0.18), in: Capsule())
                            .foregroundStyle(GlissePalette.onGreen)
                    }

                    Spacer()

                    if item.isCovered {
                        let rsrpStr = item.rsrp.map { "\($0)dBm" } ?? "--"
                        let sinrStr = item.sinr.map { String(format: "%.1fdB", $0) } ?? "--"
                        Text("\(rsrpStr) · SINR \(sinrStr)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(isBest ? .white : .secondary)
                            .lineLimit(1)
                    } else {
                        Text(vm.t("无覆盖", "No Signal"))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    if item.isCovered {
                        GlisseIOSPillButton(vm.t("锁定", "Lock"), variant: isBest ? .filled : .glass) {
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
        let cols = max(4, bandGridColumns)
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(selection.wrappedValue.isEmpty ? vm.t("自动 (未锁)", "Auto") : vm.t("已选 \(selection.wrappedValue.count) 个", "\(selection.wrappedValue.count) Sel"))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(selection.wrappedValue.isEmpty ? Color.secondary : tint)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: cols), spacing: 6) {
                ForEach(available, id: \.self) { band in
                    let isSelected = selection.wrappedValue.contains(band)
                    let isBest = (band == bestBand)
                    let label = isBest ? "★ \(band)" : band
                    let chipTint: Color = isBest && !isSelected ? GlissePalette.onGreen : tint
                    GlisseIOSChoiceChip(label: label, isSelected: isSelected, tint: chipTint) {
                        if isSelected {
                            selection.wrappedValue.remove(band)
                        } else {
                            selection.wrappedValue.insert(band)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isBest ? GlissePalette.onGreen.opacity(0.9) : Color.clear, lineWidth: 1.2)
                            .allowsHitTesting(false)
                    )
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
                GlisseIOSToggleRow(
                    vm.t("电池寿命保护模式", "Battery Safe-Charge Mode"),
                    subtitle: vm.t("长期插电限充，防止电池高温鼓包", "Limits full charge during continuous USB power"),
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

                GlisseIOSToggleRow(
                    vm.t("插电自动开机", "Auto Power-On with AC"),
                    subtitle: vm.t("接入电源即自动启动路由器", "Auto boots router when external power connects"),
                    isOn: Binding(
                        get: { vm.snapshot.acAutoStartEnabled },
                        set: { val in Task { await vm.toggleACAutoStart(val) } }
                    )
                )
            }

            controlCard(title: vm.t("功耗策略与屏幕控制", "Power Policy & Screen"), icon: "display") {
                HStack {
                    Text(vm.t("电源运行策略", "Power Profile"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("normal", vm.t("标准性能", "Normal")), ("eco", vm.t("ECO 省电", "ECO"))],
                        selection: Binding(
                            get: { vm.snapshot.powerSavingMode },
                            set: { val in Task { await vm.updatePowerSavingMode(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("无设备休眠", "Auto Sleep"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("0", vm.t("永不", "Never")), ("5m", "5m"), ("10m", "10m"), ("30m", "30m")],
                        selection: Binding(
                            get: { vm.snapshot.autoSleepTimer },
                            set: { val in Task { await vm.updateAutoSleep(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("屏幕熄屏时间", "LCD Timeout"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("15", "15s"), ("30", "30s"), ("60", "60s"), ("120", "120s")],
                        selection: Binding(
                            get: { vm.snapshot.lcdTurnOffSeconds },
                            set: { val in Task { await vm.updateLCDTurnOffTime(val) } }
                        )
                    )
                }
            }
        }
    }

    // MARK: - Tab 3: Wi-Fi / USB / Bridge
    private var linkTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("Wi-Fi 射频与无线救回", "Wi-Fi Radio & AP Rescue"), icon: "wifi") {
                HStack {
                    Text(vm.t("发射功率", "TX Power"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("20", "100%"), ("10", "50%"), ("7", "25%"), ("4", "12%")],
                        selection: Binding(
                            get: { vm.snapshot.wifiTxPowerLevel },
                            set: { val in Task { await vm.updateWifiTxPower(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("访问隔离", "Isolation"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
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
                            .font(.system(size: 13, weight: .medium))
                        Text(vm.t("退出 ECO 省电并强制启用 5GHz AP", "Exits ECO mode & forces 5GHz AP back on"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlisseIOSPillButton(vm.t("强制开启", "Enable AP"), icon: "wifi", variant: .filled) {
                        Task { await vm.recoverWifiNow() }
                    }
                }
            }

            controlCard(title: vm.t("USB-C 直连有线共享", "USB-C Wired Tethering"), icon: "cable.connector") {
                GlisseIOSToggleRow(
                    vm.t("启用 USB-C 网络共享", "Enable USB-C Tethering"),
                    subtitle: vm.t("支持数据线直连电脑或手机当有线网卡", "Use USB-C cable directly as a wired NIC"),
                    isOn: Binding(
                        get: { vm.snapshot.usbTetheringEnabled },
                        set: { val in Task { await vm.toggleUSBTethering(val) } }
                    )
                )

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("USB 控制器速率", "USB Speed"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("3.0", "USB 3.0"), ("2.0", "USB 2.0")],
                        selection: Binding(
                            get: { vm.snapshot.usbSpeedType },
                            set: { val in Task { await vm.updateUSBSpeedType(val) } }
                        )
                    )
                }
            }

            controlCard(title: vm.t("DHCP 服务器 & IPv6（Surge / 旁路由接管）", "DHCP Server & IPv6 (Surge / Side Router)"), icon: "server.rack") {
                GlisseIOSToggleRow(
                    vm.t("启用 NC03 DHCP 服务器", "Enable NC03 DHCP Server"),
                    subtitle: vm.t("关闭后可交给 Surge 或旁路由分配网关与 DHCP（需重启 NC03）", "Disable to let Surge or a side router take over DHCP & gateway (reboots NC03)"),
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
                           ? vm.t("状态: DHCP 已开启", "Status: DHCP Enabled")
                           : vm.t("状态: DHCP 已开启 (\(vm.snapshot.dhcpPoolSummary))", "Status: DHCP Enabled (\(vm.snapshot.dhcpPoolSummary))"))
                        : vm.t("状态: DHCP 已关闭（Surge / 旁路由接管模式）", "Status: DHCP Disabled (Side-Router Mode)")
                )
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(vm.snapshot.dhcpServerEnabled ? Color.secondary : Color.orange)
                .lineLimit(1)

                Divider().opacity(0.28)

                GlisseIOSToggleRow(
                    vm.t("启用蜂窝 IPv6（IPv4/IPv6 双栈）", "Enable Cellular IPv6 (Dual-Stack)"),
                    subtitle: vm.t("关闭后将 APN 切为仅 IPv4，防止 IPv6 DNS 绕过 Surge（短时重拨，无需重启）", "Switches APN to IPv4-only so IPv6 DNS cannot bypass Surge (brief redial, no reboot)"),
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
                        ? vm.t("协议: IPv4 / IPv6 双栈", "Protocol: IPv4 / IPv6 Dual-Stack")
                        : vm.t("协议: 仅 IPv4（IPv6 已关闭）", "Protocol: IPv4 Only (IPv6 Disabled)")
                )
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(vm.snapshot.ipv6Enabled ? Color.secondary : GlissePalette.onGreen)
                .lineLimit(1)
            }

            controlCard(title: vm.t("IP 透传（桥接模式）", "IP Passthrough (Bridge)"), icon: "arrow.left.arrow.right.circle") {
                GlisseIOSToggleRow(
                    vm.t("开启 IP 透传", "Enable IP Passthrough"),
                    subtitle: vm.t("关闭本地 NAT，直接把运营商 IP 透传给下游设备", "Passes carrier IP directly to downstream device"),
                    isOn: $passthroughEnabled
                )

                HStack {
                    Text(vm.t("出口介质", "Target"))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 6)
                    GlisseIOSOptionStrip(
                        options: [("USB/Cradle", vm.t("USB / 底座", "USB / Cradle")), ("WIFI", "Wi-Fi")],
                        selection: $passthroughLanType
                    )
                }

                HStack {
                    Text(vm.snapshot.isBridgeMode ? vm.t("状态: 桥接已开", "Status: Bridge") : vm.t("状态: NAT 路由", "Status: NAT"))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    GlisseIOSPillButton(vm.t("应用并重启", "Apply & Reboot"), icon: "checkmark.circle", variant: .filled) {
                        confirmPassthrough = true
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Hardware, Redial & System
    private var systemTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: vm.t("NC03 实时硬件性能监视", "NC03 Live Hardware Telemetry"), icon: "cpu") {
                let cpu = vm.snapshot.cpuUsagePercent ?? 0
                let ramRatio = vm.snapshot.ramUsageRatio
                let ramPct = Int((ramRatio * 100.0).rounded())

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(vm.t("CPU 负载", "CPU Load"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(vm.snapshot.cpuUsagePercent.map { "\($0)%" } ?? "--%")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    }
                    GlisseIOSProgressBar(
                        value: Double(min(100, max(0, cpu))) / 100.0,
                        startColor: cpu >= 80 ? .orange : GlissePalette.cyan,
                        endColor: cpu >= 80 ? .red : GlissePalette.fill
                    )
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(vm.t("内存占用", "Memory Usage"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(vm.snapshot.ramUsageText) (\(ramPct)%)")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    }
                    GlisseIOSProgressBar(
                        value: ramRatio,
                        startColor: ramRatio >= 0.9 ? .orange : GlissePalette.indigo,
                        endColor: ramRatio >= 0.9 ? .red : GlissePalette.fill
                    )
                }

                HStack {
                    Text(vm.t("载波聚合 (CA)", "Carrier Aggregation (CA)"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(vm.snapshot.carrierAggregationActive ? vm.t("已激活", "Active") : vm.t("未激活", "Inactive"))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(vm.snapshot.carrierAggregationActive ? GlissePalette.onGreen : .secondary)
                }
            }

            controlCard(title: vm.t("蜂窝重拨与数据开关", "Cellular Redial & Data"), icon: "arrow.triangle.2.circlepath") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("一键断网重拨（刷新公网 IP）", "One-Click Redial (New Public IP)"))
                            .font(.system(size: 13, weight: .medium))
                        Text(vm.t("断开数据 2.5 秒后自动恢复并重测出口 IP", "Cycles data off 2.5s and refreshes public IP"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlisseIOSPillButton(
                        vm.isRedialing ? vm.t("重拨中...", "Redialing") : vm.t("立即重拨", "Redial"),
                        icon: "arrow.clockwise",
                        variant: .filled,
                        isLoading: vm.isRedialing
                    ) {
                        Task { await vm.redialForNewIP() }
                    }
                }

                Divider().opacity(0.28)

                GlisseIOSToggleRow(
                    vm.t("移动蜂窝数据开关", "Cellular Mobile Data"),
                    isOn: Binding(
                        get: { vm.snapshot.mobileDataEnabled },
                        set: { val in Task { await vm.toggleMobileData(val) } }
                    )
                )

                GlisseIOSToggleRow(
                    vm.t("国际 / 跨区数据漫游", "Data Roaming"),
                    isOn: Binding(
                        get: { vm.snapshot.dataRoamingEnabled },
                        set: { val in Task { await vm.toggleDataRoaming(val) } }
                    )
                )
            }

            controlCard(title: vm.t("电源维护与设备重启", "Standby & Reboot"), icon: "power") {
                GlisseIOSToggleRow(
                    vm.t("快启待机模式", "Fast Boot Standby"),
                    subtitle: vm.t("启用低功耗假关机以秒级唤醒", "Low-power suspend for quick wake"),
                    isOn: Binding(
                        get: { vm.snapshot.fastBootEnabled },
                        set: { val in Task { await vm.toggleFastBoot(val) } }
                    )
                )

                Divider().opacity(0.28)

                HStack {
                    Text(vm.t("远程软重启 NC03", "Remote Reboot NC03"))
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    GlisseIOSPillButton(vm.t("重启设备", "Reboot"), icon: "arrow.counterclockwise", variant: .destructive) {
                        confirmReboot = true
                    }
                }
            }

            controlCard(title: vm.t("WAN 链路 & 硬件指纹", "WAN Link & Hardware Info"), icon: "network") {
                copyableDetailRow(vm.t("蜂窝网卡", "WWAN Interface"), value: vm.snapshot.wanInterfaceName)
                copyableDetailRow("WAN IPv4", value: vm.snapshot.wanIP)
                copyableDetailRow(vm.t("默认网关", "Gateway"), value: vm.snapshot.wanGateway)
                copyableDetailRow("IMEI", value: vm.snapshot.deviceIMEI, maskPrefix: 6, maskSuffix: 4)
                copyableDetailRow(vm.t("序列号 SN", "Serial No."), value: vm.snapshot.deviceSN, maskPrefix: 4, maskSuffix: 4)
                copyableDetailRow(vm.t("固件版本", "Firmware"), value: vm.snapshot.softwareVersion)
            }
        }
    }

    private func copyableDetailRow(_ title: String, value: String, maskPrefix: Int = 0, maskSuffix: Int = 0) -> some View {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayVal: String = {
            guard !trimmed.isEmpty, trimmed != "-" else { return "-" }
            if maskPrefix > 0 && maskSuffix > 0 && trimmed.count > (maskPrefix + maskSuffix + 2) {
                return "\(trimmed.prefix(maskPrefix))••••\(trimmed.suffix(maskSuffix))"
            }
            return trimmed
        }()
        return Button {
            guard !trimmed.isEmpty, trimmed != "-" else { return }
            Haptics.tap()
            UIPasteboard.general.string = trimmed
            vm.showToast(vm.t("已复制 \(title): \(trimmed)", "Copied \(title): \(trimmed)"))
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(displayVal)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }

    private func controlCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(title, systemImage: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(GlissePalette.cyan)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glisseIOSCard(cornerRadius: 18, padding: 14)
    }
}
