import AppKit
import SwiftUI
import Testing
@testable import PasteBack

/// Deleting in the real panel, with real key presses and clicks: the right
/// item leaves the history, and the list on screen shows the same thing.
@MainActor
@Suite(.serialized)
struct PanelDeleteTests {
    let history: HistoryStore
    let controller: PanelController
    let pasteboard = NSPasteboard.withUniqueName()
    let watcher: ClipboardWatcher

    init() throws {
        let defaults = try #require(UserDefaults(suiteName: "PasteBackDelete-\(UUID().uuidString)"))
        history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        for text in ["E", "D", "C", "B", "A"] { history.add("\(text) item") }
        watcher = ClipboardWatcher(pasteboard: pasteboard) { _ in }
        controller = PanelController(history: history, watcher: watcher, defaults: defaults, registersShortcut: false)
    }

    var names: String { history.items.map { String($0.text.prefix(1)) }.joined() }
    var highlighted: String? {
        history.items.first { $0.id == controller.model.selection }.map { String($0.text.prefix(1)) }
    }

    @Test func deletingWithTheKeyboard() async throws {
        let panel = try await open()
        defer { controller.hide() }

        press(panel, key: 125)
        press(panel, key: 51, .command)
        #expect(names == "ACDE")
        #expect(highlighted == "C")
        try await expectScreenMatchesHistory(panel)

        // Again and again, down to nothing: never gets stuck.
        press(panel, key: 51, .command)
        #expect(names == "ADE")
        press(panel, key: 51, .command)
        press(panel, key: 51, .command)
        #expect(names == "A")
        try await expectScreenMatchesHistory(panel)
        press(panel, key: 51, .command)
        press(panel, key: 51, .command)
        #expect(history.items.isEmpty)
    }

    /// Plain Backspace deletes too, as long as there's no search to edit.
    @Test(arguments: [NSEvent.ModifierFlags.command.rawValue, 0])
    func deletingWithKeysSentTheWayMacOSDoes(modifiers: UInt) async throws {
        let panel = try await open()
        defer { controller.hide() }
        panel.makeKey()
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)

        press(panel, key: 125, throughApp: true)
        press(panel, key: 125, throughApp: true)
        press(panel, key: 51, flags, "\u{7F}", throughApp: true)
        #expect(names == "ABDE")
        #expect(highlighted == "D")
        press(panel, key: 126, throughApp: true)
        press(panel, key: 51, flags, "\u{7F}", throughApp: true)
        #expect(names == "ADE")
        try await expectScreenMatchesHistory(panel)
    }

    @Test func backspaceEditsTheSearchWhileThereIsOne() async throws {
        let panel = try await open()
        defer { controller.hide() }
        controller.model.query = "item"
        try await settle()

        press(panel, key: 51, [], "\u{7F}")

        #expect(names == "ABCDE")
    }

    /// Holding Backspace to clear a search must not go on to delete items.
    @Test func holdingBackspaceDeletesNothing() async throws {
        let panel = try await open()
        defer { controller.hide() }

        press(panel, key: 51, [], "\u{7F}", isRepeat: true)

        #expect(names == "ABCDE")
    }

    @Test func deletingWithTheTrashButton() async throws {
        let panel = try await open()
        defer { controller.hide() }

        press(panel, key: 125)
        try await settle()
        for expected in ["ACDE", "ADE", "AE"] {
            try await clickTrash(panel, row: 1)
            try await settle()
            #expect(names == expected)
        }
        try await expectScreenMatchesHistory(panel)
    }

    @Test func deletingASearchResult() async throws {
        history.add("B other")
        let panel = try await open()
        defer { controller.hide() }

        controller.model.query = "b"
        press(panel, key: 125)
        press(panel, key: 51, .command)

        #expect(history.items.map(\.text) == ["B other", "A item", "C item", "D item", "E item"])
        try await expectScreenMatchesHistory(panel)
        controller.model.query = ""
        try await expectScreenMatchesHistory(panel)
    }

    /// Pinning moves the item to the top; Delete must still mean that item.
    @Test func deletingRightAfterPinning() async throws {
        let panel = try await open()
        defer { controller.hide() }

        press(panel, key: 125)
        press(panel, key: 125)
        press(panel, key: 35, .command, "p")
        #expect(names == "CABDE")
        #expect(highlighted == "C")
        try await expectScreenMatchesHistory(panel)

        press(panel, key: 51, .command)
        #expect(names == "ABDE")
        try await expectScreenMatchesHistory(panel)
    }

    @Test func deletingAfterSomethingNewWasCopied() async throws {
        let panel = try await open()
        defer { controller.hide() }

        press(panel, key: 125)
        history.add("N item")
        press(panel, key: 51, .command)

        #expect(names == "NACDE")
        try await expectScreenMatchesHistory(panel)
    }

    // MARK: The clipboard (what ⌘V pastes)

    @Test func deletingTheItemOnTheClipboardTakesItOffTheClipboard() async throws {
        pasteboard.clearContents()
        pasteboard.setString("A item", forType: .string)
        let panel = try await open()
        defer { controller.hide() }

        press(panel, key: 51, .command)

        #expect(names == "BCDE")
        #expect(pasteboard.string(forType: .string) == nil)
    }

    @Test func deletingAnotherItemLeavesTheClipboardAlone() async throws {
        pasteboard.clearContents()
        pasteboard.setString("A item", forType: .string)
        let panel = try await open()
        defer { controller.hide() }

        press(panel, key: 125)
        press(panel, key: 51, .command)

        #expect(names == "ACDE")
        #expect(pasteboard.string(forType: .string) == "A item")
    }

    @Test func alsoWorksForImagesAndFiles() throws {
        let png = try ScreenshotTests.sampleImage()
        let file = URL(fileURLWithPath: "/tmp/report.pdf")
        for content in [ClipContent.image(png: png), .files([file]), .text("Bold", rtf: Data("{\\rtf1 Bold}".utf8))] {
            watcher.write(content)
            watcher.removeFromClipboard(.text("something else"))
            #expect(pasteboard.types?.isEmpty == false)
            watcher.removeFromClipboard(content)
            #expect(pasteboard.types?.isEmpty != false)
        }
    }

    // MARK: Helpers

    private func settle() async throws { try await Task.sleep(for: .milliseconds(400)) }

    /// Opens the panel, then moves it off screen, away from the real mouse.
    private func open() async throws -> HistoryPanel {
        controller.show()
        let panel = try #require(controller.panelStorage)
        panel.setFrameOrigin(NSPoint(x: -5000, y: 0))
        // Whoever is using this Mac may be typing or clicking elsewhere:
        // keep that from closing the panel or pressing its keys.
        panel.onResignKey = nil
        Self.ignoreRealKeys
        try await settle()
        controller.model.reset()
        try await settle()
        return panel
    }

    /// Keys sent by these tests have a timestamp of 0; real ones don't.
    private static let ignoreRealKeys: Void = {
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { event in
            guard event.timestamp != 0 else { return event }
            print("IGNORED a real key press during the tests")
            return nil
        }
    }()

    private func press(_ panel: HistoryPanel, key: UInt16, _ modifiers: NSEvent.ModifierFlags = [], _ characters: String = "", isRepeat: Bool = false, throughApp: Bool = false) {
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
            windowNumber: panel.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: isRepeat, keyCode: key
        )!
        if throughApp { NSApp.sendEvent(event) } else { panel.sendEvent(event) }
    }

    /// Text rows are 56 points apart; the first button is 68 from the top.
    private func clickTrash(_ panel: HistoryPanel, row: Int) async throws {
        let point = NSPoint(x: 358, y: panel.frame.height - 68 - CGFloat(row) * 56)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            panel.sendEvent(try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
            )))
            try await Task.sleep(for: .milliseconds(60))
        }
    }

    /// Compares the rows on screen with a newly built list of the same items.
    private func expectScreenMatchesHistory(_ panel: HistoryPanel, sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await settle()
        let fresh = NSHostingView(rootView: HistoryPanelView(
            history: history, model: controller.model,
            actions: .init(choose: { _ in }, togglePin: { _ in }, delete: { _ in }, preview: { _ in })
        ))
        fresh.frame.size = HistoryPanelView.size
        let window = HistoryPanel(contentView: fresh)
        window.setFrameOrigin(NSPoint(x: -6000, y: 0))
        window.orderFrontRegardless()
        defer { window.close() }
        try await settle()
        let shown = try rows(of: try #require(panel.contentView))
        let expected = try rows(of: fresh)
        #expect(difference(shown, expected) < 0.001, "the list on screen differs from the history", sourceLocation: sourceLocation)
    }

    /// The list area (without the search field's blinking cursor).
    private func rows(of view: NSView) throws -> NSBitmapImageRep {
        let area = NSRect(x: 0, y: 50, width: view.bounds.width, height: 400)
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: area))
        view.cacheDisplay(in: area, to: rep)
        return rep
    }

    /// The share of clearly different pixels; text smoothing varies slightly.
    private func difference(_ a: NSBitmapImageRep, _ b: NSBitmapImageRep) -> Double {
        guard a.pixelsWide == b.pixelsWide, a.pixelsHigh == b.pixelsHigh else { return 1 }
        var different = 0, total = 0
        for y in stride(from: 0, to: a.pixelsHigh, by: 2) {
            for x in stride(from: 0, to: a.pixelsWide, by: 2) {
                total += 1
                guard let p = a.colorAt(x: x, y: y), let q = b.colorAt(x: x, y: y) else { continue }
                let gap = max(abs(p.redComponent - q.redComponent), abs(p.greenComponent - q.greenComponent),
                              abs(p.blueComponent - q.blueComponent), abs(p.alphaComponent - q.alphaComponent))
                if gap > 0.25 { different += 1 }
            }
        }
        return Double(different) / Double(total)
    }
}
