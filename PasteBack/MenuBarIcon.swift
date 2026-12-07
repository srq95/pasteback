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

    /// Drawn on a 19 × 18 pt canvas, origin bottom left: the card stack at
    /// the upper left, the arrow in front of it at the lower right.
    static func draw(paused: Bool) {
        NSColor.black.set()
        let line: CGFloat = 1.5

        // Back card: only its top and left edges show behind the front card.
        let back = NSBezierPath(roundedRect: NSRect(x: 1.75, y: 6.5, width: 8.5, height: 10.25), xRadius: 2.2, yRadius: 2.2)
        back.lineWidth = line
        back.stroke()

        let front = NSRect(x: 4.75, y: 3.25, width: 9, height: 11)
        clear(NSBezierPath(roundedRect: front.insetBy(dx: -1.5, dy: -1.5), xRadius: 3.6, yRadius: 3.6))
        let frontCard = NSBezierPath(roundedRect: front, xRadius: 2.4, yRadius: 2.4)
        frontCard.lineWidth = line
        frontCard.stroke()

        // Two lines of text on the front card.
        for (y, width) in [(10.6, 4.6), (7.6, 3.2)] {
            let text = NSBezierPath()
            text.move(to: NSPoint(x: front.minX + 2.2, y: y))
            text.line(to: NSPoint(x: front.minX + 2.2 + width, y: y))
            text.lineWidth = 1.3
            text.lineCapStyle = .round
            text.stroke()
        }

        // The badge in front: ↺ while recording, a pause sign while paused,
        // with a gap cut around it so it sits on top of the card.
        let center = NSPoint(x: 14.0, y: 4.5)
        let radius: CGFloat = 3.3
        clear(NSBezierPath(ovalIn: NSRect(x: center.x - radius - 2, y: center.y - radius - 2, width: (radius + 2) * 2, height: (radius + 2) * 2)))

        if paused {
            for x in [center.x - 1.4, center.x + 1.4] {
                let bar = NSBezierPath()
                bar.move(to: NSPoint(x: x, y: center.y - 2.6))
                bar.line(to: NSPoint(x: x, y: center.y + 2.6))
                bar.lineWidth = 1.6
                bar.lineCapStyle = .round
                bar.stroke()
            }
            return
        }
        let headAngle: CGFloat = 70
        let arc = NSBezierPath()
        arc.appendArc(withCenter: center, radius: radius, startAngle: headAngle - 290, endAngle: headAngle - 10, clockwise: false)
        arc.lineWidth = line
        arc.lineCapStyle = .round
        arc.stroke()
        let angle = headAngle * CGFloat.pi / 180
        let end = NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        let along = NSPoint(x: -sin(angle), y: cos(angle))  // counterclockwise tangent
        let out = NSPoint(x: cos(angle), y: sin(angle))
        let head = NSBezierPath()
        head.move(to: NSPoint(x: end.x + along.x * 2.6, y: end.y + along.y * 2.6))
        head.line(to: NSPoint(x: end.x - along.x * 0.8 + out.x * 2.1, y: end.y - along.y * 0.8 + out.y * 2.1))
        head.line(to: NSPoint(x: end.x - along.x * 0.8 - out.x * 2.1, y: end.y - along.y * 0.8 - out.y * 2.1))
        head.close()
        head.fill()
    }

    /// Erases a shape, so whatever is drawn next stands apart from what's behind it.
    private static func clear(_ shape: NSBezierPath) {
        NSGraphicsContext.current?.compositingOperation = .clear
        shape.fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
    }
}
