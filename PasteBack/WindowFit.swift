import AppKit
import SwiftUI

/// A weak reference to a window, for SwiftUI state. A strong one would make a
/// loop (the window owns the view, the view's state owns the window), and
/// the window could never be freed.
final class WeakWindow {
    weak var window: NSWindow?
}

/// Hands over the window a SwiftUI view is in.
struct WindowAccessor: NSViewRepresentable {
    let found: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = view.window { found(window) }
        }
    }
}

@MainActor
enum WindowFit {
    /// Makes the window's content `height` tall, keeping its top edge where
    /// it is (menus and panels hang from the top).
    static func fit(_ window: NSWindow, contentHeight height: CGFloat, animate: Bool = false) {
        resize(window, by: height - window.contentLayoutRect.height, animate: animate)
    }

    static func resize(_ window: NSWindow, by delta: CGFloat, animate: Bool = false) {
        guard abs(delta) > 0.5 else { return }
        var frame = window.frame
        frame.origin.y -= delta
        frame.size.height += delta
        window.setFrame(frame, display: true, animate: animate)
        // The shadow is drawn from the window's outline; redraw it to match.
        window.invalidateShadow()
    }
}
