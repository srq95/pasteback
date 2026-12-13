import AppKit
import SwiftUI
import Testing
@testable import PasteBack

struct CaretPlacementTests {
    let screen = NSRect(x: 0, y: 60, width: 1680, height: 960)

    private func caret(_ x: CGFloat, _ y: CGFloat) -> NSRect { NSRect(x: x, y: y, width: 1, height: 16) }

    @Test func opensBelowTheLineWithTheArrowOnTheCursor() throws {
        let caret = caret(600, 900)
        let (frame, layout) = PanelPlacement.beside(caret, showsArrow: true, visibleFrame: screen)

        #expect(frame.maxY == caret.minY - PanelPlacement.caretGap)
        #expect(layout.arrow?.edge == .top)
        #expect(frame.minX + (try #require(layout.arrow).x) == caret.midX)
        #expect(frame.height == HistoryPanelView.size.height + PanelArrow.height)
    }

    @Test func opensAboveNearTheBottom() {
        let caret = caret(600, 120)
        let (frame, layout) = PanelPlacement.beside(caret, showsArrow: true, visibleFrame: screen)

        #expect(frame.minY == caret.maxY + PanelPlacement.caretGap)
        #expect(layout.arrow?.edge == .bottom)
    }

    /// Wherever you type, the panel stays on screen and off that line.
    @Test func neverCoversTheLineOrLeavesTheScreen() {
        for screen in [screen, NSRect(x: -1280, y: 40, width: 1280, height: 720)] {
            for x in stride(from: screen.minX, to: screen.maxX, by: 37) {
                for y in stride(from: screen.minY, to: screen.maxY - 16, by: 23) {
                    let caret = caret(x, y)
                    let (frame, layout) = PanelPlacement.beside(caret, showsArrow: true, visibleFrame: screen)
                    #expect(screen.contains(frame))
                    #expect(!frame.intersects(caret))
                    #expect(frame.height >= 320)
                    if let arrow = layout.arrow { #expect(abs(frame.minX + arrow.x - caret.midX) <= PanelPlacement.maxArrowOffset) }
                }
            }
        }
    }

    /// A prompt at the left edge of a full-width terminal window.
    @Test func keepsTheArrowNearTheScreensSide() throws {
        let (frame, layout) = PanelPlacement.beside(caret(24, 99), showsArrow: true, visibleFrame: screen)
        #expect(frame.minX == 0)
        #expect(abs(try #require(layout.arrow).x - 24) < 12)
    }

    @Test func hasNoArrowWhenItWouldPointAtTheWrongPlace() {
        #expect(PanelPlacement.beside(caret(1678, 900), showsArrow: true, visibleFrame: screen).layout.arrow == nil)
        #expect(PanelPlacement.beside(caret(2, 900), showsArrow: true, visibleFrame: screen).layout.arrow == nil)
        #expect(PanelPlacement.beside(caret(600, 900), showsArrow: false, visibleFrame: screen).layout.arrow == nil)
    }
}

struct CaretAnswerTests {
    let field = CGRect(x: 100, y: 100, width: 400, height: 200)

    @Test func acceptsACursorInsideItsField() {
        #expect(CaretLocator.isPlausible(CGRect(x: 120, y: 110, width: 1, height: 16), in: field))
        #expect(CaretLocator.isPlausible(CGRect(x: 120, y: 110, width: 0, height: 16), in: field))
    }

    /// What apps answer when they don't really know.
    @Test(arguments: [
        CGRect.zero, CGRect(x: 0, y: 0, width: 0, height: 16), CGRect(x: 120, y: 110, width: 1, height: 0),
        CGRect(x: 120, y: 110, width: 1, height: 900), CGRect(x: 900, y: 900, width: 1, height: 16),
        CGRect(x: CGFloat.infinity, y: 0, width: 1, height: 16),
    ])
    func rejectsNonsense(caret: CGRect) {
        #expect(!CaretLocator.isPlausible(caret, in: field))
    }

    /// Chrome's address bar gives only its frame and a character count.
    @Test func estimatesTheCursorInAOneLineField() {
        let bar = CGRect(x: 158, y: 81, width: 1219, height: 24)
        #expect(CaretLocator.estimatedCaret(in: bar, charactersBefore: 0).minX == 162)
        #expect((290...330).contains(CaretLocator.estimatedCaret(in: bar, charactersBefore: 21).minX))
        #expect(CaretLocator.estimatedCaret(in: bar, charactersBefore: 900).minX < bar.maxX)
    }

    /// With no text field active, apps answer with NSNotFound or other
    /// nonsense. Calculating with it crashed PasteBack 0.3.0.
    @Test func refusesNumbersThatWouldOverflow() {
        for index in [NSNotFound, Int.max - 1, Int.min, -1] {
            #expect(CaretLocator.usable(index: index) == nil)
            #expect(CaretLocator.usable(CFRange(location: index, length: 0)) == nil)
            #expect(CaretLocator.usable(CFRange(location: 0, length: index)) == nil)
        }
        for bad in [CGFloat.nan, .infinity, -.infinity, .greatestFiniteMagnitude] {
            #expect(CaretLocator.usable(CGRect(x: bad, y: 0, width: 1, height: 16)) == nil)
            #expect(CaretLocator.usable(CGRect(x: 0, y: 0, width: 1, height: bad)) == nil)
        }
        #expect(CaretLocator.usable(index: 0) == 0)
        #expect(CaretLocator.usable(CFRange(location: 21, length: 3))?.location == 21)
        #expect(CaretLocator.usable(CGRect(x: -1200, y: 81, width: 1, height: 24)) != nil)
    }

    @Test func convertsToAppKitCoordinates() {
        #expect(CaretLocator.flipped(CGRect(x: 10, y: 20, width: 1, height: 16), primaryHeight: 1000) == NSRect(x: 10, y: 964, width: 1, height: 16))
    }
}

@MainActor
@Suite(.serialized)
struct PanelPositionTests {
    let defaults: UserDefaults
    init() throws { defaults = try #require(UserDefaults(suiteName: "PasteBackPosition-\(UUID().uuidString)")) }

    private func frame(_ found: CaretLocator.Found?) throws -> (NSRect, PanelPlacement.Layout) {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        let controller = PanelController(
            history: history, watcher: ClipboardWatcher(pasteboard: .withUniqueName()) { _ in },
            defaults: defaults, registersShortcut: false, locateCaret: { found }
        )
        controller.show()
        defer { controller.hide() }
        return (try #require(controller.panelStorage).frame, controller.model.layout)
    }

    private var caret: CaretLocator.Found {
        let screen = NSScreen.screens[0].visibleFrame
        return .init(kind: .caret, rect: NSRect(x: screen.midX, y: screen.maxY - 60, width: 1, height: 16))
    }

    @Test func opensAtTheTypingCursorByDefault() throws {
        let (frame, layout) = try frame(caret)
        #expect(frame.maxY == caret.rect.minY - PanelPlacement.caretGap)
        #expect(layout.arrow != nil)
    }

    @Test func fallsBackToTheMouse() throws {
        let (frame, layout) = try frame(nil)
        #expect(frame.size == HistoryPanelView.size)
        #expect(layout.arrow == nil)
        #expect(frame.insetBy(dx: -1, dy: -1).contains(NSEvent.mouseLocation) || !NSScreen.screens[0].visibleFrame.contains(NSEvent.mouseLocation))
    }

    @Test func respectsTheSetting() throws {
        defaults.set(PanelPosition.center.rawValue, forKey: PanelPosition.storageKey)
        let (frame, layout) = try frame(caret)
        #expect(abs(frame.midX - (NSScreen.screens.map(\.visibleFrame.midX).min { abs($0 - frame.midX) < abs($1 - frame.midX) } ?? 0)) <= 1)
        #expect(layout.arrow == nil)
    }

    /// Writes pictures of the arrow for a look (only when asked).
    @Test(.enabled(if: ProcessInfo.processInfo.environment["PASTEBACK_ARROW"] != nil))
    func pictures() throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        for text in ["Can we move the review to Thursday at 3 pm?", "https://github.com/srq95/pasteback", "Hi Sam, the November invoice is attached."] { history.add(text) }
        defaults.set(Appearance.classic.rawValue, forKey: Appearance.storageKey) // glass can't be captured
        for (name, dark, edge) in [("light", false, VerticalEdge.top), ("dark", true, .bottom)] {
            let layout = PanelPlacement.Layout(height: 340, arrow: PanelArrow(edge: edge, x: 44))
            let model = HistoryPanelModel { _ in history.items.map(\.id) }
            model.reset(layout: layout)
            let panel = HistoryPanelView(history: history, model: model, actions: .init(choose: { _ in }, togglePin: { _ in }, delete: { _ in }, preview: { _ in }))
                .background(dark ? Color(white: 0.17) : .white, in: PanelShape(arrow: layout.arrow))
                .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
            let line = HStack(spacing: 0) { Text("Hello "); Rectangle().fill(.blue).frame(width: 2, height: 20); Spacer() }
                .font(.system(size: 16)).padding(.leading, 0)
            let view = VStack(alignment: .leading, spacing: 3) {
                if edge == .top { line }
                panel
                if edge == .bottom { line }
            }
            .padding(30).frame(width: 450)
            .background(dark ? Color(white: 0.1) : Color(white: 0.88))
            .environment(\.colorScheme, dark ? .dark : .light)
            .defaultAppStorage(defaults)
            let hosting = NSHostingView(rootView: view)
            hosting.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            hosting.frame.size = hosting.fittingSize
            let window = HistoryPanel(contentView: hosting)
            window.setFrameOrigin(NSPoint(x: -5000, y: 0)); window.orderFrontRegardless()
            RunLoop.main.run(until: .now + 0.6)
            let rep = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: ProcessInfo.processInfo.environment["PASTEBACK_ARROW"]! + "/arrow-\(name).png"))
            window.close()
        }
    }
}
