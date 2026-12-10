import Foundation
import SwiftUI
import UIKit

@MainActor
public final class IOSDashboardViewModel: ObservableObject {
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

    @Published public var appLanguage: AppLanguage = .system {
        didSet {
            UserDefaults.standard.set(appLanguage.rawValue, forKey: "appLanguage_v16")
            L10n.current = appLanguage
        }
    }
    @Published public var isDemoMode: Bool = false {
        didSet {
            if isDemoMode {
                applyDemoShowcaseData()
            } else {
                Task { await forceRefreshNow() }
            }
        }
    }
    @Published public var preferDuoDualPane: Bool = true {
        didSet {
            UserDefaults.standard.set(preferDuoDualPane, forKey: "preferDuoDualPane_v17")
        }
    }

    @Published public var toastMessage: String? = nil
    @Published public var fupSuspected: Bool = false
    @Published public var isRedialing: Bool = false
    @Published public var activeControlTaskTitle: String? = nil
    @Published public var bandScanResults: [BandScanResult] = []
    @Published public var isScanningBands: Bool = false
    @Published public var bandScanProgressText: String? = nil

    public var isControlBusy: Bool { activeControlTaskTitle != nil }
    public private(set) var savedPassword: String = ""

    private let nc03Client = NC03Client(gatewayHost: "192.168.0.1")
    private let systemTelemetry = SystemTelemetry()
    private let ledger = ThroughputLedger()
    private var bandScanTask: Task<Void, Never>? = nil
    private var speedTimer: Timer?
    private var tickCounter: Int = 0
    private var pollCount: Int = 0
    private var isAppActive: Bool = true
    private var lastPublicIPFetchDate: Date?
    private var consecutiveCappedSamples: Int = 0
    private var lastRouterRxBytes: UInt64? = nil
    private var lastRouterTxBytes: UInt64? = nil
    private var lastRouterBytesTime: TimeInterval? = nil
    private var routerDownloadBps: Double = 0
    private var routerUploadBps: Double = 0
    private var routerSpeedValidUntil: TimeInterval = 0
    private var smoothedRouterDownBps: Double = 0
    private var smoothedRouterUpBps: Double = 0
    private var lastRouterDeltaTime: TimeInterval = 0
    private var hasRouterFlushAnchor: Bool = false
    private var lastVerifiedNC03Uptime: TimeInterval = 0

    public init() {
        let args = ProcessInfo.processInfo.arguments
        if let langArgIdx = args.firstIndex(of: "--lang"), langArgIdx + 1 < args.count {
            let code = args[langArgIdx + 1].lowercased()
            let lang: AppLanguage = (code == "en") ? .en : .zhHans
            self.appLanguage = lang
            L10n.current = lang
        } else if let savedLang = UserDefaults.standard.string(forKey: "appLanguage_v16"),
                  let lang = AppLanguage(rawValue: savedLang) {
            self.appLanguage = lang
            L10n.current = lang
        } else {
            L10n.current = .system
        }

        if UserDefaults.standard.object(forKey: "preferDuoDualPane_v17") != nil {
            self.preferDuoDualPane = UserDefaults.standard.bool(forKey: "preferDuoDualPane_v17")
        }

        self.savedPassword = ConfigStore.loadPassword() ?? ""
        self.peakDownloadBps = ledger.allTimePeakDownloadBps
        refreshLedgerSummary()

        if args.contains("--demo-preview") {
            self.isDemoMode = true
            applyDemoShowcaseData()
        } else {
            startLoops()
        }
    }

    public func t(_ zh: String, _ en: String) -> String {
        appLanguage.resolvedIsEnglish ? en : zh
    }

    public var effectiveDayBytes: UInt64 {
        if let rDay = snapshot.routerDayUsedBytes, rDay > 0 {
            return max(rDay, todayMacBytes)
        }
        return todayMacBytes
    }

    public var effectiveMonthBytes: UInt64 {
        if let rMonth = snapshot.routerMonthUsedBytes, rMonth > 0 {
            return rMonth
        }
        return max(monthLedgerTotalBytes, effectiveDayBytes)
    }

    public var effectiveClientCount: Int {
        let count = snapshot.totalClientCount
        if count > 0 { return count }
        if localIP.hasPrefix("192.168.0.") || lanLatencyMs != nil { return 1 }
        return 0
    }

    public func setAppActive(_ active: Bool) {
        isAppActive = active
        if active && !isDemoMode {
            startLoopsIfNeeded()
            Task { await pollRouterAndLatency(force: true) }
        } else if !active {
            speedTimer?.invalidate()
            speedTimer = nil
        }
    }

    public func updatePassword(_ newPassword: String) {
        let trimmed = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)
        savedPassword = trimmed
        ConfigStore.savePassword(trimmed)
        showToast(t("密码已保存，正在直连同步 NC03...", "Password saved, syncing NC03..."))
        if !isDemoMode {
            Task { await pollRouterAndLatency(force: true) }
        }
    }

    public func forceRefreshNow() async {
        guard !isDemoMode else {
            applyDemoShowcaseData()
            showToast(t("演示数据已刷新", "Demo telemetry refreshed"))
            return
        }
        await pollRouterAndLatency(force: true)
        await refreshPublicIP(force: true)
    }

    public func resetLocalMacLedger() {
        ledger.resetMacUsage()
        peakDownloadBps = 0
        refreshLedgerSummary()
        showToast(t("已重置本机实测流量账本", "Local usage ledger reset"))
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

    // MARK: - Router Controls
    public func switchSTPAMode() async {
        guard !isDemoMode else {
            showToast(t("演示模式：已切换 ST/PA", "Demo: Switched ST/PA mode"))
            return
        }
        guard snapshot.isLoggedIn else {
            showToast(t("请先在设置中确认 NC03 登录密码", "Please confirm NC03 admin password in Settings"))
            return
        }
        do {
            let ok = try await nc03Client.toggleCommunicationMode(currentRaw: snapshot.rawComMode)
            showToast(ok ? t("已向 NC03 下发 ST/PA 模式切换指令", "ST/PA mode command sent") : t("切换未生效，请稍后重试", "Switch failed, try again"))
            await pollRouterAndLatency(force: true)
        } catch {
            showToast(t("通信模式切换失败", "Failed to switch ST/PA mode"))
        }
    }

    public func toggleBatterySafeCharge() async {
        let prev = snapshot.batterySafeChargeEnabled
        let targetState = !prev
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) {
            snapshot.batterySafeChargeEnabled = targetState
        }
        if isDemoMode {
            showToast(targetState ? t("演示：已开启电池保护", "Demo: Safe-charge ON") : t("演示：已关闭电池保护", "Demo: Safe-charge OFF"))
            return
        }
        let ok = await runControlAction(
            taskTitle: targetState ? t("正在开启电池寿命保护...", "Enabling battery safe-charge...") : t("正在关闭电池寿命保护...", "Disabling battery safe-charge..."),
            successMsg: targetState ? t("已开启电池寿命保护模式", "Battery safe-charge enabled") : t("已关闭电池寿命保护模式", "Battery safe-charge disabled"),
            failMsg: t("电池保护开关切换失败", "Failed to toggle battery protection")
        ) { try await self.nc03Client.setBatterySafeCharge(enabled: targetState) }
        if !ok { snapshot.batterySafeChargeEnabled = prev }
    }

    @discardableResult
    private func runControlAction(
        taskTitle: String,
        successMsg: String,
        failMsg: String,
        refreshAfter: Bool = true,
        operation: () async throws -> Bool
    ) async -> Bool {
        guard snapshot.isConnectedToNC03 else {
            showToast(t("当前未连接到 NC03 (192.168.0.1)，请连上 NC03 Wi-Fi 或 USB-C", "Not connected to NC03 (192.168.0.1). Join NC03 Wi-Fi or attach USB-C."))
            return false
        }
        guard snapshot.isLoggedIn else {
            showToast(t("尚未登录 NC03，请在「设置」确认管理密码", "Not logged in to NC03. Check password in Settings."))
            return false
        }
        guard activeControlTaskTitle == nil && !isScanningBands else {
            showToast(isScanningBands ? t("正在扫描周边频段，请稍候...", "Band scan in progress...") : t("上一条控制指令正在执行，请稍候...", "Previous command running..."))
            return false
        }
        activeControlTaskTitle = taskTitle
        defer { activeControlTaskTitle = nil }
        do {
            let ok = try await operation()
            if ok {
                showToast(successMsg)
                if refreshAfter {
                    await pollRouterAndLatency(force: true)
                }
                return true
            } else {
                showToast("\(failMsg)\(t("（指令未生效）", " (not applied)"))")
                return false
            }
        } catch {
            showToast("\(failMsg): \(error.localizedDescription)")
            return false
        }
    }

    public func applyBandLock(lteBands: [String], nr5gBands: [String]) async {
        if isDemoMode {
            snapshot.lockedNR5GBands = nr5gBands
            snapshot.lockedLTEBands = lteBands
            snapshot.band = nr5gBands.first?.lowercased() ?? lteBands.first?.lowercased()
            showToast(t("演示：已应用频段锁定", "Demo: Band lock applied"))
            return
        }
        let count = lteBands.count + nr5gBands.count
        let msg = count == 0
            ? t("已解锁全部 4G/5G 频段", "All 4G/5G bands unlocked")
            : t("已下发频段锁定（共 \(count) 个频段）", "Band lock applied (\(count) band(s))")
        await runControlAction(
            taskTitle: count == 0 ? t("正在解锁全部频段...", "Unlocking all bands...") : t("正在锁定 5G/4G 频段...", "Locking 5G/4G bands..."),
            successMsg: msg,
            failMsg: t("频段锁定下发失败", "Band lock failed")
        ) {
            try await self.nc03Client.setBandLock(lteBands: lteBands, nr5gBands: nr5gBands)
        }
    }

    public func unlockAllBands() async {
        await applyBandLock(lteBands: [], nr5gBands: [])
    }

    public func updateNR5GConfigMode(_ mode: String) async {
        let prev = snapshot.nr5gConfigMode
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) {
            snapshot.nr5gConfigMode = mode
        }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: t("正在切换 5G 模式为 \(mode.uppercased())...", "Switching 5G mode to \(mode.uppercased())..."),
            successMsg: t("5G 模式已切换为 \(mode.uppercased())", "5G mode switched to \(mode.uppercased())"),
            failMsg: t("5G 模式切换失败", "5G mode switch failed")
        ) {
            try await self.nc03Client.setNR5GConfigMode(mode)
        }
        if !ok { snapshot.nr5gConfigMode = prev }
    }

    public func updatePreferredNetworkMode(_ acqOrder: String) async {
        let prev = snapshot.acqOrder
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) {
            snapshot.acqOrder = acqOrder
        }
        if isDemoMode {
            showToast(t("演示：网络制式已切换", "Demo: Network mode switched"))
            return
        }
        let label: String = {
            switch acqOrder.lowercased() {
            case "5g only": return t("仅 5G", "5G Only")
            case "4g only": return t("仅 4G", "4G Only")
            case "auto":    return t("5G/4G 自动", "5G/4G Auto")
            default:        return acqOrder
            }
        }()
        let ok = await runControlAction(
            taskTitle: t("正在切换网络制式为 \(label)...", "Switching network mode to \(label)..."),
            successMsg: t("网络制式已切换为 \(label)", "Network mode set to \(label)"),
            failMsg: t("网络制式切换失败", "Network mode switch failed")
        ) {
            try await self.nc03Client.setPreferredNetworkMode(acqOrder)
        }
        if !ok { snapshot.acqOrder = prev }
    }

    public func redialForNewIP() async {
        if isDemoMode {
            showToast(t("演示：已触发蜂窝重拨刷新 IP", "Demo: Cellular redial triggered"))
            return
        }
        guard snapshot.isConnectedToNC03 else {
            showToast(t("当前未连接到 NC03 (192.168.0.1)", "Not connected to NC03 (192.168.0.1)"))
            return
        }
        guard snapshot.isLoggedIn else {
            showToast(t("尚未登录 NC03，请在「设置」确认管理密码", "Not logged in to NC03"))
            return
        }
        guard !isRedialing && activeControlTaskTitle == nil else { return }
        isRedialing = true
        activeControlTaskTitle = t("正在断开移动数据重拨换 IP...", "Redialing cellular link...")
        defer {
            isRedialing = false
            activeControlTaskTitle = nil
        }
        showToast(t("正在断开移动数据重拨换 IP...", "Redialing cellular link..."))
        do {
            _ = try await nc03Client.setMobileData(enabled: false)
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            let ok = try await nc03Client.setMobileData(enabled: true)
            showToast(ok ? t("重拨成功，正在刷新公网出口 IP...", "Redialed, refreshing public IP...") : t("重拨恢复指令未确认", "Redial recovery unconfirmed"))
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await pollRouterAndLatency(force: true)
            await refreshPublicIP(force: true)
        } catch {
            showToast(t("断网重拨失败: \(error.localizedDescription)", "Redial failed: \(error.localizedDescription)"))
        }
    }

    public func toggleMobileData(_ enabled: Bool) async {
        let prev = snapshot.mobileDataEnabled
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.mobileDataEnabled = enabled }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启移动数据...", "Enabling mobile data...") : t("正在关闭移动数据...", "Disabling mobile data..."),
            successMsg: enabled ? t("移动数据已开启", "Mobile data enabled") : t("移动数据已关闭", "Mobile data disabled"),
            failMsg: t("移动数据开关失败", "Mobile data toggle failed")
        ) { try await self.nc03Client.setMobileData(enabled: enabled) }
        if !ok { snapshot.mobileDataEnabled = prev }
    }

    public func toggleDataRoaming(_ enabled: Bool) async {
        let prev = snapshot.dataRoamingEnabled
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.dataRoamingEnabled = enabled }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启数据漫游...", "Enabling data roaming...") : t("正在关闭数据漫游...", "Disabling data roaming..."),
            successMsg: enabled ? t("数据漫游已开启", "Data roaming enabled") : t("数据漫游已关闭", "Data roaming disabled"),
            failMsg: t("数据漫游开关失败", "Data roaming toggle failed")
        ) { try await self.nc03Client.setDataRoaming(enabled: enabled) }
        if !ok { snapshot.dataRoamingEnabled = prev }
    }

    public func toggleFastBoot(_ enabled: Bool) async {
        let prev = snapshot.fastBootEnabled
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.fastBootEnabled = enabled }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启快启待机...", "Enabling fast boot...") : t("正在关闭快启待机...", "Disabling fast boot..."),
            successMsg: enabled ? t("已开启快启待机", "Fast boot enabled") : t("已关闭快启待机", "Fast boot disabled"),
            failMsg: t("快启待机设置失败", "Fast boot toggle failed")
        ) { try await self.nc03Client.setFastBoot(enabled: enabled) }
        if !ok { snapshot.fastBootEnabled = prev }
    }

    public func rebootRouter() async {
        if isDemoMode {
            showToast(t("演示：远程重启指令", "Demo: Reboot command"))
            return
        }
        await runControlAction(
            taskTitle: t("正在发送远程软重启指令...", "Sending reboot command..."),
            successMsg: t("重启指令已发送，NC03 将在约 30 秒后恢复连接", "Reboot sent; NC03 back in ~30s"),
            failMsg: t("远程重启失败", "Reboot failed"),
            refreshAfter: false
        ) { try await self.nc03Client.rebootDevice() }
    }

    public func updatePowerSavingMode(_ mode: String) async {
        let prev = snapshot.powerSavingMode
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.powerSavingMode = mode }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: mode == "eco" ? t("正在切换 ECO 省电模式...", "Switching to ECO...") : t("正在恢复标准性能模式...", "Restoring Normal..."),
            successMsg: mode == "eco" ? t("已切换为 ECO 省电模式", "Switched to ECO mode") : t("已切换为标准性能模式", "Switched to Normal mode"),
            failMsg: t("电源策略切换失败", "Power mode update failed")
        ) { try await self.nc03Client.setPowerSavingMode(mode) }
        if !ok { snapshot.powerSavingMode = prev }
    }

    public func updateAutoSleep(_ timer: String) async {
        let prev = snapshot.autoSleepTimer
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.autoSleepTimer = timer }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: timer == "0" ? t("正在关闭自动休眠...", "Disabling auto sleep...") : t("正在设置自动休眠为 \(timer)...", "Setting auto sleep (\(timer))..."),
            successMsg: timer == "0" ? t("已关闭无连接自动休眠", "Auto sleep disabled") : t("自动休眠已设为 \(timer)", "Auto sleep set to \(timer)"),
            failMsg: t("自动休眠设置失败", "Auto sleep update failed")
        ) { try await self.nc03Client.setAutoSleep(timer: timer) }
        if !ok { snapshot.autoSleepTimer = prev }
    }

    public func updateLCDTurnOffTime(_ secs: String) async {
        let prev = snapshot.lcdTurnOffSeconds
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.lcdTurnOffSeconds = secs }
        if isDemoMode { return }
        let isEco = (snapshot.powerSavingMode == "eco")
        let ok = await runControlAction(
            taskTitle: t("正在设置屏幕熄屏时间 (\(secs)s)...", "Setting screen timeout (\(secs)s)..."),
            successMsg: t("屏幕熄屏时间已设为 \(secs) 秒", "Screen timeout set to \(secs)s"),
            failMsg: t("熄屏时间设置失败", "Screen timeout update failed")
        ) { try await self.nc03Client.setLCDTurnOffTime(seconds: secs, isEco: isEco) }
        if !ok { snapshot.lcdTurnOffSeconds = prev }
    }

    public func toggleACAutoStart(_ enabled: Bool) async {
        let prev = snapshot.acAutoStartEnabled
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.acAutoStartEnabled = enabled }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启插电自动开机...", "Enabling auto power-on...") : t("正在关闭插电自动开机...", "Disabling auto power-on..."),
            successMsg: enabled ? t("已开启插电自动开机", "Auto power-on enabled") : t("已关闭插电自动开机", "Auto power-on disabled"),
            failMsg: t("插电自动开机设置失败", "Auto power-on update failed")
        ) { try await self.nc03Client.setACAutoStart(enabled: enabled) }
        if !ok { snapshot.acAutoStartEnabled = prev }
    }

    public func updateWifiTxPower(_ level: String) async {
        let prev = snapshot.wifiTxPowerLevel
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.wifiTxPowerLevel = level }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: t("正在调整 Wi-Fi 发射功率...", "Updating Wi-Fi TX power..."),
            successMsg: t("Wi-Fi 发射功率已更新", "Wi-Fi TX power updated"),
            failMsg: t("Wi-Fi 发射功率设置失败", "Wi-Fi TX power failed")
        ) { try await self.nc03Client.setWifiTxPower(level: level) }
        if !ok { snapshot.wifiTxPowerLevel = prev }
    }

    public func updateWifiPrivacy(isolate: String, priSwitch: String) async {
        if isDemoMode { return }
        await runControlAction(
            taskTitle: t("正在更新 Wi-Fi 访问隔离策略...", "Updating Wi-Fi isolation..."),
            successMsg: t("Wi-Fi 隔离策略已更新", "Wi-Fi isolation updated"),
            failMsg: t("Wi-Fi 隔离策略设置失败", "Wi-Fi isolation failed")
        ) { try await self.nc03Client.setWifiPrivacySeparator(isolate: isolate, priSwitch: priSwitch) }
    }

    public func recoverWifiNow() async {
        if isDemoMode {
            showToast(t("演示：强制重启 5GHz Wi-Fi", "Demo: 5GHz AP Rescue sent"))
            return
        }
        let ssid = snapshot.rawMGDBPreview["wifi_ssid_0"] ?? "Zero"
        await runControlAction(
            taskTitle: t("正在退出 ECO 并强制重启 5GHz Wi-Fi...", "Exiting ECO & restarting 5GHz AP..."),
            successMsg: t("已下发退出 ECO 并重启 5GHz Wi-Fi 指令", "5GHz Wi-Fi AP recovery sent"),
            failMsg: t("Wi-Fi 强制恢复失败", "Wi-Fi recovery failed")
        ) { try await self.nc03Client.forceRecoverWifi(ssid: ssid) }
    }

    public func toggleUSBTethering(_ enabled: Bool) async {
        let prev = snapshot.usbTetheringEnabled
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.usbTetheringEnabled = enabled }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: enabled ? t("正在开启 USB-C 共享...", "Enabling USB-C tethering...") : t("正在关闭 USB-C 共享...", "Disabling USB-C tethering..."),
            successMsg: enabled ? t("USB-C 有线网络共享已开启", "USB-C tethering enabled") : t("USB-C 有线网络共享已关闭", "USB-C tethering disabled"),
            failMsg: t("USB 共享设置失败", "USB tethering toggle failed")
        ) { try await self.nc03Client.setUSBTethering(enabled: enabled) }
        if !ok { snapshot.usbTetheringEnabled = prev }
    }

    public func updateUSBSpeedType(_ speed: String) async {
        let prev = snapshot.usbSpeedType
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) { snapshot.usbSpeedType = speed }
        if isDemoMode { return }
        let ok = await runControlAction(
            taskTitle: t("正在切换 USB \(speed) 模式...", "Switching to USB \(speed)..."),
            successMsg: t("USB 速率模式已切换为 USB \(speed)", "USB speed switched to USB \(speed)"),
            failMsg: t("USB 速率切换失败", "USB speed switch failed")
        ) { try await self.nc03Client.setUSBSpeedType(speed) }
        if !ok { snapshot.usbSpeedType = prev }
    }

    public func applyIPPassthrough(enabled: Bool, lanType: String) async {
        if isDemoMode {
            snapshot.isBridgeMode = enabled
            snapshot.ipPassthroughLanType = lanType
            showToast(t("演示：已更新 IP 透传状态", "Demo: Bridge setting updated"))
            return
        }
        await runControlAction(
            taskTitle: t("正在配置 IP 透传并准备重启...", "Configuring bridge & reboot..."),
            successMsg: enabled ? t("已开启 IP 透传（\(lanType)）", "Bridge enabled (\(lanType))") : t("已关闭 IP 透传", "Bridge disabled"),
            failMsg: t("IP 透传设置失败", "Bridge update failed"),
            refreshAfter: false
        ) { try await self.nc03Client.setIPPassthrough(enabled: enabled, lanType: lanType) }
    }

    public func setDHCPServerEnabled(_ enabled: Bool) async {
        let prev = snapshot.dhcpServerEnabled
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) {
            snapshot.dhcpServerEnabled = enabled
        }
        if isDemoMode {
            showToast(enabled ? t("演示：已开启 DHCP 服务器", "Demo: DHCP server enabled") : t("演示：已关闭 DHCP（旁路由模式）", "Demo: DHCP disabled (Side Router)"))
            return
        }
        let ok = await runControlAction(
            taskTitle: enabled
                ? t("正在开启 DHCP 服务器并重启 NC03...", "Enabling DHCP server & rebooting NC03...")
                : t("正在关闭 DHCP 服务器并重启 NC03...", "Disabling DHCP server & rebooting NC03..."),
            successMsg: enabled
                ? t("已开启 NC03 DHCP 服务器，设备正在重启", "NC03 DHCP server enabled; rebooting")
                : t("已关闭 NC03 DHCP 服务器，设备正在重启（重启后可由 Surge / 旁路由接管 DHCP）", "NC03 DHCP server disabled; rebooting for Surge / side-router takeover"),
            failMsg: t("DHCP 服务器设置失败", "DHCP server update failed"),
            refreshAfter: false
        ) { try await self.nc03Client.setDHCPServerEnabled(enabled) }
        if !ok {
            snapshot.dhcpServerEnabled = prev
        }
    }

    public func setIPv6Enabled(_ enabled: Bool) async {
        let prevEnabled = snapshot.ipv6Enabled
        let prevType = snapshot.activeProfileIPType
        if snapshot.isConnectedToNC03 && (snapshot.isLoggedIn || isDemoMode) {
            snapshot.ipv6Enabled = enabled
            snapshot.activeProfileIPType = enabled ? "ipv4v6" : "ipv4"
        }
        if isDemoMode {
            showToast(enabled ? t("演示：已开启 IPv4/IPv6 双栈", "Demo: IPv4/IPv6 enabled") : t("演示：已关闭 IPv6（仅 IPv4）", "Demo: IPv6 disabled (IPv4-only)"))
            return
        }
        let ok = await runControlAction(
            taskTitle: enabled
                ? t("正在开启 IPv4/IPv6 双栈...", "Enabling IPv4/IPv6 dual-stack...")
                : t("正在关闭 IPv6（切换为仅 IPv4）...", "Disabling IPv6 (switching to IPv4-only)..."),
            successMsg: enabled
                ? t("已开启 IPv4/IPv6 双栈（基带将短时重连）", "IPv4/IPv6 dual-stack enabled (brief redial)")
                : t("已关闭 IPv6（切换为仅 IPv4，防止绕过 Surge）", "IPv6 disabled (IPv4-only to prevent Surge bypass)"),
            failMsg: t("IPv6 设置失败", "IPv6 update failed")
        ) { try await self.nc03Client.setIPv6Enabled(enabled) }
        if !ok {
            snapshot.ipv6Enabled = prevEnabled
            snapshot.activeProfileIPType = prevType
        }
    }

    public func suggestedCandidateBands(is5G: Bool) -> [String] {
        let imsi = snapshot.simIMSI.trimmingCharacters(in: .whitespacesAndNewlines)
        let opUpper = (snapshot.operatorName + " " + snapshot.simSPN).uppercased()

        let preferred: [String]
        if imsi.hasPrefix("46000") || imsi.hasPrefix("46002") || imsi.hasPrefix("46004") || imsi.hasPrefix("46007") || imsi.hasPrefix("46008")
            || opUpper.contains("移动") || opUpper.contains("CMCC") {
            preferred = is5G ? ["N28", "N41", "N79"] : ["B3", "B8", "B38", "B41"]
        } else if imsi.hasPrefix("46001") || imsi.hasPrefix("46003") || imsi.hasPrefix("46005") || imsi.hasPrefix("46006") || imsi.hasPrefix("46009") || imsi.hasPrefix("46011")
            || opUpper.contains("联通") || opUpper.contains("电信") || opUpper.contains("CUCC") || opUpper.contains("CTCC") {
            preferred = is5G ? ["N1", "N28", "N78"] : ["B1", "B3", "B5", "B8"]
        } else if imsi.hasPrefix("46015") || opUpper.contains("广电") {
            preferred = is5G ? ["N28", "N41", "N79"] : ["B3", "B8", "B38", "B41"]
        } else {
            preferred = is5G ? ["N1", "N3", "N28", "N41", "N77", "N78", "N79"] : ["B1", "B3", "B5", "B8", "B28", "B38", "B41"]
        }

        let available = is5G ? snapshot.availableNR5GBands : snapshot.availableLTEBands
        guard !available.isEmpty else { return preferred }
        let availSet = Set(available)
        let filtered = preferred.filter { availSet.contains($0) }
        return filtered.isEmpty ? Array(available.prefix(5)) : filtered
    }

    public func startBandScan(scan5G: Bool) {
        if isDemoMode {
            showToast(t("演示模式已载入实测频段排行", "Demo band ranking loaded"))
            return
        }
        guard snapshot.isConnectedToNC03 else {
            showToast(t("当前未连接到 NC03 (192.168.0.1)", "Not connected to NC03 (192.168.0.1)"))
            return
        }
        guard snapshot.isLoggedIn else {
            showToast(t("尚未登录 NC03，请在「设置」确认管理密码", "Not logged in to NC03"))
            return
        }
        guard !isControlBusy && !isScanningBands else { return }

        let candidates = suggestedCandidateBands(is5G: scan5G)
        guard !candidates.isEmpty else {
            showToast(t("未检测到可探测的\(scan5G ? " 5G" : " 4G") 频段", "No scannable \(scan5G ? "5G" : "4G") bands"))
            return
        }

        let prevLTE = snapshot.lockedLTEBands
        let prevNR = snapshot.lockedNR5GBands

        var orderedCandidates = candidates
        var alreadyLockedFirst = false
        if scan5G, prevLTE.isEmpty, prevNR.count == 1, let curIdx = orderedCandidates.firstIndex(of: prevNR[0]) {
            let first = orderedCandidates.remove(at: curIdx)
            orderedCandidates.insert(first, at: 0)
            alreadyLockedFirst = true
        } else if !scan5G, prevNR.isEmpty, prevLTE.count == 1, let curIdx = orderedCandidates.firstIndex(of: prevLTE[0]) {
            let first = orderedCandidates.remove(at: curIdx)
            orderedCandidates.insert(first, at: 0)
            alreadyLockedFirst = true
        }

        isScanningBands = true
        bandScanResults = []
        bandScanProgressText = t(
            "准备扫描 \(orderedCandidates.count) 个\(scan5G ? "5G" : "4G")频段...",
            "Preparing \(orderedCandidates.count) \(scan5G ? "5G" : "4G") bands..."
        )

        bandScanTask = Task { [weak self] in
            guard let self else { return }
            var results: [BandScanResult] = []
            var encounteredError: String? = nil

            for (idx, band) in orderedCandidates.enumerated() {
                if Task.isCancelled { break }
                let skipLockSwitch = (idx == 0 && alreadyLockedFirst)

                if !skipLockSwitch {
                    self.bandScanProgressText = self.t(
                        "正在切至 \(band) (\(idx + 1)/\(orderedCandidates.count)) · 等待基带驻留...",
                        "Switching to \(band) (\(idx + 1)/\(orderedCandidates.count))..."
                    )
                    do {
                        _ = try await self.nc03Client.setBandLock(
                            lteBands: scan5G ? [] : [band],
                            nr5gBands: scan5G ? [band] : []
                        )
                    } catch {
                        encounteredError = error.localizedDescription
                        break
                    }
                    try? await Task.sleep(nanoseconds: 3_500_000_000)
                    if Task.isCancelled { break }
                } else {
                    self.bandScanProgressText = self.t(
                        "正在采样当前频段 \(band) (1/\(orderedCandidates.count))...",
                        "Sampling current band \(band) (1/\(orderedCandidates.count))..."
                    )
                }

                let maxPolls = skipLockSwitch ? 2 : 10
                let pollIntervalNs: UInt64 = skipLockSwitch ? 800_000_000 : 1_000_000_000
                var validSamples: [(rsrp: Int, rsrq: Double?, sinr: Double?, sigLevel: Int, sysmode: String)] = []

                for attempt in 0..<maxPolls {
                    if Task.isCancelled { break }
                    if let m = try? await self.nc03Client.probeRadioMetrics() {
                        let sysLower = m.sysmode.lowercased()
                        let modeMatched = scan5G
                            ? (sysLower.contains("nr") || sysLower.contains("5g"))
                            : (sysLower.contains("lte") || sysLower.contains("4g"))
                        let isOnline = (m.dialStatus.lowercased() == "connected" || m.sigLevel > 0)
                        if modeMatched && isOnline, let rsrp = m.rsrp {
                            validSamples.append((rsrp, m.rsrq, m.sinr, m.sigLevel, m.sysmode))
                            self.bandScanProgressText = self.t(
                                "已驻留 \(band) (\(idx + 1)/\(orderedCandidates.count)) · 采样 RSRP/SINR...",
                                "Locked \(band) (\(idx + 1)/\(orderedCandidates.count)) · sampling..."
                            )
                            let sinrCount = validSamples.filter { $0.sinr != nil }.count
                            if (validSamples.count >= 2 && sinrCount >= 1) || validSamples.count >= 3 {
                                break
                            }
                        }
                    }
                    if attempt + 1 < maxPolls {
                        try? await Task.sleep(nanoseconds: pollIntervalNs)
                    }
                }

                let isCovered = !validSamples.isEmpty
                let avgRSRP: Int? = isCovered
                    ? Int((Double(validSamples.reduce(0) { $0 + $1.rsrp }) / Double(validSamples.count)).rounded())
                    : nil
                let rsrqVals = validSamples.compactMap { $0.rsrq }
                let avgRSRQ: Double? = rsrqVals.isEmpty ? nil : (rsrqVals.reduce(0, +) / Double(rsrqVals.count))
                let sinrVals = validSamples.compactMap { $0.sinr }
                let avgSINR: Double? = sinrVals.isEmpty ? nil : (sinrVals.reduce(0, +) / Double(sinrVals.count))
                let bestSig = validSamples.map(\.sigLevel).max() ?? 0
                let sampleSys = validSamples.last?.sysmode ?? ""
                let score: Double = isCovered ? Double(avgRSRP ?? -140) + (avgSINR ?? 0.0) * 1.5 : -999.0

                let entry = BandScanResult(
                    band: band,
                    is5G: scan5G,
                    isCovered: isCovered,
                    rsrp: avgRSRP,
                    rsrq: avgRSRQ,
                    sinr: avgSINR,
                    signalLevel: bestSig,
                    sysmode: sampleSys,
                    score: score
                )
                results.append(entry)
                results.sort {
                    if $0.isCovered != $1.isCovered { return $0.isCovered }
                    return $0.score > $1.score
                }
                self.bandScanResults = results
            }

            let wasCancelled = Task.isCancelled
            self.bandScanProgressText = self.t("正在恢复原锁频设置...", "Restoring previous band lock...")
            _ = try? await self.nc03Client.setBandLock(lteBands: prevLTE, nr5gBands: prevNR)
            try? await Task.sleep(nanoseconds: 1_500_000_000)

            self.bandScanProgressText = nil
            self.isScanningBands = false
            self.bandScanTask = nil
            await self.pollRouterAndLatency(force: true)

            if wasCancelled {
                self.showToast(self.t("扫描已停止，已恢复原锁频设置", "Scan stopped; prior lock restored"))
            } else if let err = encounteredError, results.isEmpty {
                self.showToast(self.t("频段扫描失败: \(err)", "Band scan failed: \(err)"))
            } else if let best = results.first(where: { $0.isCovered }), let rsrp = best.rsrp {
                let sinrText = best.sinr.map { String(format: "%.1fdB", $0) } ?? "--"
                self.showToast(self.t(
                    "扫描完成！最优频段: \(best.band) (\(rsrp)dBm / SINR \(sinrText))",
                    "Best band: \(best.band) (\(rsrp)dBm / SINR \(sinrText))"
                ))
            } else {
                self.showToast(self.t("扫描完成，未测到稳定信号", "No stable signal on candidates"))
            }
        }
    }

    public func stopBandScan() {
        bandScanTask?.cancel()
        if isScanningBands {
            bandScanProgressText = t("正在停止并恢复原锁频...", "Stopping & restoring band lock...")
        }
    }

    // MARK: - Telemetry Loops
    private func startLoops() {
        Task {
            await pollRouterAndLatency(force: true)
            await refreshPublicIP(force: true)
        }
        startLoopsIfNeeded()
    }

    private func startLoopsIfNeeded() {
        guard speedTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.onSecondTick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        speedTimer = timer
    }

    private func onSecondTick() async {
        guard isAppActive && !isDemoMode else { return }
        tickCounter += 1

        let sample = systemTelemetry.sampleSpeed(preferredSubnetPrefix: "192.168.0.")
        localIP = sample.localIP
        activeInterfaceName = sample.interfaceName

        let now = ProcessInfo.processInfo.systemUptime
        let isVerifiedNC03 = sample.onNC03Subnet
            && snapshot.isConnectedToNC03
            && lastVerifiedNC03Uptime > 0
            && (now - lastVerifiedNC03Uptime) <= 30.0
        let age = now - lastRouterDeltaTime
        let targetRouterDown: Double
        let targetRouterUp: Double
        if !snapshot.isConnectedToNC03 || now > routerSpeedValidUntil {
            targetRouterDown = 0
            targetRouterUp = 0
        } else if age <= 10.0 {
            targetRouterDown = routerDownloadBps
            targetRouterUp = routerUploadBps
        } else {
            let factor = max(0.0, 1.0 - (age - 10.0) / 4.0)
            targetRouterDown = routerDownloadBps * factor
            targetRouterUp = routerUploadBps * factor
        }
        smoothedRouterDownBps = (targetRouterDown == 0 && smoothedRouterDownBps < 512)
            ? 0
            : (smoothedRouterDownBps * 0.45 + targetRouterDown * 0.55)
        smoothedRouterUpBps = (targetRouterUp == 0 && smoothedRouterUpBps < 512)
            ? 0
            : (smoothedRouterUpBps * 0.45 + targetRouterUp * 0.55)

        let down = max(isVerifiedNC03 ? sample.downloadBps : 0, smoothedRouterDownBps)
        let up = max(isVerifiedNC03 ? sample.uploadBps : 0, smoothedRouterUpBps)

        currentDownloadBps = down
        currentUploadBps = up
        if isVerifiedNC03 && down > peakDownloadBps { peakDownloadBps = down }

        speedHistory.append(SpeedSample(timestamp: Date(), downloadBps: down, uploadBps: up))
        if speedHistory.count > 60 {
            speedHistory.removeFirst(speedHistory.count - 60)
        }

        if isVerifiedNC03 {
            ledger.recordMacSample(deltaRx: sample.deltaRx, deltaTx: sample.deltaTx, currentDownloadBps: down)
        }
        if tickCounter % 3 == 0 {
            refreshLedgerSummary()
        }

        let mbps = (down * 8.0) / 1_000_000.0
        if snapshot.signalLevel >= 3 && mbps > 0.85 && mbps < 1.15 {
            consecutiveCappedSamples += 1
        } else if mbps > 2.5 {
            consecutiveCappedSamples = 0
        }
        fupSuspected = consecutiveCappedSamples >= 12

        if tickCounter % 2 == 0 && !isControlBusy && !isScanningBands {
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
        async let hop1 = SystemTelemetry.measureDirectTCPLatencyMs(host: "192.168.0.1", port: 80, bindSubnetPrefix: "192.168.0.", timeout: 1.5)
        async let hop2 = SystemTelemetry.measureTCPLatencyMs(host: "1.1.1.1", port: 443, timeout: 2.0)

        let (lanMs, wanMs) = await (hop1, hop2)
        self.lanLatencyMs = lanMs
        self.wanLatencyMs = wanMs

        let onSubnet = localIP.hasPrefix("192.168.0.")
        guard lanMs != nil || onSubnet || force else {
            snapshot.isConnectedToNC03 = false
            linkMedium = .standby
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
            if snapshot.isConnectedToNC03 {
                lastVerifiedNC03Uptime = ProcessInfo.processInfo.systemUptime
            }
            if let rx = snapshot.lifetimeRxBytes, let tx = snapshot.lifetimeTxBytes {
                let now = ProcessInfo.processInfo.systemUptime
                if let prevRx = lastRouterRxBytes, let prevTx = lastRouterTxBytes, let prevT = lastRouterBytesTime {
                    let dt = now - prevT
                    if rx > prevRx || tx > prevTx {
                        let minFlushSec: Double = hasRouterFlushAnchor ? 4.8 : 5.0
                        let effectiveDt = max(dt, minFlushSec)
                        if dt >= 0.5 && dt <= 35.0 {
                            routerDownloadBps = rx >= prevRx ? Double(rx - prevRx) / effectiveDt : 0
                            routerUploadBps = tx >= prevTx ? Double(tx - prevTx) / effectiveDt : 0
                            lastRouterDeltaTime = now
                            routerSpeedValidUntil = now + 14.0
                        }
                        hasRouterFlushAnchor = true
                        lastRouterRxBytes = rx
                        lastRouterTxBytes = tx
                        lastRouterBytesTime = now
                    } else if dt > 35.0 {
                        hasRouterFlushAnchor = false
                        lastRouterRxBytes = rx
                        lastRouterTxBytes = tx
                        lastRouterBytesTime = now
                        routerDownloadBps = 0
                        routerUploadBps = 0
                    }
                } else {
                    hasRouterFlushAnchor = false
                    lastRouterRxBytes = rx
                    lastRouterTxBytes = tx
                    lastRouterBytesTime = now
                    lastRouterDeltaTime = now
                }
            }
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
            let now = ProcessInfo.processInfo.systemUptime
            let recentlyVerified = lastVerifiedNC03Uptime > 0 && (now - lastVerifiedNC03Uptime) <= 30.0
            snapshot.isConnectedToNC03 = (lanMs != nil || onSubnet) && recentlyVerified
            snapshot.diagnosticStatus = t(
                "连接 192.168.0.1 异常: \(error.localizedDescription)",
                "192.168.0.1 connection error: \(error.localizedDescription)"
            )
            linkMedium = snapshot.isConnectedToNC03
                ? SystemTelemetry.inferPhysicalMedium(interfaceName: activeInterfaceName, onNC03Subnet: onSubnet, snapshot: snapshot)
                : .standby
        }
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

    // MARK: - Demo Showcase Data (for Offline UI / Simulator Preview)
    public func applyDemoShowcaseData() {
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
            ConnectedClient(hostname: "iPhone Duo", ip: "192.168.0.28", mac: "AA:BB:CC:10:01:28", band: "5GHz"),
            ConnectedClient(hostname: "MacBook Pro", ip: "192.168.0.25", mac: "AA:BB:CC:10:01:25", band: "USB-C")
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
        snap.rawMGDBPreview = [
            "device_product_name": "NC03",
            "device_software_version": "NC03_8.00.46",
            "device_battery_percent": "76",
            "device_battery_voltage": "3990",
            "device_battery_temperature": "31",
            "mnet_sysmode": "nr5g",
            "mnet_sub_sysmode": "nr5g",
            "mnet_acqorder": "5g only",
            "mnet_band": "n41",
            "mnet_rsrp": "-86",
            "mnet_sinr": "16.2",
            "mnet_ca_status": "active",
            "wifi_5g_sub_freq": "w5_23",
            "wifi_country": "cn"
        ]
        snap.diagnosticStatus = "Connected to NC03 · Demo Showcase Ready · Fields=14"

        self.snapshot = snap
        self.linkMedium = .wifi_5GHz
        self.localIP = "192.168.0.28"
        self.lanLatencyMs = 2.4
        self.wanLatencyMs = 14.8
        self.publicIP = PublicIPInfo(ip: "203.0.113.42", countryCode: "HK", city: "Hong Kong", isp: "Cloudflare Edge", asn: "AS13335")
        self.currentDownloadBps = 42.6 * 1024 * 1024
        self.currentUploadBps = 9.4 * 1024 * 1024
        self.peakDownloadBps = 54.25 * 1024 * 1024
        self.todayMacBytes = 1_940_000_000
        self.monthMacBytes = 41_200_000_000
        self.monthLedgerTotalBytes = 98_420_000_000

        let now = Date()
        self.speedHistory = (0..<60).map { idx in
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

        let dailyGBs: [Double] = [2.1, 4.8, 3.2, 6.5, 1.4, 8.9, 5.1, 2.7, 7.4, 4.3, 9.6, 6.1, 3.8, 10.4, 5.9, 2.5, 11.2, 3.68]
        self.monthGrid = (1...31).map { day in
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
            }
            return DayThroughputRecord(dateKey: dateKey, macRxBytes: 0, macTxBytes: 0, routerDeltaBytes: 0, peakDownloadBps: 0, isFuture: true)
        }

        self.bandScanResults = [
            BandScanResult(band: "N41", is5G: true, isCovered: true, rsrp: -86, rsrq: -9.5, sinr: 16.2, signalLevel: 4, sysmode: "nr5g", score: -61.7),
            BandScanResult(band: "N28", is5G: true, isCovered: true, rsrp: -94, rsrq: -11.0, sinr: 11.4, signalLevel: 3, sysmode: "nr5g", score: -76.9),
            BandScanResult(band: "N79", is5G: true, isCovered: true, rsrp: -103, rsrq: -13.0, sinr: 5.8, signalLevel: 2, sysmode: "nr5g", score: -94.3)
        ]
    }

    public func renderShowcaseImage() -> UIImage? {
        IOSRenderMode.isSnapshotExport = true
        defer { IOSRenderMode.isSnapshotExport = false }
        let poster = IOSShowcasePosterView(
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
        let renderer = ImageRenderer(content: poster)
        renderer.scale = 2.0
        return renderer.uiImage
    }
}
