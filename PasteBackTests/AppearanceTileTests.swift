import AppKit
import SwiftUI
import Testing
@testable import PasteBack

/// Choosing a style updates the setting and, right away, the tiles.
@MainActor
struct AppearanceTileTests {
    @Test(.enabled(if: Appearance.isGlassAvailable))
    func switchingBackAndForthMovesTheSelection() async throws {
        let defaults = try #require(UserDefaults(suiteName: "PasteBackTiles-\(UUID().uuidString)"))
        let hosting = NSHostingView(rootView: AppearanceTab().defaultAppStorage(defaults).frame(width: 540))
        let window = NSWindow(contentRect: NSRect(x: -5000, y: 0, width: 540, height: 260), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.orderFrontRegardless()
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(500))

        #expect(try selected(in: hosting) == .liquidGlass)
        for choice in [Appearance.classic, .liquidGlass, .classic, .liquidGlass] {
            try await click(choice, in: window)
            #expect(defaults.string(forKey: Appearance.storageKey) == choice.rawValue)
            #expect(try selected(in: hosting) == choice)
        }
    }

    private func click(_ choice: Appearance, in window: NSWindow) async throws {
        let height = try #require(window.contentView).frame.height
        let point = NSPoint(x: choice == .liquidGlass ? 145 : 395, y: height - 130)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )))
            try await Task.sleep(for: .milliseconds(60))
        }
        try await Task.sleep(for: .milliseconds(400))
    }

    /// The tile with the accent-colored border, from its pixels.
    private func selected(in view: NSView) throws -> Appearance? {
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        if let folder = ProcessInfo.processInfo.environment["PASTEBACK_SETTINGS"] {
            try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(folder)/tile-\(Date.now.timeIntervalSince1970).png"))
        }
        let scale = CGFloat(rep.pixelsWide) / view.bounds.width
        func bluePixels(_ range: Range<CGFloat>) -> Int {
            var count = 0
            for x in stride(from: range.lowerBound, to: range.upperBound, by: 0.5) {
                let y: CGFloat = 130 // through the middle of the tiles' sides
                if let c = rep.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB),
                   c.blueComponent > 0.8, c.redComponent < 0.35 { count += 1 }
            }
            return count
        }
        let glass = bluePixels(24..<40), classic = bluePixels(272..<290)
        return glass > classic ? .liquidGlass : classic > glass ? .classic : nil
    }
}
