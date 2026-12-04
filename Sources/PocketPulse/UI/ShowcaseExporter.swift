import SwiftUI
import AppKit

public struct ShowcasePosterView: View {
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

            Circle()
                .fill(Color.cyan.opacity(0.22))
                .frame(width: 220, height: 220)
                .blur(radius: 55)
                .offset(x: -110, y: -90)

            Circle()
                .fill(Color.indigo.opacity(0.25))
                .frame(width: 220, height: 220)
                .blur(radius: 60)
                .offset(x: 120, y: 100)

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(snapshot.productName)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white)
                        let bandSuffix = snapshot.band.map { " · \($0)" } ?? ""
                        Text("\(snapshot.localizedSimSlotBadge) · \(snapshot.networkTypeBadge)\(bandSuffix) · \(medium.displayTitle)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.cyan)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Text(snapshot.batteryPercent.map { "🔋 \($0)%" } ?? "🔋 --%")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        if snapshot.batterySafeChargeEnabled {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(Color.green)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .foregroundStyle(Color.white)
                }

                Divider().overlay(Color.white.opacity(0.15))

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("实时下行速率", "Download Speed"))
                            .font(.system(size: 10))
                            .foregroundStyle(Color.white.opacity(0.65))
                        Text(ByteFormatter.speedString(downloadBps))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white)
                        Text(L10n.t("峰值 \(ByteFormatter.mbpsString(peakDownloadBps))", "Peak \(ByteFormatter.mbpsString(peakDownloadBps))"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color.cyan)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(L10n.t("实时上行速率", "Upload Speed"))
                            .font(.system(size: 10))
                            .foregroundStyle(Color.white.opacity(0.65))
                        Text(ByteFormatter.speedString(uploadBps))
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.92))
                        Text(L10n.t("实时流量与射频看板", "Live RF & Usage Telemetry"))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color.mint)
                    }
                }

                HStack(spacing: 10) {
                    statPill(title: L10n.t("1天流量", "Today"), value: ByteFormatter.volumeString(dayBytes))
                    statPill(title: L10n.t("1个月总流量", "This Month"), value: ByteFormatter.volumeString(monthBytes))
                    statPill(
                        title: L10n.t("双跳延迟", "Dual-Hop Ping"),
                        value: "\(lanLatencyMs.map { String(format: "%.1fms", $0) } ?? "-") / \(wanLatencyMs.map { String(format: "%.0fms", $0) } ?? "-")"
                    )
                }

                if let lifetime = snapshot.lifetimeTotalBytes, lifetime > 0 {
                    let rx = snapshot.lifetimeRxBytes ?? 0
                    let tx = snapshot.lifetimeTxBytes ?? 0
                    let denom = max(1.0, Double(rx + tx))
                    let rxPct = Int((Double(rx) / denom * 100.0).rounded())
                    let txPct = max(0, 100 - rxPct)
                    Text("\(L10n.t("生涯总吞吐", "Lifetime Traffic")) \(ByteFormatter.volumeString(lifetime)) · ↓\(rxPct)% / ↑\(txPct)%")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.cyan.opacity(0.88))
                }

                HStack {
                    Text("\(publicIP.flagEmoji) \(L10n.t("出口 IP", "Exit IP")): \(ByteFormatter.maskedIP(publicIP.ip))")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.78))
                    Spacer()
                    Text("PocketPulse · macOS")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.45))
                }
            }
            .padding(20)
            .background(.ultraThinMaterial.opacity(0.35), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        LinearGradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1
                    )
            )
            .padding(16)
        }
        .frame(width: 400, height: 288)
    }

    private func statPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundStyle(Color.white.opacity(0.6))
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

@MainActor
public enum ShowcaseExporter {
    public static func copyToClipboard(view: ShowcasePosterView) -> Bool {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        guard let nsImage = renderer.nsImage else { return false }
        let pb = NSPasteboard.general
        pb.clearContents()
        return pb.writeObjects([nsImage])
    }
}
