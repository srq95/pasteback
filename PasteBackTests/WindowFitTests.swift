import AppKit
import SwiftUI
import Testing
@testable import PasteBack

@MainActor
struct WindowFitTests {
    func makeWindow(height: CGFloat) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 200, y: 200, width: 340, height: height),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        return window
    }

    /// After Clear, the dropdown must shrink to its content instead of
    /// leaving an empty, shadowed area.
    @Test func shrinksToTheContent() {
        let window = makeWindow(height: 600)
        WindowFit.fit(window, contentHeight: 220)

        #expect(window.contentLayoutRect.height == 220)
    }

    @Test func growsToTheContent() {
        let window = makeWindow(height: 220)
        WindowFit.fit(window, contentHeight: 480)

        #expect(window.contentLayoutRect.height == 480)
    }

    @Test func keepsTheTopEdgeInPlace() {
        let window = makeWindow(height: 600)
        let top = window.frame.maxY

        WindowFit.fit(window, contentHeight: 220)

        #expect(window.frame.maxY == top)
    }
}

@MainActor
struct MenuDropdownSizeTests {
    @Test func dropdownShrinksAfterClearingAndGrowsAgain() async throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        for index in 1...6 { history.add("Item \(index)") }
        let watcher = ClipboardWatcher(pasteboard: .withUniqueName()) { _ in }
        let view = MenuBarView(history: history, watcher: watcher, onShowPanel: {}, onCopy: { _ in })
        let window = NSWindow(
            contentRect: NSRect(x: 200, y: 200, width: 340, height: 700),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.contentView = NSHostingView(rootView: view)
        window.orderFrontRegardless()
        defer { window.close() }

        try await Task.sleep(for: .milliseconds(500))
        let full = window.contentLayoutRect.height
        let top = window.frame.maxY

        history.clear(pasteboard: .withUniqueName())
        try await Task.sleep(for: .milliseconds(500))
        let empty = window.contentLayoutRect.height

        history.add("One item")
        try await Task.sleep(for: .milliseconds(500))
        let one = window.contentLayoutRect.height

        print("Dropdown heights: 6 items \(Int(full)), empty \(Int(empty)), 1 item \(Int(one))")
        #expect(full < 700)               // fitted, not the window's starting size
        #expect(empty < full - 100)       // shrank after Clear
        #expect(one < full - 100)         // a single item is short too
        #expect(window.frame.maxY == top) // still hangs from the same place
    }
}
