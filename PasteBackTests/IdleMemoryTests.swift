import AppKit
import Foundation
import Testing
@testable import PasteBack

/// "Save memory when idle": the panel's UI is freed a while after it closes,
/// and rebuilt, ready, the next time it opens.
@MainActor
@Suite(.serialized)
struct IdleMemoryTests {
    let defaults: UserDefaults
    let controller: PanelController

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "PasteBackIdle-\(UUID().uuidString)"))
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        let watcher = ClipboardWatcher(pasteboard: .withUniqueName()) { _ in }
        controller = PanelController(history: history, watcher: watcher, defaults: defaults, idleDelay: 0.2, registersShortcut: false)
    }

    @Test func savingMemoryIsOnByDefault() {
        #expect(defaults.bool(forKey: Preference.saveMemoryWhenIdle))
    }

    @Test func freesThePanelAfterItHasBeenClosedForAWhile() async throws {
        controller.show()
        controller.hide()
        #expect(controller.isPanelLoaded) // not straight away

        try await Task.sleep(for: .milliseconds(500))

        #expect(!controller.isPanelLoaded)
    }

    @Test func reopeningBeforeTheDelayKeepsIt() async throws {
        controller.show()
        controller.hide()
        try await Task.sleep(for: .milliseconds(80))
        controller.show()
        try await Task.sleep(for: .milliseconds(400))

        #expect(controller.isPanelLoaded)
        #expect(controller.isPanelVisible)
        controller.hide()
    }

    @Test func opensNormallyAfterBeingFreed() async throws {
        controller.show()
        controller.hide()
        try await Task.sleep(for: .milliseconds(500))
        #expect(!controller.isPanelLoaded)

        controller.show()

        #expect(controller.isPanelLoaded)
        #expect(controller.isPanelVisible)
        controller.hide()
    }

    @Test func keepsEverythingLoadedWhenTurnedOff() async throws {
        defaults.set(false, forKey: Preference.saveMemoryWhenIdle)
        controller.show()
        controller.hide()

        try await Task.sleep(for: .milliseconds(500))

        #expect(controller.isPanelLoaded)
    }

    /// Rebuilding must not make the shortcut feel slow.
    @Test func rebuildingThePanelIsFast() async throws {
        controller.show()
        controller.hide()
        try await Task.sleep(for: .milliseconds(500))

        let clock = ContinuousClock()
        let elapsed = clock.measure { controller.show() }
        controller.hide()

        print("Rebuilt and showed the panel in \(elapsed)")
        #expect(elapsed < .milliseconds(150))
    }
}
