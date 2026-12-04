import SwiftUI

public enum ControlCenterTab: String, CaseIterable, Identifiable {
    case radio  = "5G 锁频/制式"
    case power  = "电源/屏幕"
    case link   = "Wi-Fi/USB/桥接"
    case system = "硬件/重拨/系统"

    public var id: String { rawValue }
}

public struct ControlCenterSheet: View {
    @ObservedObject var vm: DashboardViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: ControlCenterTab

    // Local editable state for Band Lock & IP Passthrough
    @State private var selectedNRBands: Set<String> = []
    @State private var selectedLTEBands: Set<String> = []
    @State private var passthroughEnabled: Bool = false
    @State private var passthroughLanType: String = "USB/Cradle"

    // Confirmation dialogs for disruptive actions
    @State private var confirmPassthrough: Bool = false
    @State private var confirmReboot: Bool = false

    public init(vm: DashboardViewModel, initialTab: ControlCenterTab = .radio) {
        self.vm = vm
        self._selectedTab = State(initialValue: initialTab)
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
                                Text("NC03 硬件控制中心")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                Text("直连 192.168.0.1 底层参数 · 部分设置（如锁频/桥接）可能引发短时重连")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            GlissePillButton("关闭", variant: .filled) {
                                dismiss()
                            }
                        }

                        GlisseSegmentedControl(
                            items: ControlCenterTab.allCases,
                            selection: $selectedTab
                        ) { $0.rawValue }

                        if !vm.snapshot.isConnectedToNC03 || !vm.snapshot.isLoggedIn {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.orange)
                                Text(!vm.snapshot.isConnectedToNC03
                                     ? "未连接到 NC03 (192.168.0.1) · 请重新插拔 USB-C 线或切回 NC03 Wi-Fi"
                                     : "尚未登录 NC03 · 请在「设置」中确认管理密码")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.orange)
                                    .lineLimit(2)
                                Spacer()
                                GlissePillButton("重试连接", variant: .glass) {
                                    Task { await vm.forceRefreshNow() }
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .glisseInteractiveSurface(in: RoundedRectangle(cornerRadius: 11, style: .continuous), tint: .orange)
                        }

                        if let banner = vm.toastMessage {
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

                ScrollView {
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
                    .padding(.vertical, 4)
                }
                .clipped()
                .scrollIndicators(.hidden)
            }
            .padding(16)
        }
        .frame(width: 500, height: 550)
        .onAppear {
            syncLocalDraftsFromSnapshot()
        }
        .alert("确认应用 IP 透传（桥接模式）？", isPresented: $confirmPassthrough) {
            Button("取消", role: .cancel) {}
            Button("确认并重启生效", role: .destructive) {
                Task { await vm.applyIPPassthrough(enabled: passthroughEnabled, lanType: passthroughLanType) }
            }
        } message: {
            Text("切换 IP 透传模式将使 NC03 自动重启，并将公网/运营商 IP 直接透传给所选下游接口（\(passthroughLanType)）。")
        }
        .alert("确认重启 NC03 随身 Wi-Fi？", isPresented: $confirmReboot) {
            Button("取消", role: .cancel) {}
            Button("立即重启", role: .destructive) {
                Task { await vm.rebootRouter() }
            }
        } message: {
            Text("设备将在约 30 秒内完成软重启，期间所有网络将短暂中断。")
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
            controlCard(title: "5G NR 模式与网络制式", icon: "antenna.radiowaves.left.and.right") {
                HStack {
                    Text("5G 组网模式")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("auto", "Auto"),
                            ("nsa", "仅 NSA"),
                            ("sa", "仅 SA")
                        ],
                        selection: Binding(
                            get: { vm.snapshot.nr5gConfigMode.isEmpty ? "auto" : vm.snapshot.nr5gConfigMode.lowercased() },
                            set: { val in Task { await vm.updateNR5GConfigMode(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text("网络制式偏好")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    let acqOpts = vm.snapshot.acqOrderOptions.map { (value: $0.lowercased(), label: acqOrderLabel($0)) }
                    GlisseOptionStrip(
                        options: acqOpts,
                        selection: Binding(
                            get: { vm.snapshot.acqOrder.isEmpty ? "auto" : vm.snapshot.acqOrder.lowercased() },
                            set: { val in Task { await vm.updatePreferredNetworkMode(val) } }
                        )
                    )
                }
            }

            controlCard(title: "隐藏功能解锁 · 5G / 4G 频段锁定", icon: "lock.shield") {
                Text("官方网页端隐藏了此入口；当前硬件实际开放以下频段。多选后点击锁定（顶部胶囊将同步展示已锁频段），或留空一键解锁全部频段。")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)

                bandGridSection(
                    title: "5G NR 频段",
                    available: vm.snapshot.availableNR5GBands.isEmpty
                        ? ["N1", "N3", "N28", "N41", "N77", "N78", "N79"]
                        : vm.snapshot.availableNR5GBands,
                    selection: $selectedNRBands,
                    tint: GlissePalette.cyan
                )

                Divider().opacity(0.28)

                bandGridSection(
                    title: "4G LTE 频段",
                    available: vm.snapshot.availableLTEBands.isEmpty
                        ? ["B1", "B3", "B5", "B8", "B38", "B41"]
                        : vm.snapshot.availableLTEBands,
                    selection: $selectedLTEBands,
                    tint: GlissePalette.indigo
                )

                HStack(spacing: 8) {
                    GlissePillButton("一键全解锁", variant: .glass) {
                        selectedNRBands.removeAll()
                        selectedLTEBands.removeAll()
                        Task { await vm.unlockAllBands() }
                    }
                    Spacer()
                    let currentStatus = (vm.snapshot.lockedNR5GBands.isEmpty && vm.snapshot.lockedLTEBands.isEmpty)
                        ? "当前: 未锁频"
                        : "已锁: \((vm.snapshot.lockedNR5GBands + vm.snapshot.lockedLTEBands).joined(separator: ","))"
                    Text(currentStatus)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    GlissePillButton("应用频段锁定", icon: "lock.fill", variant: .filled) {
                        let nr = orderedSelection(selectedNRBands, against: vm.snapshot.availableNR5GBands)
                        let lte = orderedSelection(selectedLTEBands, against: vm.snapshot.availableLTEBands)
                        Task { await vm.applyBandLock(lteBands: lte, nr5gBands: nr) }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private func bandGridSection(
        title: String,
        available: [String],
        selection: Binding<Set<String>>,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                Spacer()
                Text(selection.wrappedValue.isEmpty ? "自动 (未锁)" : "已选 \(selection.wrappedValue.count) 个")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(selection.wrappedValue.isEmpty ? Color.secondary : tint)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(available, id: \.self) { band in
                    let isSelected = selection.wrappedValue.contains(band)
                    GlisseChoiceChip(label: band, isSelected: isSelected, tint: tint) {
                        if isSelected {
                            selection.wrappedValue.remove(band)
                        } else {
                            selection.wrappedValue.insert(band)
                        }
                    }
                }
            }
        }
    }

    private func orderedSelection(_ set: Set<String>, against reference: [String]) -> [String] {
        guard !reference.isEmpty else { return set.sorted() }
        return reference.filter { set.contains($0) }
    }

    private func acqOrderLabel(_ raw: String) -> String {
        switch raw.lowercased() {
        case "auto":    return "5G/4G 自动"
        case "4g only": return "仅 4G"
        case "5g only": return "仅 5G"
        default:        return raw
        }
    }

    // MARK: - Tab 2: Power & Screen
    private var powerTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: "电池与充电保护", icon: "battery.100.bolt") {
                GlisseToggleRow(
                    "电池寿命保护模式",
                    subtitle: "长期插电限充，防止电池高温鼓包",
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
                    "插电自动开机",
                    subtitle: "接入电源即自动启动路由器",
                    isOn: Binding(
                        get: { vm.snapshot.acAutoStartEnabled },
                        set: { val in Task { await vm.toggleACAutoStart(val) } }
                    )
                )
            }

            controlCard(title: "功耗策略与屏幕控制", icon: "display") {
                HStack {
                    Text("电源运行策略")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("normal", "标准性能"),
                            ("eco", "ECO 省电")
                        ],
                        selection: Binding(
                            get: { vm.snapshot.powerSavingMode },
                            set: { val in Task { await vm.updatePowerSavingMode(val) } }
                        )
                    )
                }

                Divider().opacity(0.28)

                HStack {
                    Text("无设备自动休眠")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("0", "永不"),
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
                    Text("屏幕熄屏时间")
                        .font(.system(size: 11.5, weight: .medium))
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
            controlCard(title: "Wi-Fi 射频与无线总开关", icon: "wifi") {
                HStack {
                    Text("发射功率")
                        .font(.system(size: 11.5, weight: .medium))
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
                    Text("访问隔离")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("non_isolate&disable", "关闭"),
                            ("non_isolate&enable", "禁后台"),
                            ("isolate&disable", "AP 隔离")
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
                        Text("Wi-Fi 无线广播恢复")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("退出 ECO 省电并强制重新启用 5GHz AP (wifi_state_0 = ap_enable)")
                            .font(.system(size: 9.8))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlissePillButton("强制开启 Wi-Fi", icon: "wifi", variant: .filled) {
                        Task { await vm.recoverWifiNow() }
                    }
                }
            }

            controlCard(title: "USB-C 直连有线共享", icon: "cable.connector") {
                GlisseToggleRow(
                    "启用 USB-C 网络共享",
                    subtitle: "原生支持数据线直连 Mac 当有线网卡（无需底座）",
                    isOn: Binding(
                        get: { vm.snapshot.usbTetheringEnabled },
                        set: { val in Task { await vm.toggleUSBTethering(val) } }
                    )
                )

                Divider().opacity(0.28)

                HStack {
                    Text("USB 控制器速率")
                        .font(.system(size: 11.5, weight: .medium))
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

            controlCard(title: "IP 透传（桥接模式）", icon: "arrow.left.arrow.right.circle") {
                GlisseToggleRow(
                    "开启 IP 透传",
                    subtitle: "关闭本地 NAT，直接把运营商 IP 透传给下游设备",
                    isOn: $passthroughEnabled
                )

                HStack {
                    Text("透传出口介质")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    GlisseOptionStrip(
                        options: [
                            ("USB/Cradle", "USB / 底座"),
                            ("WIFI", "Wi-Fi")
                        ],
                        selection: $passthroughLanType
                    )
                }

                HStack {
                    Text(vm.snapshot.isBridgeMode ? "当前状态: 已开启桥接" : "当前状态: NAT 路由模式")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Spacer()
                    GlissePillButton("应用并重启生效", icon: "checkmark.circle", variant: .filled) {
                        confirmPassthrough = true
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Hardware Health, Redial & System
    private var systemTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlCard(title: "NC03 实时硬件性能监视", icon: "cpu") {
                let cpu = vm.snapshot.cpuUsagePercent ?? 0
                let ramRatio = vm.snapshot.ramUsageRatio
                let ramPct = Int((ramRatio * 100.0).rounded())

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("CPU 负载")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(vm.snapshot.cpuUsagePercent.map { "\($0)%" } ?? "--%")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    }
                    GlisseProgressBar(
                        value: Double(min(100, max(0, cpu))) / 100.0,
                        startColor: cpu >= 80 ? .orange : GlissePalette.cyan,
                        endColor: cpu >= 80 ? .red : GlissePalette.fill
                    )
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("内存占用")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(vm.snapshot.ramUsageText) (\(ramPct)%)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    }
                    GlisseProgressBar(
                        value: ramRatio,
                        startColor: ramRatio >= 0.9 ? .orange : GlissePalette.indigo,
                        endColor: ramRatio >= 0.9 ? .red : GlissePalette.fill
                    )
                }

                HStack {
                    Text("活跃系统进程数")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(vm.snapshot.processCount.map { "\($0) procs" } ?? "--")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                }
            }

            controlCard(title: "蜂窝重拨与数据开关", icon: "arrow.triangle.2.circlepath") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("一键断网重拨（刷新公网 IP）")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("关闭移动数据 2.5 秒后自动恢复并重测出口 IP")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlissePillButton(
                        vm.isRedialing ? "重拨中..." : "立即重拨",
                        icon: "arrow.clockwise",
                        variant: .filled,
                        isLoading: vm.isRedialing
                    ) {
                        Task { await vm.redialForNewIP() }
                    }
                }

                Divider().opacity(0.28)

                GlisseToggleRow(
                    "移动蜂窝数据开关",
                    isOn: Binding(
                        get: { vm.snapshot.mobileDataEnabled },
                        set: { val in Task { await vm.toggleMobileData(val) } }
                    )
                )

                GlisseToggleRow(
                    "国际 / 跨区数据漫游",
                    isOn: Binding(
                        get: { vm.snapshot.dataRoamingEnabled },
                        set: { val in Task { await vm.toggleDataRoaming(val) } }
                    )
                )
            }

            controlCard(title: "电源状态与系统维护", icon: "power") {
                GlisseToggleRow(
                    "快启待机模式",
                    subtitle: "启用伪关机状态以实现秒级唤醒",
                    isOn: Binding(
                        get: { vm.snapshot.fastBootEnabled },
                        set: { val in Task { await vm.toggleFastBoot(val) } }
                    )
                )

                Divider().opacity(0.28)

                HStack {
                    Text("远程软重启 NC03 路由器")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                    GlissePillButton("重启设备", icon: "arrow.counterclockwise", variant: .destructive) {
                        confirmReboot = true
                    }
                }
            }
        }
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
