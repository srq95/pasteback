// Draws the website's illustration: a twilight landscape used wherever the
// site shows "a copied image" and as the demo desktop's wallpaper.
// Usage: swift scripts/make-site-art.swift docs/assets
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}
func gradient(_ colors: [CGColor], _ locations: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
}

/// A ridge of mountains: a smooth random skyline, filled to the bottom.
func ridge(_ context: CGContext, width: CGFloat, base: CGFloat, height: CGFloat, seed: Double, peaks: Int, fill: CGColor, haze: CGColor? = nil) {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0, y: 0))
    var points: [CGPoint] = []
    for i in 0...peaks {
        let x = width * CGFloat(i) / CGFloat(peaks)
        let noise = sin(Double(i) * 1.7 + seed) * 0.5 + sin(Double(i) * 0.63 + seed * 2.1) * 0.5
        points.append(CGPoint(x: x, y: base + height * CGFloat(0.55 + 0.45 * noise)))
    }
    path.addLine(to: points[0])
    for i in 1..<points.count {
        let previous = points[i - 1], point = points[i]
        let mid = CGPoint(x: (previous.x + point.x) / 2, y: (previous.y + point.y) / 2)
        path.addQuadCurve(to: mid, control: previous)
        if i == points.count - 1 { path.addLine(to: point) }
    }
    path.addLine(to: CGPoint(x: width, y: 0))
    path.closeSubpath()
    context.addPath(path)
    context.setFillColor(fill)
    context.fillPath()
    if let haze {
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.drawLinearGradient(gradient([haze, color(0, 0)], [0, 1]), start: CGPoint(x: 0, y: base + height), end: CGPoint(x: 0, y: base - height * 0.4), options: [])
        context.restoreGState()
    }
}

func draw(width: Int, height: Int) -> CGImage {
    let w = CGFloat(width), h = CGFloat(height)
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

    // Sky: night violet at the top, rose and peach at the horizon.
    context.drawLinearGradient(
        gradient([color(0x1E1452), color(0x5B2A86), color(0xC2457A), color(0xF58E6B), color(0xFDC98A)], [0, 0.35, 0.62, 0.82, 1]),
        start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: h * 0.3), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

    // Stars in the upper sky (fixed pattern, so the image never changes).
    var seed: UInt64 = 7
    func random() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(seed >> 33) / CGFloat(1 << 31) }
    for _ in 0..<140 {
        let x = random() * w, y = h * (0.62 + random() * 0.38), r = 0.6 + random() * 1.6
        context.setFillColor(color(0xFFFFFF, 0.35 + random() * 0.55))
        context.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
    }

    // The sun, low over the mountains, with a glow.
    let sun = CGPoint(x: w * 0.66, y: h * 0.46)
    context.drawRadialGradient(gradient([color(0xFFE3B0, 0.9), color(0xFFB07A, 0.35), color(0xFF8F70, 0)], [0, 0.35, 1]),
                               startCenter: sun, startRadius: 0, endCenter: sun, endRadius: w * 0.32, options: [])
    context.setFillColor(color(0xFFF1D6))
    context.fillEllipse(in: CGRect(x: sun.x - w * 0.055, y: sun.y - w * 0.055, width: w * 0.11, height: w * 0.11))

    // Mountain ridges, far to near: hazy lilac to deep night.
    ridge(context, width: w, base: h * 0.36, height: h * 0.2, seed: 1.2, peaks: 9, fill: color(0xA0569A), haze: color(0xF2A07E, 0.55))
    ridge(context, width: w, base: h * 0.28, height: h * 0.18, seed: 4.4, peaks: 7, fill: color(0x6A2F80), haze: color(0xE3778A, 0.35))
    ridge(context, width: w, base: h * 0.18, height: h * 0.16, seed: 8.1, peaks: 6, fill: color(0x3B1D63))

    // A lake: the sky reflected, with streaks of sunlight.
    let lake = CGRect(x: 0, y: 0, width: w, height: h * 0.16)
    context.saveGState()
    context.clip(to: lake)
    context.drawLinearGradient(gradient([color(0xF29A7A), color(0x8E3E86), color(0x2A1650)], [0, 0.5, 1]),
                               start: CGPoint(x: 0, y: lake.maxY), end: CGPoint(x: 0, y: 0), options: [])
    for i in 0..<14 {
        let y = lake.maxY - CGFloat(i) * lake.height / 14 - 4
        let span = w * (0.16 - CGFloat(i) * 0.008)
        context.setFillColor(color(0xFFE8C2, 0.55 - CGFloat(i) * 0.035))
        context.fill(CGRect(x: sun.x - span / 2, y: y, width: span, height: 2.2))
    }
    context.restoreGState()

    // Near shore, darkest.
    ridge(context, width: w, base: h * 0.03, height: h * 0.06, seed: 2.7, peaks: 5, fill: color(0x1A0E38))
    return context.makeImage()!
}

func write(_ image: CGImage, _ name: String, quality: Double) {
    let url = folder.appendingPathComponent(name)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    CGImageDestinationFinalize(destination)
    print("Wrote \(url.path)")
}

write(draw(width: 1600, height: 1000), "twilight.jpg", quality: 0.8)      // the copied "photo"
write(draw(width: 2400, height: 1200), "wallpaper.jpg", quality: 0.72)   // the demo desktop
