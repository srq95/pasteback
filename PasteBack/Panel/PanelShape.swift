import SwiftUI

/// The small arrow on the panel's edge, pointing at the typing cursor.
struct PanelArrow: Equatable {
    static let height: CGFloat = 11
    static let halfWidth: CGFloat = 13

    /// The panel's edge it's on: the top when the panel is below the cursor.
    var edge: VerticalEdge
    /// From the panel's left side to the arrow's tip.
    var x: CGFloat
}

/// The panel's outline: a rounded rectangle, with the arrow if there is one.
struct PanelShape: InsettableShape {
    static let cornerRadius: CGFloat = 22
    var arrow: PanelArrow?
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> PanelShape {
        var copy = self
        copy.inset += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        var body = rect
        if let arrow {
            body.size.height -= PanelArrow.height
            if arrow.edge == .top { body.origin.y += PanelArrow.height }
        }
        let base = RoundedRectangle(cornerRadius: Self.cornerRadius - inset, style: .continuous)
            .path(in: body.insetBy(dx: inset, dy: inset))
        guard let arrow else { return base }

        // Drawn pointing up, with a soft tip and a smooth run into the edge,
        // then flipped for the bottom.
        let w = PanelArrow.halfWidth, h = PanelArrow.height
        let overlap: CGFloat = 4
        var tip = Path()
        tip.move(to: CGPoint(x: -w - 4, y: h))
        tip.addQuadCurve(to: CGPoint(x: -w + 2.5, y: h - 2.5), control: CGPoint(x: -w, y: h))
        tip.addLine(to: CGPoint(x: -2.6, y: 2))
        tip.addQuadCurve(to: CGPoint(x: 2.6, y: 2), control: CGPoint(x: 0, y: -0.4))
        tip.addLine(to: CGPoint(x: w - 2.5, y: h - 2.5))
        tip.addQuadCurve(to: CGPoint(x: w + 4, y: h), control: CGPoint(x: w, y: h))
        tip.addLine(to: CGPoint(x: w + 4, y: h + overlap))
        tip.addLine(to: CGPoint(x: -w - 4, y: h + overlap))
        tip.closeSubpath()
        let place = arrow.edge == .top
            ? CGAffineTransform(translationX: rect.minX + arrow.x, y: rect.minY + inset)
            : CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: rect.minX + arrow.x, ty: rect.maxY - inset)
        return base.union(tip.applying(place))
    }
}
