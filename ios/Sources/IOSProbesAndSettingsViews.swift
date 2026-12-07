import SwiftUI
import UIKit

public struct IOSClientsSheetView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        NavigationStack {
            ZStack {
                GlisseIOSBackdrop()
                ScrollView {
                    GlisseIOSContainer(spacing: 10) {
                        VStack(spacing: 10) {
                            ForEach(vm.snapshot.connectedClients) { c in
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(c.hostname)
                                            .font(.system(size: 14, weight: .semibold))
                                        let ssidSuffix = c.ssid.map { " (\($0))" } ?? ""
                                        Text("\(c.mac) · \(c.band)\(ssidSuffix)")
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text(c.ip)
                                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                                        if c.uptimeSeconds != nil {
                                            Text("\(vm.t("在线", "Online")) \(c.uptimeDisplay)")
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .glisseIOSCard(cornerRadius: 14, padding: 12)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle(vm.t("在线终端 (\(vm.effectiveClientCount) 台)", "Connected Devices (\(vm.effectiveClientCount))"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(vm.t("关闭", "Close")) { dismiss() }
                }
            }
        }
    }
}

public struct IOSProbesView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @State private var searchText: String = ""

    public var body: some View {
        let filteredKeys = vm.snapshot.rawMGDBPreview.keys.sorted().filter { k in
            guard !searchText.isEmpty else { return true }
            let val = vm.snapshot.rawMGDBPreview[k] ?? ""
            return k.localizedCaseInsensitiveContains(searchText) || val.localizedCaseInsensitiveContains(searchText)
        }

        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.t("底层接口探针 (MGDB)", "MGDB Live Probe Inspector"))
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        Text(vm.t("实时读取 192.168.0.1 返回的原始硬件字段", "Raw hardware telemetry fields from 192.168.0.1"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlisseIOSPillButton(vm.t("复制全部", "Copy All"), icon: "doc.on.doc", variant: .glass) {
                        let dump = vm.snapshot.rawMGDBPreview.keys.sorted()
                            .map { "\($0) = \(vm.snapshot.rawMGDBPreview[$0] ?? "")" }
                            .joined(separator: "\n")
                        UIPasteboard.general.string = dump
                        vm.showToast(vm.t("已复制 \(vm.snapshot.rawMGDBPreview.count) 个 MGDB 字段", "Copied \(vm.snapshot.rawMGDBPreview.count) MGDB fields"))
                    }
                }

                Text("\(vm.t("诊断状态：", "Status: "))\(vm.snapshot.localizedDiagnosticStatus)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(vm.snapshot.isLoggedIn ? GlissePalette.onGreen : .orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glisseIOSCard(cornerRadius: 12, padding: 10)

                TextField(vm.t("搜索字段（如 band / battery / ip）...", "Search keys (band / battery / ip)..."), text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)

            if filteredKeys.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Text(vm.snapshot.rawMGDBPreview.isEmpty
                         ? vm.t("暂未读到 MGDB 字段 · 请确认已连上 NC03 Wi-Fi 并在「设置」输入密码，或打开演示模式预览。", "No MGDB fields loaded. Join NC03 Wi-Fi & set password, or enable Demo mode.")
                         : vm.t("没有匹配的字段。", "No matching fields."))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    GlisseIOSPillButton(vm.t("立即重新抓取", "Fetch Now"), icon: "arrow.clockwise", variant: .filled) {
                        Task { await vm.forceRefreshNow() }
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(filteredKeys, id: \.self) { key in
                            HStack(alignment: .top, spacing: 10) {
                                Text(key)
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(GlissePalette.cyan)
                                Spacer()
                                Text(vm.snapshot.rawMGDBPreview[key] ?? "")
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .multilineTextAlignment(.trailing)
                                    .foregroundStyle(.white)
                            }
                            .onTapGesture {
                                let v = vm.snapshot.rawMGDBPreview[key] ?? ""
                                UIPasteboard.general.string = "\(key)=\(v)"
                                vm.showToast(vm.t("已复制 \(key)", "Copied \(key)"))
                            }
                            Divider().opacity(0.26)
                        }
                    }
                    .padding(14)
                }
                .glisseIOSCard(cornerRadius: 16, padding: 4)
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
    }
}

public struct IOSSettingsView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor
    @State private var passwordInput: String = ""
    @State private var shareImageItem: ShareImageWrapper? = nil

    public init(vm: IOSDashboardViewModel, hinge: DuoHingeMonitor) {
        self.vm = vm
        self.hinge = hinge
        self._passwordInput = State(initialValue: vm.savedPassword)
    }

    public var body: some View {
        ScrollView {
            GlisseIOSContainer(spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(vm.t("PocketPulse v1.7 偏好设置", "PocketPulse v1.7 Settings"))
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                        Text(vm.t("HYBRID Wi-Fi 5G NC03 · iOS & iPhone Duo 原生伴侣", "HYBRID Wi-Fi 5G NC03 · iOS & iPhone Duo Edition"))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(vm.t("NC03 管理密码（本地沙盒 0600 保存 · 绕过 VPN/代理）", "NC03 Admin Password (Local 0600 · bypasses VPN/TUN)"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            SecureField(vm.t("输入 192.168.0.1 登录密码", "Enter 192.168.0.1 password"), text: $passwordInput)
                                .textFieldStyle(.roundedBorder)
                            GlisseIOSPillButton(vm.t("保存", "Save"), icon: "checkmark", variant: .filled) {
                                vm.updatePassword(passwordInput)
                            }
                        }
                    }
                    .glisseIOSCard()

                    VStack(alignment: .leading, spacing: 10) {
                        Text(vm.t("iPhone Duo 折叠形态适配", "iPhone Duo Adaptive Posture"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan)

                        HStack {
                            Text(vm.t("当前铰链状态", "Hinge Posture"))
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(hinge.localizedPostureLabel(vm.t))
                                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(hinge.isHingeHardwareDetected ? .mint : .white)
                        }

                        GlisseIOSToggleRow(
                            vm.t("展开大屏双栏控制台", "Duo Unfolded Dual-Pane Layout"),
                            subtitle: vm.t("在 iPhone Duo 展开内屏或宽屏设备上并排显示看板与控制中心", "Shows live dashboard + controls side-by-side when unfolded"),
                            isOn: $vm.preferDuoDualPane
                        )
                    }
                    .glisseIOSCard()

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(vm.t("界面语言 / Language", "Language / 语言"))
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            GlisseIOSOptionStrip(
                                options: [
                                    (AppLanguage.system, vm.t("跟随系统", "System")),
                                    (AppLanguage.zhHans, "简体中文"),
                                    (AppLanguage.en, "English")
                                ],
                                selection: $vm.appLanguage
                            )
                        }

                        Divider().opacity(0.28)

                        GlisseIOSToggleRow(
                            vm.t("离线演示数据模式", "Demo Showcase Mode"),
                            subtitle: vm.t("未连接 NC03 路由器时使用脱敏演示数据进行界面预览", "Preloads synthetic 5G telemetry when away from NC03"),
                            isOn: $vm.isDemoMode
                        )

                        Divider().opacity(0.28)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(vm.t("本机实测流量账本", "Local Usage Ledger"))
                                    .font(.system(size: 13, weight: .medium))
                                Text(vm.t("仅在已验证直连 NC03 时累计本机流量", "Only counts verified NC03 NIC traffic"))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            GlisseIOSPillButton(vm.t("重置本机流量", "Reset Local Usage"), icon: "arrow.counterclockwise", variant: .glass) {
                                vm.resetLocalMacLedger()
                            }
                        }
                    }
                    .glisseIOSCard()

                    VStack(alignment: .leading, spacing: 8) {
                        Text(vm.t("设备与 SIM 信息", "Device & SIM Info"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan)
                        infoRow(vm.t("固件版本", "Firmware"), vm.snapshot.softwareVersion)
                        infoRow("SIM ICCID", ByteFormatter.maskedICCID(vm.snapshot.simICCID))
                        infoRow(vm.t("开源仓库", "Open Source"), "github.com/appleoner/PocketPulse-NC03")
                    }
                    .glisseIOSCard()

                    HStack(spacing: 10) {
                        GlisseIOSPillButton(vm.t("生成 2x 晒图分享", "Export 2x Share Card"), icon: "square.and.arrow.up", variant: .filled) {
                            if let img = vm.renderShowcaseImage() {
                                shareImageItem = ShareImageWrapper(image: img)
                            }
                        }
                        if let webURL = URL(string: "http://192.168.0.1/html/settings.html#status") {
                            Link(destination: webURL) {
                                HStack(spacing: 5) {
                                    Image(systemName: "safari")
                                    Text(vm.t("打开后台网页", "WebUI"))
                                }
                                .font(.system(size: 12.5, weight: .semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .foregroundStyle(.white)
                                .glisseInteractiveSurface(in: Capsule())
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            passwordInput = vm.savedPassword
        }
        .sheet(item: $shareImageItem) { wrapper in
            IOSShareSheet(activityItems: [wrapper.image])
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .lineLimit(1)
        }
    }
}

public struct IOSShowcasePosterView: View {
    public let snapshot: NC03Snapshot
    public let medium: PhysicalLinkMedium
    public let downloadBps: Double
    public let uploadBps: Double
    public let peakDownloadBps: Double
    public let dayBytes: UInt64
    public let monthBytes: UInt64
    public let lanLatencyMs: Double?
    public let wanLatencyMs: Double?
    public let publicIP: PublicIPInfo

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.11, blue: 0.18),
                    Color(red: 0.08, green: 0.17, blue: 0.24),
                    Color(red: 0.05, green: 0.08, blue: 0.14)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(snapshot.productName)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        let bandSuffix = snapshot.band.map { " · \($0)" } ?? ""
                        Text("\(snapshot.localizedSimSlotBadge) · \(snapshot.networkTypeBadge)\(bandSuffix) · \(medium.displayTitle)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.cyan)
                    }
                    Spacer()
                    Text(snapshot.batteryPercent.map { "🔋 \($0)%" } ?? "🔋 --%")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12), in: Capsule())
                        .foregroundStyle(.white)
                }

                Divider().overlay(Color.white.opacity(0.15))

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("实时下行速率", "Download Speed"))
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(ByteFormatter.speedString(downloadBps))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(L10n.t("峰值 \(ByteFormatter.mbpsString(peakDownloadBps))", "Peak \(ByteFormatter.mbpsString(peakDownloadBps))"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.cyan)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(L10n.t("实时上行速率", "Upload Speed"))
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(ByteFormatter.speedString(uploadBps))
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                }

                HStack(spacing: 10) {
                    statPill(title: L10n.t("1天流量", "Today"), value: ByteFormatter.volumeString(dayBytes))
                    statPill(title: L10n.t("1个月总流量", "Month"), value: ByteFormatter.volumeString(monthBytes))
                    statPill(
                        title: L10n.t("双跳延迟", "Ping"),
                        value: "\(lanLatencyMs.map { String(format: "%.1fms", $0) } ?? "-") / \(wanLatencyMs.map { String(format: "%.0fms", $0) } ?? "-")"
                    )
                }

                HStack {
                    Text("\(publicIP.flagEmoji) \(L10n.t("出口 IP", "Exit IP")): \(ByteFormatter.maskedIP(publicIP.ip))")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.78))
                    Spacer()
                    Text("PocketPulse · iPhone Duo")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(20)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.26), lineWidth: 1)
            )
            .padding(16)
        }
        .frame(width: 400, height: 280)
    }

    private func statPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundStyle(.white.opacity(0.6))
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

public struct ShareImageWrapper: Identifiable {
    public let id = UUID()
    public let image: UIImage
}

public struct IOSShareSheet: UIViewControllerRepresentable {
    public let activityItems: [Any]

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
