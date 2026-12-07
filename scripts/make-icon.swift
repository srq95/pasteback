// Draws PasteBack's app icon at every size macOS needs.
// Usage: swift scripts/make-icon.swift PasteBack/Assets.xcassets/AppIcon.appiconset
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "AppIcon.appiconset")
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
    )
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

/// Draws on a 1024 × 1024 canvas (origin bottom left), scaled to `size`.
func drawIcon(size: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    context.interpolationQuality = .high

    // Body: the standard macOS icon shape, 824 pt with a drop shadow.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.28))
    context.addPath(roundedRect(body, 185))
    context.setFillColor(color(0x3B5BFD))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(roundedRect(body, 185))
    context.clip()
    context.drawLinearGradient(
        CGGradient(colorsSpace: nil, colors: [color(0x5AA2FF), color(0x3C55F0), color(0x5B2FD6)] as CFArray, locations: [0, 0.55, 1])!,
        start: CGPoint(x: 300, y: 924), end: CGPoint(x: 724, y: 100),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    // Soft light from the top.
    context.drawRadialGradient(
        CGGradient(colorsSpace: nil, colors: [color(0xFFFFFF, 0.28), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!,
        startCenter: CGPoint(x: 420, y: 960), startRadius: 0,
        endCenter: CGPoint(x: 420, y: 960), endRadius: 620, options: []
    )
    context.restoreGState()

    // Clipboard board.
    let board = CGRect(x: 292, y: 210, width: 440, height: 560)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: color(0x1A1060, 0.35))
    context.addPath(roundedRect(board, 56))
    context.setFillColor(color(0xFFFFFF))
    context.fillPath()
    context.restoreGState()

    // Clip at the top of the board.
    let clip = CGRect(x: 412, y: 718, width: 200, height: 92)
    context.addPath(roundedRect(clip, 30))
    context.setFillColor(color(0x2B2F7A))
    context.fillPath()
    context.addPath(roundedRect(CGRect(x: 472, y: 776, width: 80, height: 22), 11))
    context.setFillColor(color(0x8FA2FF))
    context.fillPath()

    // Lines of text on the board.
    for (index, width) in [300.0, 250, 280, 170].enumerated() {
        let y = 616 - CGFloat(index) * 78
        context.addPath(roundedRect(CGRect(x: 354, y: y, width: width, height: 30), 15))
        context.setFillColor(index == 0 ? color(0x4C63F5) : color(0xC9D2FF))
        context.fillPath()
    }

    // "Back" badge: a circular arrow, bottom right.
    let center = CGPoint(x: 706, y: 262)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: color(0x1A1060, 0.35))
    context.addEllipse(in: CGRect(x: center.x - 126, y: center.y - 126, width: 252, height: 252))
    context.setFillColor(color(0xFF7A45))
    context.fillPath()
    context.restoreGState()
    context.addEllipse(in: CGRect(x: center.x - 126, y: center.y - 126, width: 252, height: 252))
    context.clip()
    context.drawLinearGradient(
        CGGradient(colorsSpace: nil, colors: [color(0xFFA15C), color(0xFF5E3A)] as CFArray, locations: [0, 1])!,
        start: CGPoint(x: center.x, y: center.y + 126), end: CGPoint(x: center.x, y: center.y - 126), options: []
    )
    context.resetClip()

    // Arrow: three quarters of a circle running counterclockwise ("back"),
    // with its head aimed along the curve.
    let radius: CGFloat = 60
    let startAngle = -CGFloat.pi * 0.30
    let endAngle = CGFloat.pi * 1.05
    context.setStrokeColor(color(0xFFFFFF))
    context.setLineWidth(28)
    context.setLineCap(.round)
    context.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle - 0.25, clockwise: false)
    context.strokePath()

    let end = CGPoint(x: center.x + radius * cos(endAngle), y: center.y + radius * sin(endAngle))
    let tangent = CGPoint(x: -sin(endAngle), y: cos(endAngle))   // direction of travel
    let normal = CGPoint(x: cos(endAngle), y: sin(endAngle))     // away from the center
    let tip = CGPoint(x: end.x + tangent.x * 40, y: end.y + tangent.y * 40)
    let back = CGPoint(x: end.x - tangent.x * 10, y: end.y - tangent.y * 10)
    context.move(to: tip)
    context.addLine(to: CGPoint(x: back.x + normal.x * 40, y: back.y + normal.y * 40))
    context.addLine(to: CGPoint(x: back.x - normal.x * 40, y: back.y - normal.y * 40))
    context.closePath()
    context.setFillColor(color(0xFFFFFF))
    context.setLineJoin(.round)
    context.setLineWidth(8)
    context.drawPath(using: .fillStroke)

    return context.makeImage()!
}

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        let destination = CGImageDestinationCreateWithURL(
            output.appendingPathComponent(name) as CFURL, UTType.png.identifier as CFString, 1, nil
        )!
        CGImageDestinationAddImage(destination, drawIcon(size: pixels), nil)
        CGImageDestinationFinalize(destination)
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: output.appendingPathComponent("Contents.json"))
print("Wrote \(images.count) icon sizes to \(output.path)")
