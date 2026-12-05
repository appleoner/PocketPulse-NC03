#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_ios_icon.swift <output-1024.png>\n", stderr)
    exit(1)
}

let outPath = CommandLine.arguments[1]
let outURL = URL(fileURLWithPath: outPath)
try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

let size = 1024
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
) else {
    fatalError("Failed to allocate NSBitmapImageRep")
}

NSGraphicsContext.saveGraphicsState()
guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
    fatalError("Failed to create NSGraphicsContext")
}
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

// Full-bleed opaque ocean-blue gradient (iOS masks squircle automatically; must NOT have transparent corners)
let rect = NSRect(x: 0, y: 0, width: s, height: s)
let bgGrad = NSGradient(colors: [
    NSColor(calibratedRed: 0.04, green: 0.10, blue: 0.22, alpha: 1.0),
    NSColor(calibratedRed: 0.06, green: 0.23, blue: 0.44, alpha: 1.0),
    NSColor(calibratedRed: 0.09, green: 0.44, blue: 0.76, alpha: 1.0)
])!
bgGrad.draw(in: rect, angle: -55)

// Soft radial cyan highlight top-left & indigo bottom-right
let cyanGlow = [
    NSColor(calibratedRed: 0.20, green: 0.85, blue: 1.0, alpha: 0.28).cgColor,
    NSColor(calibratedRed: 0.20, green: 0.85, blue: 1.0, alpha: 0.0).cgColor
] as CFArray
if let rg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cyanGlow, locations: [0.0, 1.0]) {
    cg.drawRadialGradient(
        rg,
        startCenter: CGPoint(x: s * 0.24, y: s * 0.82),
        startRadius: 0,
        endCenter: CGPoint(x: s * 0.24, y: s * 0.82),
        endRadius: s * 0.72,
        options: []
    )
}

// Subtle inner frosted glass card silhouette matching macOS AppIcon proportions
let cardInset = s * 0.10
let cardRect = NSRect(x: cardInset, y: cardInset, width: s - cardInset * 2, height: s - cardInset * 2)
let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cardRect.width * 0.22, yRadius: cardRect.width * 0.22)
NSColor.white.withAlphaComponent(0.06).setFill()
cardPath.fill()
NSColor.white.withAlphaComponent(0.24).setStroke()
cardPath.lineWidth = s * 0.012
cardPath.stroke()

// Ascending 4 Electric-Cyan Signal Bars
let barHeights: [CGFloat] = [0.21, 0.34, 0.49, 0.64]
let barWidth = cardRect.width * 0.105
let spacing = cardRect.width * 0.052
let totalW = CGFloat(barHeights.count) * barWidth + CGFloat(barHeights.count - 1) * spacing
let startX = cardRect.midX - totalW / 2.0
let baseY = cardRect.minY + cardRect.height * 0.17

for (i, ratio) in barHeights.enumerated() {
    let bh = cardRect.height * ratio
    let bx = startX + CGFloat(i) * (barWidth + spacing)
    let bRect = NSRect(x: bx, y: baseY, width: barWidth, height: bh)
    let bPath = NSBezierPath(roundedRect: bRect, xRadius: barWidth * 0.42, yRadius: barWidth * 0.42)
    let barGrad = NSGradient(colors: [
        NSColor(calibratedRed: 0.18, green: 0.72, blue: 1.0, alpha: 1.0),
        NSColor(calibratedRed: 0.48, green: 0.96, blue: 1.0, alpha: 1.0)
    ])!
    barGrad.draw(in: bPath, angle: 90)
}

// "5G" Top-Left crisp badge
let font = NSFont.systemFont(ofSize: s * 0.135, weight: .heavy)
let attrs: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: NSColor.white
]
("5G" as NSString).draw(at: NSPoint(x: cardRect.minX + cardRect.width * 0.15, y: cardRect.maxY - cardRect.height * 0.30), withAttributes: attrs)

NSGraphicsContext.restoreGraphicsState()

// Flatten to strict opaque 24-bit RGB (no alpha channel for App Store / iOS icon validation)
guard let cgImg = rep.cgImage,
      let rgbCtx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
      ) else {
    fatalError("Failed to create opaque RGB context")
}
rgbCtx.draw(cgImg, in: CGRect(x: 0, y: 0, width: s, height: s))
guard let opaqueCG = rgbCtx.makeImage() else {
    fatalError("Failed to create opaque CGImage")
}
let opaqueRep = NSBitmapImageRep(cgImage: opaqueCG)
guard let png = opaqueRep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to encode AppIcon PNG")
}
try png.write(to: outURL, options: .atomic)
print("Generated full-bleed iOS AppIcon: \(outURL.path) (\(size)x\(size))")
