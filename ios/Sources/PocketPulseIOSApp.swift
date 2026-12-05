import SwiftUI

@main
struct PocketPulseIOSApp: App {
    @StateObject private var vm = IOSDashboardViewModel()
    @StateObject private var hinge = DuoHingeMonitor()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootAdaptiveView(vm: vm, hinge: hinge)
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, phase in
            vm.setAppActive(phase == .active)
        }
    }
}

private enum IOSTab: Hashable {
    case dashboard
    case controls
    case probes
    case settings
}

private struct RootAdaptiveView: View {
    @ObservedObject var vm: IOSDashboardViewModel
    @ObservedObject var hinge: DuoHingeMonitor
    @Environment(\.horizontalSizeClass) private var hSizeClass

    @State private var activeTab: IOSTab = .dashboard
    @State private var controlTab: IOSControlCenterTab = .radio
    @State private var showWideProbesSheet: Bool = false
    @State private var showWideSettingsSheet: Bool = false

    var body: some View {
        ZStack {
            GlisseIOSBackdrop()

            GeometryReader { geo in
                let isFlexPosture = (hinge.posture == .flex && geo.size.height > 480)
                let isWideUnfolded = vm.preferDuoDualPane && (
                    geo.size.width >= 600 ||
                    hSizeClass == .regular ||
                    hinge.posture == .unfolded
                )

                if isFlexPosture {
                    flexDeskSplitLayout(geo: geo)
                } else if isWideUnfolded {
                    duoUnfoldedDualPaneLayout(geo: geo)
                } else {
                    compactTabLayout
                }
            }

            DuoHingeObserverView(monitor: hinge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
        }
        .sheet(isPresented: $showWideProbesSheet) {
            NavigationStack {
                ZStack {
                    GlisseIOSBackdrop()
                    IOSProbesView(vm: vm)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(vm.t("关闭", "Close")) { showWideProbesSheet = false }
                    }
                }
            }
        }
        .sheet(isPresented: $showWideSettingsSheet) {
            NavigationStack {
                ZStack {
                    GlisseIOSBackdrop()
                    IOSSettingsView(vm: vm, hinge: hinge)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(vm.t("关闭", "Close")) { showWideSettingsSheet = false }
                    }
                }
            }
        }
    }

    // MARK: - iPhone Duo Flex / Half-Open Desk HUD Layout
    private func flexDeskSplitLayout(geo: GeometryProxy) -> some View {
        let topPad: CGFloat = geo.safeAreaInsets.top >= 44 ? 0 : 12
        let bottomScrollPad: CGFloat = max(24, geo.safeAreaInsets.bottom + 12)

        return VStack(spacing: 16) {
            IOSFlexTopHUDView(vm: vm, hinge: hinge)
                .frame(maxHeight: geo.size.height * 0.44)

            // Center fold hinge spacer
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
                .padding(.horizontal, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Label(vm.t("快捷硬件操控", "Quick Hardware Controls"), systemImage: "slider.horizontal.3")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(GlissePalette.cyan)
                        Spacer()
                        GlisseIOSOptionStrip(
                            options: [("5g only", vm.t("仅 5G", "5G")), ("auto", vm.t("自动", "Auto")), ("4g only", vm.t("仅 4G", "4G"))],
                            selection: Binding(
                                get: { vm.snapshot.acqOrder.isEmpty ? "auto" : vm.snapshot.acqOrder.lowercased() },
                                set: { val in Task { await vm.updatePreferredNetworkMode(val) } }
                            )
                        )
                    }
                    .glisseIOSCard()

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        GlisseIOSPillButton(vm.t("扫描最优 5G", "Scan Best 5G"), icon: "dot.radiowaves.left.and.right", variant: .filled, isLoading: vm.isScanningBands) {
                            vm.startBandScan(scan5G: true)
                        }
                        GlisseIOSPillButton(vm.t("一键重拨换 IP", "Redial New IP"), icon: "arrow.clockwise", variant: .glass, isLoading: vm.isRedialing) {
                            Task { await vm.redialForNewIP() }
                        }
                        GlisseIOSPillButton(vm.t("强制救回 Wi-Fi", "Rescue Wi-Fi"), icon: "wifi", variant: .glass) {
                            Task { await vm.recoverWifiNow() }
                        }
                        GlisseIOSPillButton(vm.snapshot.batterySafeChargeEnabled ? vm.t("电池保护: 开", "Safe-Charge: ON") : vm.t("电池保护: 关", "Safe-Charge: OFF"), icon: "checkmark.shield.fill", variant: .glass) {
                            Task { await vm.toggleBatterySafeCharge() }
                        }
                    }
                    .glisseIOSCard()
                }
                .padding(.bottom, bottomScrollPad)
            }
        }
        .padding(.top, topPad)
        .padding(.horizontal, 16)
    }

    // MARK: - iPhone Duo Unfolded / Wide Dual-Pane Command Center
    private func duoUnfoldedDualPaneLayout(geo: GeometryProxy) -> some View {
        let topPad: CGFloat = geo.safeAreaInsets.top >= 44 ? 0 : (geo.safeAreaInsets.top > 0 ? 4 : 12)
        let leadingPad: CGFloat = geo.safeAreaInsets.leading >= 30 ? 6 : 16
        let trailingPad: CGFloat = geo.safeAreaInsets.trailing >= 30 ? 6 : 16
        let bottomScrollPad: CGFloat = max(28, geo.safeAreaInsets.bottom + 14)
        let innerWidth = max(320, geo.size.width - leadingPad - trailingPad)
        let dividerAndSpacing: CGFloat = 29 // 14 + 0.7 + 14
        let leftWidth = max(308, (innerWidth - dividerAndSpacing) * (geo.size.height > geo.size.width ? 0.48 : 0.46))
        let rightWidth = max(300, innerWidth - leftWidth - dividerAndSpacing)

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(vm.snapshot.isConnectedToNC03 ? (vm.snapshot.isLoggedIn ? Color.green : Color.orange) : Color.secondary)
                        .frame(width: 9, height: 9)
                    Text("PocketPulse-NC03")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    if hinge.isHingeHardwareDetected {
                        Text(hinge.localizedPostureLabel(vm.t))
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .foregroundStyle(.mint)
                            .glisseInteractiveSurface(in: Capsule(), tint: .mint)
                    } else if vm.isDemoMode {
                        Text("iPhone Duo Wide View")
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .foregroundStyle(.cyan)
                            .glisseInteractiveSurface(in: Capsule(), tint: .cyan)
                    }
                }

                Spacer()

                GlisseIOSPillButton(vm.t("底层探针", "Probes"), icon: "waveform.path.ecg.rectangle", variant: .glass) {
                    showWideProbesSheet = true
                }
                GlisseIOSPillButton(vm.t("设置", "Settings"), icon: "gearshape.fill", variant: .glass) {
                    showWideSettingsSheet = true
                }
                GlisseIOSPillButton(vm.t("刷新", "Sync"), icon: "arrow.clockwise", variant: .filled) {
                    Task { await vm.forceRefreshNow() }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 7)

            Divider().opacity(0.22)

            HStack(alignment: .top, spacing: 14) {
                IOSDashboardView(
                    vm: vm,
                    hinge: hinge,
                    isDualPane: true,
                    stackLatencyAndRadio: leftWidth < 390,
                    bottomInset: bottomScrollPad
                ) { tab in
                    controlTab = tab
                }
                .frame(width: leftWidth)

                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 0.7)
                    .padding(.top, 6)

                IOSControlCenterView(
                    vm: vm,
                    selectedTab: $controlTab,
                    isWideLayout: true,
                    bandGridColumns: rightWidth < 410 ? 5 : 7,
                    bottomInset: bottomScrollPad
                )
                .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .padding(.top, topPad)
        .padding(.leading, leadingPad)
        .padding(.trailing, trailingPad)
    }

    // MARK: - Folded Duo / Standard iPhone TabView
    private var compactTabLayout: some View {
        TabView(selection: $activeTab) {
            IOSDashboardView(vm: vm, hinge: hinge, isDualPane: false) { tab in
                controlTab = tab
                activeTab = .controls
            }
            .tabItem {
                Label(vm.t("看板", "Dashboard"), systemImage: "gauge.with.dots.needle.67percent")
            }
            .tag(IOSTab.dashboard)

            IOSControlCenterView(vm: vm, selectedTab: $controlTab, isWideLayout: false)
                .tabItem {
                    Label(vm.t("硬件控制", "Controls"), systemImage: "slider.horizontal.3")
                }
                .tag(IOSTab.controls)

            IOSProbesView(vm: vm)
                .tabItem {
                    Label(vm.t("底层探针", "Probes"), systemImage: "waveform.path.ecg.rectangle")
                }
                .tag(IOSTab.probes)

            IOSSettingsView(vm: vm, hinge: hinge)
                .tabItem {
                    Label(vm.t("设置", "Settings"), systemImage: "gearshape.fill")
                }
                .tag(IOSTab.settings)
        }
        .tint(GlissePalette.cyan)
    }
}
