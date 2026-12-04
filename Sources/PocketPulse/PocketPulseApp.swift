import SwiftUI
import AppKit

@MainActor
public final class DashboardViewModel: ObservableObject {
    @Published public var snapshot = NC03Snapshot()
    @Published public var linkMedium: PhysicalLinkMedium = .standby
    @Published public var speedHistory: [SpeedSample] = (0..<60).map { i in
        SpeedSample(timestamp: Date().addingTimeInterval(Double(i - 60)), downloadBps: 0, uploadBps: 0)
    }
    @Published public var currentDownloadBps: Double = 0
    @Published public var currentUploadBps: Double = 0
    @Published public var peakDownloadBps: Double = 0
    @Published public var todayMacBytes: UInt64 = 0
    @Published public var monthLedgerTotalBytes: UInt64 = 0
    @Published public var monthMacBytes: UInt64 = 0
    @Published public var monthGrid: [DayThroughputRecord] = []
    @Published public var localIP: String = "-"
    @Published public var activeInterfaceName: String = "en0"
    @Published public var lanLatencyMs: Double? = nil
    @Published public var wanLatencyMs: Double? = nil
    @Published public var publicIP = PublicIPInfo()

    @Published public var densityMode: MenuBarDensityMode = .compact {
        didSet {
            UserDefaults.standard.set(densityMode.rawValue, forKey: "densityMode_v12")
            onStatusBarNeedsRedraw?()
        }
    }
    @Published public var hideDockIcon: Bool = false {
        didSet {
            UserDefaults.standard.set(hideDockIcon, forKey: "hideDockIcon")
            NSApp.setActivationPolicy(hideDockIcon ? .accessory : .regular)
        }
    }
    @Published public var isDemoBoostMode: Bool = false
    @Published public var toastMessage: String? = nil
    @Published public var fupSuspected: Bool = false
    @Published public var isPanelVisible: Bool = true
    @Published public var isRedialing: Bool = false

    public var onStatusBarNeedsRedraw: (() -> Void)?
    public private(set) var savedPassword: String = ""

    private let nc03Client = NC03Client(gatewayHost: "192.168.0.1")
    private let systemTelemetry = SystemTelemetry()
    private let ledger = ThroughputLedger()
    private var speedTimer: Timer?
    private var tickCounter: Int = 0
    private var pollCount: Int = 0
    private var isControlWriteInFlight: Bool = false
    private var lastPublicIPFetchDate: Date?
    private var consecutiveCappedSamples: Int = 0

    /// Prioritizes NC03's router-wide 1-day usage when available, else Mac NIC today delta
    public var effectiveDayBytes: UInt64 {
        if let rDay = snapshot.routerDayUsedBytes, rDay > 0 {
            return max(rDay, todayMacBytes)
        }
        return todayMacBytes
    }

    /// Prioritizes NC03's router-wide 1-month usage when available, else persistent ledger
    public var effectiveMonthBytes: UInt64 {
        if let rMonth = snapshot.routerMonthUsedBytes, rMonth > 0 {
            return rMonth
        }
        return max(monthLedgerTotalBytes, effectiveDayBytes)
    }

    /// Guarantees at least 1 connected device when this Mac is actively on 192.168.0.x or connected to NC03
    public var effectiveClientCount: Int {
        let count = snapshot.totalClientCount
        if count > 0 { return count }
        if localIP.hasPrefix("192.168.0.") || lanLatencyMs != nil { return 1 }
        return 0
    }

    public init() {
        if let savedMode = UserDefaults.standard.string(forKey: "densityMode_v12"),
           let mode = MenuBarDensityMode(rawValue: savedMode) {
            self.densityMode = mode
        }
        self.hideDockIcon = UserDefaults.standard.bool(forKey: "hideDockIcon")
        self.savedPassword = ConfigStore.loadPassword() ?? ""
        self.peakDownloadBps = ledger.allTimePeakDownloadBps
        refreshLedgerSummary()
        startLoops()
    }

    public func updatePassword(_ newPassword: String) {
        let trimmed = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        savedPassword = trimmed
        ConfigStore.savePassword(trimmed)
        showToast("密码已保存，正在直连同步 NC03...")
        Task { await pollRouterAndLatency(force: true) }
    }

    public func forceRefreshNow() async {
        await pollRouterAndLatency(force: true)
    }

    public func showToast(_ msg: String) {
        withAnimation { toastMessage = msg }
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if toastMessage == msg {
                withAnimation { toastMessage = nil }
            }
        }
    }

    public func switchSTPAMode() async {
        guard snapshot.isLoggedIn else {
            showToast("请先在设置中确认 NC03 登录密码")
            return
        }
        do {
            let ok = try await nc03Client.toggleCommunicationMode(currentRaw: snapshot.rawComMode)
            showToast(ok ? "已向 NC03 下发 ST/PA 模式切换指令" : "切换未生效，请稍后重试")
            await pollRouterAndLatency(force: true)
        } catch {
            showToast("通信模式切换失败")
        }
    }

    public func toggleBatterySafeCharge() async {
        let prev = snapshot.batterySafeChargeEnabled
        let targetState = !prev
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.batterySafeChargeEnabled = targetState
        }
        let ok = await runControlAction(
            successMsg: targetState ? "已开启电池寿命保护模式" : "已关闭电池寿命保护模式",
            failMsg: "电池保护开关切换失败"
        ) { try await self.nc03Client.setBatterySafeCharge(enabled: targetState) }
        if !ok { snapshot.batterySafeChargeEnabled = prev }
    }

    @discardableResult
    private func runControlAction(
        successMsg: String,
        failMsg: String,
        refreshAfter: Bool = true,
        operation: () async throws -> Bool
    ) async -> Bool {
        guard snapshot.isConnectedToNC03 else {
            showToast("当前未连接到 NC03 (192.168.0.1)，请重新插拔 USB-C 或连回热点")
            return false
        }
        guard snapshot.isLoggedIn else {
            showToast("尚未登录 NC03，请在「设置」确认管理密码")
            return false
        }
        guard !isControlWriteInFlight else {
            showToast("上一条控制指令正在执行，请稍候...")
            return false
        }
        isControlWriteInFlight = true
        defer { isControlWriteInFlight = false }
        do {
            let ok = try await operation()
            if ok {
                showToast(successMsg)
                if refreshAfter {
                    await pollRouterAndLatency(force: true)
                }
                return true
            } else {
                showToast("\(failMsg)（指令未生效）")
                return false
            }
        } catch {
            showToast("\(failMsg): \(error.localizedDescription)")
            return false
        }
    }

    public func applyBandLock(lteBands: [String], nr5gBands: [String]) async {
        let count = lteBands.count + nr5gBands.count
        let msg = count == 0 ? "已解锁全部 4G/5G 频段" : "已下发频段锁定（共 \(count) 个频段）"
        await runControlAction(successMsg: msg, failMsg: "频段锁定下发失败") {
            try await self.nc03Client.setBandLock(lteBands: lteBands, nr5gBands: nr5gBands)
        }
    }

    public func unlockAllBands() async {
        await applyBandLock(lteBands: [], nr5gBands: [])
    }

    public func updateNR5GConfigMode(_ mode: String) async {
        await runControlAction(successMsg: "5G 模式已切换为 \(mode.uppercased())", failMsg: "5G 模式切换失败") {
            try await self.nc03Client.setNR5GConfigMode(mode)
        }
    }

    public func updatePreferredNetworkMode(_ acqOrder: String) async {
        await runControlAction(successMsg: "网络制式已切换为 \(acqOrder)", failMsg: "网络制式切换失败") {
            try await self.nc03Client.setPreferredNetworkMode(acqOrder)
        }
    }

    public func redialForNewIP() async {
        guard snapshot.isConnectedToNC03 else {
            showToast("当前未连接到 NC03 (192.168.0.1)，请重新插拔 USB-C 或连回热点")
            return
        }
        guard snapshot.isLoggedIn else {
            showToast("尚未登录 NC03，请在「设置」确认管理密码")
            return
        }
        guard !isRedialing else { return }
        isRedialing = true
        defer { isRedialing = false }
        showToast("正在断开移动数据重拨换 IP...")
        do {
            _ = try await nc03Client.setMobileData(enabled: false)
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            let ok = try await nc03Client.setMobileData(enabled: true)
            showToast(ok ? "重拨成功，正在刷新公网出口 IP..." : "重拨恢复指令未确认，请检查状态")
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await pollRouterAndLatency(force: true)
            await refreshPublicIP(force: true)
        } catch {
            showToast("断网重拨失败: \(error.localizedDescription)")
        }
    }

    public func toggleMobileData(_ enabled: Bool) async {
        let prev = snapshot.mobileDataEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.mobileDataEnabled = enabled
        }
        let ok = await runControlAction(
            successMsg: enabled ? "移动数据已开启" : "移动数据已关闭",
            failMsg: "移动数据开关失败"
        ) { try await self.nc03Client.setMobileData(enabled: enabled) }
        if !ok { snapshot.mobileDataEnabled = prev }
    }

    public func toggleDataRoaming(_ enabled: Bool) async {
        let prev = snapshot.dataRoamingEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.dataRoamingEnabled = enabled
        }
        let ok = await runControlAction(
            successMsg: enabled ? "数据漫游已开启" : "数据漫游已关闭",
            failMsg: "数据漫游开关失败"
        ) { try await self.nc03Client.setDataRoaming(enabled: enabled) }
        if !ok { snapshot.dataRoamingEnabled = prev }
    }

    public func toggleFastBoot(_ enabled: Bool) async {
        let prev = snapshot.fastBootEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.fastBootEnabled = enabled
        }
        let ok = await runControlAction(
            successMsg: enabled ? "已开启快启待机" : "已关闭快启待机",
            failMsg: "快启待机设置失败"
        ) { try await self.nc03Client.setFastBoot(enabled: enabled) }
        if !ok { snapshot.fastBootEnabled = prev }
    }

    public func rebootRouter() async {
        await runControlAction(
            successMsg: "重启指令已发送，NC03 将在约 30 秒后恢复连接",
            failMsg: "远程重启失败",
            refreshAfter: false
        ) { try await self.nc03Client.rebootDevice() }
    }

    public func updatePowerSavingMode(_ mode: String) async {
        await runControlAction(
            successMsg: mode == "eco" ? "已切换为 ECO 省电模式" : "已切换为标准性能模式",
            failMsg: "电源策略切换失败"
        ) { try await self.nc03Client.setPowerSavingMode(mode) }
    }

    public func updateAutoSleep(_ timer: String) async {
        await runControlAction(
            successMsg: timer == "0" ? "已关闭无连接自动休眠" : "自动休眠已设为 \(timer)",
            failMsg: "自动休眠设置失败"
        ) { try await self.nc03Client.setAutoSleep(timer: timer) }
    }

    public func updateLCDTurnOffTime(_ secs: String) async {
        let isEco = (snapshot.powerSavingMode == "eco")
        await runControlAction(
            successMsg: "屏幕熄屏时间已设为 \(secs) 秒",
            failMsg: "熄屏时间设置失败"
        ) { try await self.nc03Client.setLCDTurnOffTime(seconds: secs, isEco: isEco) }
    }

    public func toggleACAutoStart(_ enabled: Bool) async {
        let prev = snapshot.acAutoStartEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.acAutoStartEnabled = enabled
        }
        let ok = await runControlAction(
            successMsg: enabled ? "已开启插电自动开机" : "已关闭插电自动开机",
            failMsg: "插电自动开机设置失败"
        ) { try await self.nc03Client.setACAutoStart(enabled: enabled) }
        if !ok { snapshot.acAutoStartEnabled = prev }
    }

    public func updateWifiTxPower(_ level: String) async {
        await runControlAction(
            successMsg: "Wi-Fi 发射功率已更新",
            failMsg: "Wi-Fi 发射功率设置失败"
        ) { try await self.nc03Client.setWifiTxPower(level: level) }
    }

    public func updateWifiPrivacy(isolate: String, priSwitch: String) async {
        await runControlAction(
            successMsg: "Wi-Fi 隔离策略已更新",
            failMsg: "Wi-Fi 隔离策略设置失败"
        ) { try await self.nc03Client.setWifiPrivacySeparator(isolate: isolate, priSwitch: priSwitch) }
    }

    public func toggleWifiTotalSwitch(_ enabled: Bool) async {
        await runControlAction(
            successMsg: enabled ? "Wi-Fi 无线广播已开启" : "Wi-Fi 无线广播已关闭（USB-C 有线仍可用）",
            failMsg: "Wi-Fi 总开关设置失败"
        ) { try await self.nc03Client.setWifiTotalSwitch(enabled: enabled) }
    }

    public func recoverWifiNow() async {
        let ssid = snapshot.rawMGDBPreview["wifi_ssid_0"] ?? "Zero"
        await runControlAction(
            successMsg: "已下发退出 ECO 并重启 5GHz Wi-Fi 指令，请稍候 5 秒搜索热点",
            failMsg: "Wi-Fi 强制恢复失败"
        ) { try await self.nc03Client.forceRecoverWifi(ssid: ssid) }
    }

    public func toggleUSBTethering(_ enabled: Bool) async {
        let prev = snapshot.usbTetheringEnabled
        if snapshot.isConnectedToNC03 && snapshot.isLoggedIn {
            snapshot.usbTetheringEnabled = enabled
        }
        let ok = await runControlAction(
            successMsg: enabled ? "USB-C 有线网络共享已开启" : "USB-C 有线网络共享已关闭",
            failMsg: "USB 共享设置失败"
        ) { try await self.nc03Client.setUSBTethering(enabled: enabled) }
        if !ok { snapshot.usbTetheringEnabled = prev }
    }

    public func updateUSBSpeedType(_ speed: String) async {
        await runControlAction(
            successMsg: "USB 速率模式已切换为 USB \(speed)",
            failMsg: "USB 速率切换失败"
        ) { try await self.nc03Client.setUSBSpeedType(speed) }
    }

    public func applyIPPassthrough(enabled: Bool, lanType: String) async {
        await runControlAction(
            successMsg: enabled ? "已开启 IP 透传（\(lanType)），NC03 将重启生效" : "已关闭 IP 透传，NC03 将重启恢复路由模式",
            failMsg: "IP 透传设置失败",
            refreshAfter: false
        ) { try await self.nc03Client.setIPPassthrough(enabled: enabled, lanType: lanType) }
    }

    public func exportShowcaseToClipboard() {
        let poster = ShowcasePosterView(
            snapshot: snapshot,
            medium: linkMedium,
            downloadBps: currentDownloadBps,
            uploadBps: currentUploadBps,
            peakDownloadBps: peakDownloadBps,
            dayBytes: effectiveDayBytes,
            monthBytes: effectiveMonthBytes,
            lanLatencyMs: lanLatencyMs,
            wanLatencyMs: wanLatencyMs,
            publicIP: publicIP
        )
        if ShowcaseExporter.copyToClipboard(view: poster) {
            showToast("📸 2x 高清脱敏晒图卡片已复制到剪贴板！")
        } else {
            showToast("生成晒图失败")
        }
    }

    private func startLoops() {
        Task {
            await pollRouterAndLatency(force: true)
            await refreshPublicIP(force: true)
        }

        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.onSecondTick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        speedTimer = timer
    }

    private func onSecondTick() async {
        tickCounter += 1

        let sample = systemTelemetry.sampleSpeed(preferredSubnetPrefix: "192.168.0.")
        localIP = sample.localIP
        activeInterfaceName = sample.interfaceName

        var down = sample.downloadBps
        var up = sample.uploadBps

        if isDemoBoostMode {
            let wave = (sin(Double(tickCounter) * 0.45) + 1.2) * 0.5
            down += wave * 48.0 * 1024 * 1024 + Double.random(in: 2...9) * 1024 * 1024
            up += wave * 8.5 * 1024 * 1024 + Double.random(in: 0.4...2.1) * 1024 * 1024
        }

        currentDownloadBps = down
        currentUploadBps = up
        if down > peakDownloadBps { peakDownloadBps = down }

        speedHistory.append(SpeedSample(timestamp: Date(), downloadBps: down, uploadBps: up))
        if speedHistory.count > 60 {
            speedHistory.removeFirst(speedHistory.count - 60)
        }

        ledger.recordMacSample(deltaRx: sample.deltaRx, deltaTx: sample.deltaTx, currentDownloadBps: down)
        if tickCounter % 3 == 0 || isPanelVisible {
            refreshLedgerSummary()
        }

        let mbps = (down * 8.0) / 1_000_000.0
        if snapshot.signalLevel >= 3 && mbps > 0.85 && mbps < 1.15 {
            consecutiveCappedSamples += 1
        } else if mbps > 2.5 {
            consecutiveCappedSamples = 0
        }
        fupSuspected = consecutiveCappedSamples >= 12

        onStatusBarNeedsRedraw?()

        let routerInterval = isPanelVisible ? 3 : 12
        if tickCounter % routerInterval == 0 && !isControlWriteInFlight {
            await pollRouterAndLatency(force: false)
        }

        if tickCounter % 120 == 0 {
            await refreshPublicIP(force: false)
        }
    }

    private func refreshLedgerSummary() {
        let s = ledger.summary()
        todayMacBytes = s.todayMacBytes
        monthMacBytes = s.monthMacBytes
        monthLedgerTotalBytes = s.monthLedgerTotalBytes
        monthGrid = s.monthGrid
    }

    private func pollRouterAndLatency(force: Bool) async {
        async let hop1 = SystemTelemetry.measureTCPLatencyMs(host: "192.168.0.1", port: 80, timeout: 1.5)
        async let hop2 = SystemTelemetry.measureTCPLatencyMs(host: "1.1.1.1", port: 443, timeout: 2.0)

        let (lanMs, wanMs) = await (hop1, hop2)
        self.lanLatencyMs = lanMs
        self.wanLatencyMs = wanMs

        let onSubnet = localIP.hasPrefix("192.168.0.")
        guard lanMs != nil || onSubnet || force else {
            snapshot.isConnectedToNC03 = false
            linkMedium = .standby
            onStatusBarNeedsRedraw?()
            return
        }

        do {
            let needCfg = force || (pollCount % 5 == 0)
            pollCount += 1
            let result = try await nc03Client.pollSnapshot(
                password: savedPassword.isEmpty ? nil : savedPassword,
                includeClients: true,
                includeControlConfig: needCfg
            )
            let previousWAN = snapshot.wanIP
            snapshot = result.snapshot
            if self.lanLatencyMs == nil {
                self.lanLatencyMs = result.httpLatencyMs
            }
            if let detectedIP = result.detectedLocalIP, localIP == "-" {
                localIP = detectedIP
            }
            linkMedium = SystemTelemetry.inferPhysicalMedium(
                interfaceName: activeInterfaceName,
                onNC03Subnet: localIP.hasPrefix("192.168.0."),
                snapshot: snapshot
            )
            ledger.syncRouterStats(dayBytes: snapshot.routerDayUsedBytes, monthBytes: snapshot.routerMonthUsedBytes)
            refreshLedgerSummary()

            if previousWAN != snapshot.wanIP && snapshot.wanIP != "-" {
                await refreshPublicIP(force: true)
            }
        } catch {
            snapshot.isConnectedToNC03 = (lanMs != nil || onSubnet)
            snapshot.diagnosticStatus = "连接 192.168.0.1 异常: \(error.localizedDescription)"
            linkMedium = snapshot.isConnectedToNC03
                ? SystemTelemetry.inferPhysicalMedium(interfaceName: activeInterfaceName, onNC03Subnet: onSubnet, snapshot: snapshot)
                : .standby
        }
        onStatusBarNeedsRedraw?()
    }

    private func refreshPublicIP(force: Bool) async {
        if !force, let last = lastPublicIPFetchDate, Date().timeIntervalSince(last) < 60 {
            return
        }
        if let info = await SystemTelemetry.fetchPublicIPInfo() {
            publicIP = info
            lastPublicIPFetchDate = Date()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    static let shared = AppDelegate()

    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var hudWindow: NSPanel?
    private var vm: DashboardViewModel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        vm = DashboardViewModel()

        NSApp.setActivationPolicy(vm.hideDockIcon ? .accessory : .regular)
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let iconImg = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = iconImg
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.isVisible = true
        statusItem.autosaveName = "PocketPulseNC03StatusItem"

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusBarClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = NSHostingController(rootView: PopoverDashboardView(vm: vm, isStandaloneWindow: false))

        createFallbackHUDWindow()

        vm.onStatusBarNeedsRedraw = { [weak self] in
            self?.redrawStatusBarButton()
        }
        redrawStatusBarButton()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.presentDashboardOnLaunch()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        toggleDashboardPanel()
        return true
    }

    private func createFallbackHUDWindow() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 382, height: 662),
            styleMask: [.titled, .closable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.delegate = self
        panel.contentViewController = NSHostingController(rootView: PopoverDashboardView(vm: vm, isStandaloneWindow: true))

        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: visible.maxX - 398, y: visible.maxY - 610))
        }
        self.hudWindow = panel
    }

    private func isStatusItemActuallyOnScreen() -> Bool {
        guard let button = statusItem.button,
              let btnWindow = button.window,
              let screen = btnWindow.screen ?? NSScreen.main else {
            return false
        }
        let f = btnWindow.frame
        return f.width > 10 && f.minX >= screen.frame.minX && f.maxX <= screen.frame.maxX && btnWindow.isVisible
    }

    private func presentDashboardOnLaunch() {
        if isStatusItemActuallyOnScreen(), let button = statusItem.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            vm.isPanelVisible = true
        } else {
            showHUDWindow()
        }
    }

    private func showHUDWindow() {
        guard let panel = hudWindow else { return }
        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: visible.maxX - 398, y: visible.maxY - panel.frame.height - 8))
        }
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        vm.isPanelVisible = true
    }

    private func toggleDashboardPanel() {
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        if let panel = hudWindow, panel.isVisible {
            panel.orderOut(nil)
            vm.isPanelVisible = false
            return
        }
        presentDashboardOnLaunch()
    }

    private func redrawStatusBarButton() {
        guard let button = statusItem.button else { return }
        let appearanceName = button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        let isDark = (appearanceName == .darkAqua)

        let connected = vm.snapshot.isConnectedToNC03 || vm.localIP.hasPrefix("192.168.0.") || vm.isDemoBoostMode
        button.image = StatusBarRenderer.renderMenuBarImage(
            networkBadge: vm.snapshot.networkTypeBadge,
            signalLevel: vm.snapshot.signalLevel,
            isConnected: connected,
            sparklineSamples: vm.speedHistory,
            uploadBps: vm.currentUploadBps,
            downloadBps: vm.currentDownloadBps,
            densityMode: vm.densityMode,
            isDarkMenuBar: isDark
        )
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(NSMenuItem(title: "切换悬浮毛玻璃窗口", action: #selector(openFloatingHUD), keyEquivalent: "d"))
            menu.addItem(NSMenuItem(title: "打开 NC03 网页后台 (192.168.0.1)", action: #selector(openRouterWebUI), keyEquivalent: "o"))
            menu.addItem(NSMenuItem.separator())
            menu.addItem(NSMenuItem(title: "退出 PocketPulse", action: #selector(quitApp), keyEquivalent: "q"))
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
            return
        }

        if let panel = hudWindow, panel.isVisible {
            panel.orderOut(nil)
        }

        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            vm.isPanelVisible = true
        }
    }

    @objc private func openFloatingHUD() {
        popover.performClose(nil)
        showHUDWindow()
    }

    @objc private func openRouterWebUI() {
        if let url = URL(string: "http://192.168.0.1/html/settings.html#status") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        if hudWindow?.isVisible != true {
            vm.isPanelVisible = false
        }
    }

    func windowWillClose(_ notification: Notification) {
        if !popover.isShown {
            vm.isPanelVisible = false
        }
    }
}

@main
struct PocketPulseMain {
    static func main() {
        let app = NSApplication.shared
        app.delegate = AppDelegate.shared
        app.run()
    }
}
