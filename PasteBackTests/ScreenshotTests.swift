import AppKit
import SwiftUI
import Testing
@testable import PasteBack

/// Takes the screenshots for the README and website, using made-up sample
/// items (never the real clipboard) on a drawn backdrop (never the desktop).
///
/// Runs only through `scripts/screenshots.sh`, which needs Screen Recording
/// permission for the terminal.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PASTEBACK_SCREENSHOTS"] != nil), .serialized)
struct ScreenshotTests {
    let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["PASTEBACK_SCREENSHOTS"] ?? "/tmp")
    let margin: CGFloat = 56

    // MARK: Shots

    @Test func panel() async throws {
        let (history, model) = try sampleHistory()
        model.move(by: 1)
        try await shoot("panel", size: HistoryPanelView.size) { origin in
            [try panelWindow(history, model, at: origin)]
        }
    }

    @Test func panelLight() async throws {
        let (history, model) = try sampleHistory()
        try await shoot("panel-light", size: HistoryPanelView.size, dark: false) { origin in
            [try panelWindow(history, model, at: origin, dark: false)]
        }
    }

    @Test func search() async throws {
        let (history, model) = try sampleHistory()
        model.query = "invoice"
        try await shoot("search", size: HistoryPanelView.size) { origin in
            [try panelWindow(history, model, at: origin)]
        }
    }

    @Test func preview() async throws {
        let (history, model) = try sampleHistory()
        let imageIndex = try #require(history.items.firstIndex { $0.kind == .image })
        model.move(by: imageIndex)
        let gap = PanelPlacement.previewGap
        let size = CGSize(width: HistoryPanelView.size.width + gap + PreviewView.size.width, height: HistoryPanelView.size.height)
        try await shoot("preview", size: size) { origin in
            let panel = try panelWindow(history, model, at: origin)
            let preview = PreviewPanel(contentView: hosting(PreviewView(history: history, model: model), PreviewView.size))
            preview.appearance = NSAppearance(named: .darkAqua)
            preview.setFrameOrigin(NSPoint(x: origin.x + HistoryPanelView.size.width + gap, y: origin.y))
            preview.orderFrontRegardless()
            return [panel, preview]
        }
    }

    @Test func menu() async throws {
        let (history, _) = try sampleHistory()
        let watcher = ClipboardWatcher(pasteboard: .withUniqueName()) { _ in }
        let view = MenuBarView(history: history, watcher: watcher, onShowPanel: {}, onCopy: { _ in })
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        let content = hosting(view, nil)
        let size = content.fittingSize
        try await shoot("menu", size: size) { origin in
            let window = floatingWindow(content, frame: NSRect(origin: origin, size: size))
            return [window]
        }
    }

    @Test(arguments: [SettingsTab.general, .appearance, .shortcuts, .privacy])
    func settings(tab: SettingsTab) async throws {
        let (history, _) = try sampleHistory()
        let excluded = ExcludedApps(defaults: try #require(UserDefaults(suiteName: "PasteBackShots-\(UUID().uuidString)")))
        excluded.add("com.apple.keychainaccess")
        let view = SettingsView(history: history, excluded: excluded, forgetting: ForgetScheduler(history: history), initialTab: tab)
        let controller = NSHostingController(rootView: view)
        controller.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .closable]
        window.title = tab.title
        window.level = .floating
        window.appearance = NSAppearance(named: .darkAqua)
        // Let it size itself to the tab before measuring.
        window.setFrameOrigin(NSPoint(x: 80, y: 80))
        window.orderFrontRegardless()
        try await Task.sleep(for: .seconds(1.5))
        let size = window.frame.size
        try await shoot("settings-\(tab.rawValue)", size: size) { origin in
            window.setFrameOrigin(origin)
            window.orderFrontRegardless()
            return [window]
        }
    }

    // MARK: Sample data

    func sampleHistory() throws -> (HistoryStore, HistoryPanelModel) {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true), limit: 50)
        let now = Date.now
        func add(_ content: ClipContent, from app: String, minutesAgo: Double, pinned: Bool = false) {
            history.add(content, sourceAppID: app)
            if let item = history.items.first(where: { history.content(of: $0) == content }) {
                item.copiedAt = now.addingTimeInterval(-minutesAgo * 60)
                if pinned { history.togglePin(item) }
            }
        }
        add(.text("Our office address: 221 Garden Lane, Suite 4, San Francisco, CA 94107"), from: "com.apple.Notes", minutesAgo: 60 * 24 * 3, pinned: true)
        add(.files([URL(fileURLWithPath: NSHomeDirectory() + "/Documents/Invoices/Invoice-November.pdf")]), from: "com.apple.finder", minutesAgo: 95)
        add(.text("Hi Sam, the November invoice is attached. Thanks for a great month!"), from: "com.apple.mail", minutesAgo: 42)
        add(.image(png: try Self.sampleImage()), from: "com.apple.Preview", minutesAgo: 18)
        add(.text("git commit -m \"Add search to the clipboard panel\""), from: "com.apple.Terminal", minutesAgo: 7)
        add(.text("https://github.com/srq95/pasteback"), from: "com.apple.Safari", minutesAgo: 3)
        add(.text("Can we move the design review to Thursday at 3 pm?"), from: "com.apple.MobileSMS", minutesAgo: 0.2)
        let model = PanelModel { query in SearchMatch.filter(history.items, query: query).map(\.id) }
        model.reset(now: now)
        return (history, model)
    }

    /// A colorful "photo" for the image item.
    static func sampleImage() throws -> Data {
        let size = NSSize(width: 1600, height: 1000)
        let image = NSImage(size: size, flipped: false) { rect in
            NSGradient(colors: [NSColor(calibratedRed: 0.99, green: 0.73, blue: 0.45, alpha: 1),
                                NSColor(calibratedRed: 0.98, green: 0.44, blue: 0.52, alpha: 1),
                                NSColor(calibratedRed: 0.36, green: 0.18, blue: 0.84, alpha: 1)])?
                .draw(in: rect, angle: -60)
            NSColor(white: 1, alpha: 0.85).setFill()
            NSBezierPath(ovalIn: NSRect(x: 1080, y: 560, width: 260, height: 260)).fill()
            NSColor(calibratedRed: 0.10, green: 0.07, blue: 0.28, alpha: 0.9).setFill()
            let hills = NSBezierPath()
            hills.move(to: .zero)
            hills.curve(to: NSPoint(x: 1600, y: 260), controlPoint1: NSPoint(x: 500, y: 520), controlPoint2: NSPoint(x: 1000, y: 120))
            hills.line(to: NSPoint(x: 1600, y: 0))
            hills.close()
            hills.fill()
            return true
        }
        let tiff = try #require(image.tiffRepresentation)
        return try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
    }

    // MARK: Windows

    func hosting<V: View>(_ view: V, _ size: CGSize?) -> NSView {
        let hosting = NSHostingView(rootView: view)
        if let size { hosting.frame.size = size } else { hosting.frame.size = hosting.fittingSize }
        return hosting
    }

    func panelWindow(_ history: HistoryStore, _ model: HistoryPanelModel, at origin: NSPoint, dark: Bool = true) throws -> NSWindow {
        let view = HistoryPanelView(history: history, model: model, actions: .init(choose: { _ in }, togglePin: { _ in }, delete: { _ in }, preview: { _ in }))
        let panel = HistoryPanel(contentView: hosting(view, HistoryPanelView.size))
        panel.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        panel.setFrameOrigin(origin)
        panel.orderFrontRegardless()
        return panel
    }

    func floatingWindow(_ content: NSView, frame: NSRect) -> NSWindow {
        // A panel that can take focus, like the real dropdown, so its
        // buttons don't look dimmed.
        let window = HistoryPanel(contentView: content)
        window.setFrame(frame, display: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .floating
        window.appearance = NSAppearance(named: .darkAqua)
        window.orderFrontRegardless()
        window.makeKey()
        return window
    }

    /// The brand backdrop: a night sky with teal and pink glows, like the icon.
    func backdrop(_ frame: NSRect, dark: Bool) -> NSWindow {
        let view = ZStack {
            if dark {
                LinearGradient(colors: [Color(red: 0.17, green: 0.11, blue: 0.43), Color(red: 0.08, green: 0.06, blue: 0.23)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(red: 0.03, green: 0.71, blue: 0.83).opacity(0.65), .clear], center: .bottomLeading, startRadius: 0, endRadius: frame.width * 0.75)
                RadialGradient(colors: [Color(red: 0.85, green: 0.27, blue: 0.94).opacity(0.55), .clear], center: .topTrailing, startRadius: 0, endRadius: frame.width * 0.7)
            } else {
                LinearGradient(colors: [Color(red: 0.93, green: 0.91, blue: 1.0), Color(red: 0.86, green: 0.95, blue: 0.98)], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Color(red: 0.98, green: 0.44, blue: 0.52).opacity(0.35), .clear], center: .topTrailing, startRadius: 0, endRadius: frame.width * 0.7)
            }
        }
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: view)
        // Above every normal app window, so nothing from the real screen can
        // show behind the shot. The shot's windows are ordered in after it.
        window.level = .floating
        window.orderFrontRegardless()
        return window
    }

    // MARK: Capture

    /// The backdrop's corners are always colorful (violet, teal, pink or
    /// lavender); a terminal, browser or desktop there would usually be grey
    /// or white.
    func cornerIsBackdrop(_ file: URL) throws -> Bool {
        let rep = try #require(NSBitmapImageRep(data: try Data(contentsOf: file)))
        for (x, y) in [(6, 6), (rep.pixelsWide - 7, 6), (6, rep.pixelsHigh - 7), (rep.pixelsWide - 7, rep.pixelsHigh - 7)] {
            guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
            let channels = [color.redComponent, color.greenComponent, color.blueComponent]
            if channels.max()! - channels.min()! < 0.05 { return false }
        }
        return true
    }

    /// Shows the windows over the backdrop and captures that area.
    func shoot(_ name: String, size: CGSize, dark: Bool = true, windows: (NSPoint) throws -> [NSWindow]) async throws {
        let screen = try #require(NSScreen.main)
        let area = NSRect(
            x: screen.visibleFrame.minX + 40, y: screen.visibleFrame.maxY - 40 - size.height - margin * 2,
            width: size.width + margin * 2, height: size.height + margin * 2
        )
        // In front, so buttons and selections look as they do in use.
        NSApplication.shared.activate()
        let backdrop = backdrop(area, dark: dark)
        let shown = try windows(NSPoint(x: area.minX + margin, y: area.minY + margin))
        defer { (shown + [backdrop]).forEach { $0.orderOut(nil) } }
        try await Task.sleep(for: .seconds(1.5)) // layout, images and glass

        // screencapture measures from the top left of the main display. The
        // capture itself is done by scripts/screenshots.sh in the terminal,
        // which has the Screen Recording permission (this test process doesn't):
        // it picks up the request file and writes the image.
        let top = screen.frame.maxY - area.maxY
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("\(name).png")
        try? FileManager.default.removeItem(at: file)
        let request = folder.appendingPathComponent("\(name).request")
        try "\(Int(area.minX)),\(Int(top)),\(Int(area.width)),\(Int(area.height))".write(to: request, atomically: true, encoding: .utf8)
        for _ in 0..<100 where !FileManager.default.fileExists(atPath: file.path) {
            try await Task.sleep(for: .milliseconds(150))
        }
        try await Task.sleep(for: .milliseconds(300)) // let the file finish writing
        #expect(FileManager.default.fileExists(atPath: file.path), "No screenshot: run this through scripts/screenshots.sh")

        // Safety: the corner must be the drawn backdrop. If anything else
        // (another app's window) got into the shot, delete it and fail.
        if !(try cornerIsBackdrop(file)) {
            try? FileManager.default.removeItem(at: file)
            Issue.record("\(name): something other than the backdrop was captured; deleted the image")
        }
    }
}
