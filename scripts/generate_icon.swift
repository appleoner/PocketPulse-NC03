#!/usr/bin/env swift
import AppKit
import CoreGraphics

let iconsetDir = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

func drawIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let inset = s * 0.08
    let rect = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.225
    let bgPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

    // Deep Frosted Ocean-Blue Gradient
    let grad = NSGradient(colors: [
        NSColor(calibratedRed: 0.05, green: 0.12, blue: 0.24, alpha: 1.0),
        NSColor(calibratedRed: 0.07, green: 0.25, blue: 0.45, alpha: 1.0),
        NSColor(calibratedRed: 0.10, green: 0.46, blue: 0.78, alpha: 1.0)
    ])!
    grad.draw(in: bgPath, angle: -55)

    // Subtle glass specular border
    NSColor.white.withAlphaComponent(0.28).setStroke()
    bgPath.lineWidth = max(1.0, s * 0.015)
    bgPath.stroke()

    // Ascending 4 Electric-Cyan Signal Bars + Pulse Wave
    let barHeights: [CGFloat] = [0.20, 0.32, 0.46, 0.60]
    let barWidth = rect.width * 0.095
    let spacing = rect.width * 0.048
    let totalW = CGFloat(barHeights.count) * barWidth + CGFloat(barHeights.count - 1) * spacing
    let startX = rect.midX - totalW / 2.0
    let baseY = rect.minY + rect.height * 0.18

    for (i, ratio) in barHeights.enumerated() {
        let bh = rect.height * ratio
        let bx = startX + CGFloat(i) * (barWidth + spacing)
        let bRect = NSRect(x: bx, y: baseY, width: barWidth, height: bh)
        let bPath = NSBezierPath(roundedRect: bRect, xRadius: barWidth * 0.42, yRadius: barWidth * 0.42)
        let barGrad = NSGradient(colors: [
            NSColor(calibratedRed: 0.18, green: 0.72, blue: 1.0, alpha: 1.0),
            NSColor(calibratedRed: 0.45, green: 0.96, blue: 1.0, alpha: 1.0)
        ])!
        barGrad.draw(in: bPath, angle: 90)
    }

    // "5G" Top-Left Frosted Pill Text
    let font = NSFont.systemFont(ofSize: s * 0.145, weight: .heavy)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white
    ]
    ("5G" as NSString).draw(at: NSPoint(x: rect.minX + rect.width * 0.16, y: rect.maxY - rect.height * 0.30), withAttributes: attrs)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in specs {
    if let png = drawIcon(size: px) {
        try? png.write(to: iconsetDir.appendingPathComponent(name))
    }
}
