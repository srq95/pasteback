// Draws PasteBack's app icon at every size macOS needs.
// Usage: swift scripts/make-icon.swift PasteBack/Assets.xcassets/AppIcon.appiconset [preview.png]
//
// The design: a stack of glass cards (your clipboard history), fanned back
// in time, with a glowing arrow sweeping back through them.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let arguments = Array(CommandLine.arguments.dropFirst())
let output = URL(fileURLWithPath: arguments.first ?? "AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
    )
}

func gradient(_ colors: [CGColor], _ locations: [CGFloat]? = nil) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: locations)!
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

let everywhere: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

/// Fills `path` with a linear gradient.
func fill(_ context: CGContext, _ path: CGPath, _ g: CGGradient, from start: CGPoint, to end: CGPoint) {
    context.saveGState()
    context.addPath(path)
    context.clip()
    context.drawLinearGradient(g, start: start, end: end, options: everywhere)
    context.restoreGState()
}

/// Strokes `path` with a linear gradient.
func stroke(_ context: CGContext, _ path: CGPath, width: CGFloat, _ g: CGGradient, from start: CGPoint, to end: CGPoint, cap: CGLineCap = .round) {
    context.saveGState()
    context.addPath(path)
    context.setLineWidth(width)
    context.setLineCap(cap)
    context.setLineJoin(.round)
    context.replacePathWithStrokedPath()
    context.clip()
    context.drawLinearGradient(g, start: start, end: end, options: everywhere)
    context.restoreGState()
}

/// A soft colored glow.
func glow(_ context: CGContext, at center: CGPoint, radius: CGFloat, _ hex: UInt32, _ alpha: CGFloat) {
    context.drawRadialGradient(
        gradient([color(hex, alpha), color(hex, 0)]),
        startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: []
    )
}

/// One history card, rotated around the stack's center.
func card(_ context: CGContext, angle: CGFloat, offset: CGPoint, opacity: CGFloat, isFront: Bool) {
    let rect = CGRect(x: 322, y: 236, width: 380, height: 480)
    let path = roundedRect(rect, 58)
    context.saveGState()
    context.translateBy(x: 512 + offset.x, y: 476 + offset.y)
    context.rotate(by: angle)
    context.translateBy(x: -512, y: -476)
    context.setAlpha(opacity)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: color(0x05061A, 0.55))
    context.addPath(path)
    context.setFillColor(color(0xFFFFFF, isFront ? 0.98 : 0.55))
    context.fillPath()
    context.restoreGState()

    if isFront {
        // Frosted face: bright at the top, a touch of lavender at the bottom.
        fill(context, path, gradient([color(0xFFFFFF), color(0xE9E6FF)]),
             from: CGPoint(x: 0, y: rect.maxY), to: CGPoint(x: 0, y: rect.minY))
        // Lines of "copied text".
        let lineGradient = gradient([color(0x22D3EE), color(0x7C5CFF), color(0xE040FB)], [0, 0.55, 1])
        for (index, width) in [262.0, 206, 236, 150].enumerated() {
            let line = roundedRect(CGRect(x: 380, y: 600 - CGFloat(index) * 70, width: width, height: 30), 15)
            if index == 0 {
                fill(context, line, lineGradient, from: CGPoint(x: 380, y: 0), to: CGPoint(x: 642, y: 0))
            } else {
                context.addPath(line)
                context.setFillColor(color(0x6B5CE7, 0.20))
                context.fillPath()
            }
        }
    } else {
        // Glass: translucent with a bright rim.
        fill(context, path, gradient([color(0xFFFFFF, 0.55), color(0xC7B8FF, 0.25)]),
             from: CGPoint(x: 0, y: rect.maxY), to: CGPoint(x: 0, y: rect.minY))
    }
    stroke(context, path, width: 3, gradient([color(0xFFFFFF, 0.95), color(0xFFFFFF, 0.25)]),
           from: CGPoint(x: 0, y: rect.maxY), to: CGPoint(x: 0, y: rect.minY))
    context.restoreGState()
}

/// Draws on a 1024 × 1024 canvas (origin bottom left), scaled to `size`.
func drawIcon(size: Int) -> CGImage {
    let context = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    context.interpolationQuality = .high

    // Body: the standard macOS icon shape (824 pt) with a drop shadow.
    let body = roundedRect(CGRect(x: 100, y: 100, width: 824, height: 824), 185)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.35))
    context.addPath(body)
    context.setFillColor(color(0x140F3A))
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(body)
    context.clip()
    // Deep night sky with colored glows.
    context.drawLinearGradient(
        gradient([color(0x2B1C6E), color(0x14113D), color(0x0A0B24)], [0, 0.55, 1]),
        start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: everywhere
    )
    glow(context, at: CGPoint(x: 200, y: 230), radius: 520, 0x06B6D4, 0.55)
    glow(context, at: CGPoint(x: 860, y: 820), radius: 520, 0xD946EF, 0.50)
    glow(context, at: CGPoint(x: 512, y: 980), radius: 420, 0x8B5CF6, 0.45)

    // The history: older cards fanned behind the newest.
    card(context, angle: 0.30, offset: CGPoint(x: -92, y: 46), opacity: 0.40, isFront: false)
    card(context, angle: 0.15, offset: CGPoint(x: -48, y: 24), opacity: 0.65, isFront: false)
    card(context, angle: 0, offset: .zero, opacity: 1, isFront: true)

    // The arrow: sweeps from the front card back around the stack.
    let center = CGPoint(x: 548, y: 500)
    let radius: CGFloat = 330
    let startAngle: CGFloat = -0.92
    let endAngle: CGFloat = 1.32
    let arc = CGMutablePath()
    arc.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle - 0.06, clockwise: false)
    let arrowGradient = gradient([color(0xFDBA74), color(0xFB7185), color(0xF0ABFC)], [0, 0.5, 1])
    let arrowFrom = CGPoint(x: 760, y: 160), arrowTo = CGPoint(x: 600, y: 820)

    // Glow: a shadow only shows on a gradient stroke when drawn as a layer.
    context.saveGState()
    context.setShadow(offset: .zero, blur: 44, color: color(0xFB7185, 0.9))
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    stroke(context, arc, width: 46, arrowGradient, from: arrowFrom, to: arrowTo)
    context.endTransparencyLayer()
    context.restoreGState()

    // Arrow head, aimed along the curve.
    let end = CGPoint(x: center.x + radius * cos(endAngle), y: center.y + radius * sin(endAngle))
    let tangent = CGPoint(x: -sin(endAngle), y: cos(endAngle))
    let normal = CGPoint(x: cos(endAngle), y: sin(endAngle))
    let tip = CGPoint(x: end.x + tangent.x * 64, y: end.y + tangent.y * 64)
    let back = CGPoint(x: end.x - tangent.x * 24, y: end.y - tangent.y * 24)
    let head = CGMutablePath()
    head.move(to: tip)
    head.addLine(to: CGPoint(x: back.x + normal.x * 62, y: back.y + normal.y * 62))
    head.addLine(to: CGPoint(x: back.x - normal.x * 62, y: back.y - normal.y * 62))
    head.closeSubpath()
    context.saveGState()
    context.setShadow(offset: .zero, blur: 30, color: color(0xF0ABFC, 0.8))
    context.addPath(head)
    context.setFillColor(color(0xF0ABFC))
    context.fillPath()
    context.restoreGState()
    let rounded = head.copy(strokingWithWidth: 14, lineCap: .round, lineJoin: .round, miterLimit: 10)
    context.addPath(head)
    context.addPath(rounded)
    context.setFillColor(color(0xF5B8FD))
    context.fillPath()

    // A faint glass sheen across the top.
    context.drawLinearGradient(
        gradient([color(0xFFFFFF, 0.16), color(0xFFFFFF, 0)]),
        start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 640), options: []
    )
    context.restoreGState()

    // Hairline rim, so it holds up on dark backgrounds.
    stroke(context, body, width: 3, gradient([color(0xFFFFFF, 0.30), color(0xFFFFFF, 0.06)]),
           from: CGPoint(x: 512, y: 924), to: CGPoint(x: 512, y: 100))
    return context.makeImage()!
}

func write(_ image: CGImage, to url: URL) {
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    CGImageDestinationFinalize(destination)
}

if arguments.count > 1 {
    write(drawIcon(size: 1024), to: URL(fileURLWithPath: arguments[1]))
    print("Wrote preview to \(arguments[1])")
    exit(0)
}

try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        write(drawIcon(size: points * scale), to: output.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: output.appendingPathComponent("Contents.json"))
print("Wrote \(images.count) icon sizes to \(output.path)")
