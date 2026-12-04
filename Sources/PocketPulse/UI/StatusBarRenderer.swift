import AppKit

public enum StatusBarRenderer {
    public static func renderMenuBarImage(
        networkBadge: String,
        signalLevel: Int,
        isConnected: Bool,
        sparklineSamples: [SpeedSample],
        uploadBps: Double,
        downloadBps: Double,
        densityMode: MenuBarDensityMode = .compact,
        isDarkMenuBar: Bool = true
    ) -> NSImage {
        let totalWidth: CGFloat = {
            switch densityMode {
            case .ultraCompact: return 48.0
            case .compact:      return 82.0
            case .full:         return 108.0
            }
        }()
        let height: CGFloat = 22.0
        let size = NSSize(width: totalWidth, height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            let primaryColor = isDarkMenuBar ? NSColor.white : NSColor.black
            let secondaryColor = primaryColor.withAlphaComponent(0.76)
            // Vivid Apple Electric Blue/Cyan for active signal bars so it's crystal clear (never washed-out grey)
            let activeBlue = NSColor(calibratedRed: 0.14, green: 0.70, blue: 1.0, alpha: 1.0)
            let inactiveBarColor = activeBlue.withAlphaComponent(0.22)

            // Never show "NC03"! Compact generation badge ("5G" / "4G" / "--")
            let shortGen: String = {
                if !isConnected { return "--" }
                if networkBadge.contains("5G") { return "5G" }
                if networkBadge.contains("4G") || networkBadge.contains("LTE") { return "4G" }
                return String(networkBadge.prefix(3))
            }()

            let effectiveBars = isConnected ? max(0, min(4, signalLevel)) : 0

            if densityMode == .ultraCompact {
                let badgeAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 7.2, weight: .heavy),
                    .foregroundColor: isConnected ? activeBlue : secondaryColor
                ]
                (shortGen as NSString).draw(at: NSPoint(x: 0.5, y: 11.5), withAttributes: badgeAttrs)

                for i in 0..<4 {
                    let barH = CGFloat(2.8 + Double(i) * 1.9)
                    let barRect = NSRect(x: CGFloat(0.5 + Double(i) * 3.6), y: 2.0, width: 2.6, height: barH)
                    (i < effectiveBars ? activeBlue : inactiveBarColor).setFill()
                    NSBezierPath(roundedRect: barRect, xRadius: 0.8, yRadius: 0.8).fill()
                }

                let upStr = "↑" + ByteFormatter.ultraShortSpeed(uploadBps)
                let downStr = "↓" + ByteFormatter.ultraShortSpeed(downloadBps)
                (upStr as NSString).draw(at: NSPoint(x: 16.0, y: 11.2), withAttributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 8.0, weight: .semibold),
                    .foregroundColor: secondaryColor
                ])
                (downStr as NSString).draw(at: NSPoint(x: 16.0, y: 1.5), withAttributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 8.2, weight: .bold),
                    .foregroundColor: primaryColor
                ])
                return true
            }

            // Compact (82pt) & Full Sparkline (108pt)
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 7.8, weight: .heavy),
                .foregroundColor: isConnected ? activeBlue : secondaryColor
            ]
            (shortGen as NSString).draw(at: NSPoint(x: 1.5, y: 11.5), withAttributes: badgeAttrs)

            for i in 0..<4 {
                let barH = CGFloat(3.2 + Double(i) * 2.1) // Ascending bottom-aligned 3.2, 5.3, 7.4, 9.5
                let barRect = NSRect(x: CGFloat(1.0 + Double(i) * 4.4), y: 2.0, width: 3.2, height: barH)
                (i < effectiveBars ? activeBlue : inactiveBarColor).setFill()
                NSBezierPath(roundedRect: barRect, xRadius: 1.0, yRadius: 1.0).fill()
            }

            var cursorX: CGFloat = 20.5

            if densityMode == .full {
                let recent = Array(sparklineSamples.suffix(12))
                let maxSpeed = max(recent.map { max($0.downloadBps, $0.uploadBps) }.max() ?? 1.0, 64 * 1024.0)
                let barCount = 12
                let slotW: CGFloat = 1.75
                let baseY: CGFloat = 3.0
                let maxH: CGFloat = 16.0

                for idx in 0..<barCount {
                    let x = cursorX + CGFloat(idx) * (slotW + 0.42)
                    let sampleIndex = recent.count - barCount + idx
                    if sampleIndex >= 0 && sampleIndex < recent.count {
                        let s = recent[sampleIndex]
                        let downRatio = CGFloat(min(1.0, pow(s.downloadBps / maxSpeed, 0.55)))
                        let upRatio = CGFloat(min(1.0, pow(s.uploadBps / maxSpeed, 0.55)))
                        let downH = max(1.6, downRatio * maxH)
                        let upH = max(0.0, upRatio * (maxH * 0.65))

                        activeBlue.withAlphaComponent(0.92).setFill()
                        NSBezierPath(roundedRect: NSRect(x: x, y: baseY, width: slotW, height: downH), xRadius: 0.8, yRadius: 0.8).fill()

                        if upH > 1.2 {
                            NSColor.systemIndigo.withAlphaComponent(0.95).setFill()
                            NSBezierPath(roundedRect: NSRect(x: x, y: baseY, width: slotW, height: min(downH, upH)), xRadius: 0.8, yRadius: 0.8).fill()
                        }
                    } else {
                        inactiveBarColor.setFill()
                        NSBezierPath(roundedRect: NSRect(x: x, y: baseY, width: slotW, height: 1.6), xRadius: 0.8, yRadius: 0.8).fill()
                    }
                }
                cursorX += 26.8
            }

            let upStr = "↑" + ByteFormatter.speedString(uploadBps, compact: true)
            let downStr = "↓" + ByteFormatter.speedString(downloadBps, compact: true)

            (upStr as NSString).draw(at: NSPoint(x: cursorX, y: 11.0), withAttributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 8.6, weight: .semibold),
                .foregroundColor: secondaryColor
            ])
            (downStr as NSString).draw(at: NSPoint(x: cursorX, y: 1.2), withAttributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 8.8, weight: .bold),
                .foregroundColor: primaryColor
            ])
            return true
        }
        image.isTemplate = false
        return image
    }
}
