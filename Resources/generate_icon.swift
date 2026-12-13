import AppKit
import CoreGraphics
import Foundation

func generateAppIcon(outputICNSPath: String) throws {
    let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("HakuPlayIcon-\(UUID().uuidString)", isDirectory: true)
    let iconsetDir = tempDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
    try FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let sizes: [(name: String, px: Int)] = [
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

    for entry in sizes {
        let pngData = try renderIconPNG(pixelSize: entry.px)
        try pngData.write(to: iconsetDir.appendingPathComponent(entry.name))
    }

    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNSPath]
    try proc.run()
    proc.waitUntilExit()
    if proc.terminationStatus != 0 {
        throw NSError(domain: "generate_icon", code: Int(proc.terminationStatus), userInfo: [
            NSLocalizedDescriptionKey: "iconutil failed with status \(proc.terminationStatus)"
        ])
    }
}

func renderIconPNG(pixelSize: Int) throws -> Data {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "generate_icon", code: 1)
    }
    rep.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    defer { NSGraphicsContext.restoreGraphicsState() }

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        throw NSError(domain: "generate_icon", code: 2)
    }

    let bounds = CGRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.08
    let cardRect = bounds.insetBy(dx: inset, dy: inset)
    let cornerRadius = cardRect.width * 0.225

    // Outer shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.025),
        blur: size * 0.05,
        color: NSColor.black.withAlphaComponent(0.36).cgColor
    )
    let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cornerRadius, yRadius: cornerRadius)
    NSColor(calibratedRed: 0.07, green: 0.11, blue: 0.26, alpha: 1.0).setFill()
    cardPath.fill()
    ctx.restoreGState()

    // Clip to squircle and draw Liquid Glass sapphire-violet gradient
    ctx.saveGState()
    cardPath.addClip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(calibratedRed: 0.15, green: 0.48, blue: 0.98, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.28, green: 0.22, blue: 0.72, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.07, green: 0.09, blue: 0.24, alpha: 1.0).cgColor
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: cardRect.minX, y: cardRect.maxY),
            end: CGPoint(x: cardRect.maxX, y: cardRect.minY),
            options: []
        )
    }

    let glowColors = [
        NSColor(calibratedRed: 0.58, green: 0.88, blue: 1.0, alpha: 0.45).cgColor,
        NSColor(calibratedRed: 0.58, green: 0.88, blue: 1.0, alpha: 0.0).cgColor
    ] as CFArray
    if let glowGrad = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glowGrad,
            startCenter: CGPoint(x: cardRect.minX + cardRect.width * 0.30, y: cardRect.maxY - cardRect.height * 0.24),
            startRadius: 0,
            endCenter: CGPoint(x: cardRect.minX + cardRect.width * 0.30, y: cardRect.maxY - cardRect.height * 0.24),
            endRadius: cardRect.width * 0.75,
            options: []
        )
    }
    ctx.restoreGState()

    // Specular rim
    let rimPath = NSBezierPath(
        roundedRect: cardRect.insetBy(dx: size * 0.008, dy: size * 0.008),
        xRadius: cornerRadius,
        yRadius: cornerRadius
    )
    rimPath.lineWidth = max(1.0, size * 0.018)
    NSColor.white.withAlphaComponent(0.40).setStroke()
    rimPath.stroke()

    // Inner frosted glass badge + play prism
    let innerRect = cardRect.insetBy(dx: cardRect.width * 0.21, dy: cardRect.height * 0.21)
    let innerPath = NSBezierPath(
        roundedRect: innerRect,
        xRadius: innerRect.width * 0.26,
        yRadius: innerRect.width * 0.26
    )
    NSColor.white.withAlphaComponent(0.16).setFill()
    innerPath.fill()
    innerPath.lineWidth = max(1.0, size * 0.014)
    NSColor.white.withAlphaComponent(0.55).setStroke()
    innerPath.stroke()

    // Luminous centered play triangle
    let playPath = NSBezierPath()
    let cx = innerRect.midX + innerRect.width * 0.04
    let cy = innerRect.midY
    let r = innerRect.width * 0.26
    playPath.move(to: CGPoint(x: cx - r * 0.72, y: cy + r * 0.85))
    playPath.line(to: CGPoint(x: cx + r * 0.92, y: cy))
    playPath.line(to: CGPoint(x: cx - r * 0.72, y: cy - r * 0.85))
    playPath.close()

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -size * 0.012),
        blur: size * 0.03,
        color: NSColor(calibratedRed: 0.45, green: 0.82, blue: 1.0, alpha: 0.7).cgColor
    )
    NSColor.white.withAlphaComponent(0.95).setFill()
    playPath.fill()
    ctx.restoreGState()

    guard let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "generate_icon", code: 3)
    }
    return png
}

let output = CommandLine.arguments.dropFirst().first ?? "Resources/AppIcon.icns"
try generateAppIcon(outputICNSPath: output)
print("Generated icon: \(output)")
