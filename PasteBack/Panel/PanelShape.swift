import SwiftUI

/// The small arrow on the panel's edge, pointing at the typing cursor.
struct PanelArrow: Equatable {
    static let height: CGFloat = 11
    static let halfWidth: CGFloat = 13

    /// The panel's edge it's on: the top when the panel is below the cursor.
    var edge: VerticalEdge
    /// From the panel's left side to the arrow's tip.
    var x: CGFloat

    /// The arrow pointing up, its tip at x 0: a soft tip and a smooth run into
    /// the panel's edge, reaching `overlap` into the panel.
    static func outline(overlap: CGFloat) -> Path {
        let w = halfWidth, h = height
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
        return tip
    }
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

        let tip = PanelArrow.outline(overlap: 4)
        let place = arrow.edge == .top
            ? CGAffineTransform(translationX: rect.minX + arrow.x, y: rect.minY + inset)
            : CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: rect.minX + arrow.x, ty: rect.maxY - inset)
        return base.union(tip.applying(place))
    }
}

/// The arrow alone, filling a frame of its height and full width.
struct PanelArrowShape: Shape {
    static let size = CGSize(width: (PanelArrow.halfWidth + 4) * 2, height: PanelArrow.height)
    var edge: VerticalEdge

    func path(in rect: CGRect) -> Path {
        PanelArrow.outline(overlap: 0).applying(edge == .top
            ? CGAffineTransform(translationX: rect.midX, y: rect.minY)
            : CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: rect.midX, ty: rect.maxY))
    }
}

extension View {
    /// The panel's background with its arrow.
    ///
    /// With Liquid Glass, the arrow is a piece of glass of its own: one glass
    /// shape that includes it makes macOS keep about 12 MB of graphics memory,
    /// even after the panel closes. A plain rounded rectangle costs none.
    @ViewBuilder
    func panelSurface(_ appearance: Appearance, arrow: PanelArrow?) -> some View {
        if #available(macOS 26, *), appearance.effective() == .liquidGlass {
            background {
                ZStack(alignment: arrow?.edge == .bottom ? .bottomLeading : .topLeading) {
                    if let arrow {
                        Color.clear
                            .frame(width: PanelArrowShape.size.width, height: PanelArrowShape.size.height)
                            .glassEffect(.regular, in: PanelArrowShape(edge: arrow.edge))
                            .offset(x: arrow.x - PanelArrowShape.size.width / 2)
                    }
                    Color.clear
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: PanelShape.cornerRadius, style: .continuous))
                        .padding(arrow?.edge == .bottom ? .bottom : .top, arrow == nil ? 0 : PanelArrow.height)
                }
            }
        } else {
            surface(appearance, in: PanelShape(arrow: arrow))
        }
    }
}
