import AppKit

/// PasteBack's menu bar icon, drawn in code so it's sharp at any scale and
/// takes the menu bar's color (it's a template image).
///
/// Two history cards, the front one with a "back" arrow, matching the app
/// icon. While recording is paused, the arrow becomes a pause sign.
enum MenuBarIcon {
    static func image(paused: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 19, height: 18), flipped: false) { _ in
            draw(paused: paused)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = paused ? "PasteBack (paused)" : "PasteBack"
        return image
    }

    /// Drawn on a 19 × 18 pt canvas, origin bottom left.
    static func draw(paused: Bool) {
        NSColor.black.set()
        let line: CGFloat = 1.5

        // Back card: only its top-left edges show above the front card.
        let backCard = NSBezierPath(roundedRect: NSRect(x: 2.25, y: 4.75, width: 9.5, height: 11.5), xRadius: 2.4, yRadius: 2.4)
        backCard.lineWidth = line
        backCard.stroke()

        // Front card, cut out of the back one so the lines don't cross.
        let front = NSRect(x: 5.75, y: 1.25, width: 10.5, height: 12.5)
        NSGraphicsContext.current?.compositingOperation = .clear
        NSBezierPath(roundedRect: front.insetBy(dx: -1.5, dy: -1.5), xRadius: 3.6, yRadius: 3.6).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        let frontCard = NSBezierPath(roundedRect: front, xRadius: 2.6, yRadius: 2.6)
        frontCard.lineWidth = line
        frontCard.stroke()

        let center = NSPoint(x: front.midX, y: front.midY)
        if paused {
            for x in [center.x - 1.6, center.x + 1.6] {
                let bar = NSBezierPath()
                bar.move(to: NSPoint(x: x, y: center.y - 2.6))
                bar.line(to: NSPoint(x: x, y: center.y + 2.6))
                bar.lineWidth = 1.6
                bar.lineCapStyle = .round
                bar.stroke()
            }
        } else {
            // A counterclockwise "back" arrow (↺): most of a circle, with the
            // head at the upper right pointing back, like the app icon's.
            let radius: CGFloat = 2.9
            let headAngle: CGFloat = 60
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: radius, startAngle: headAngle - 285, endAngle: headAngle - 12, clockwise: false)
            arc.lineWidth = 1.4
            arc.lineCapStyle = .round
            arc.stroke()
            let angle = headAngle * CGFloat.pi / 180
            let end = NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
            let along = NSPoint(x: -sin(angle), y: cos(angle))  // counterclockwise tangent
            let out = NSPoint(x: cos(angle), y: sin(angle))
            let head = NSBezierPath()
            head.move(to: NSPoint(x: end.x + along.x * 2.4, y: end.y + along.y * 2.4))
            head.line(to: NSPoint(x: end.x - along.x * 0.8 + out.x * 1.9, y: end.y - along.y * 0.8 + out.y * 1.9))
            head.line(to: NSPoint(x: end.x - along.x * 0.8 - out.x * 1.9, y: end.y - along.y * 0.8 - out.y * 1.9))
            head.close()
            head.fill()
        }
    }
}
