import AppKit
import SwiftUI
import Testing
@testable import PasteBack

/// Switching Settings tabs resizes the window to the tab, without moving it:
/// the top edge stays where it is.
@MainActor
struct SettingsWindowTests {
    @Test func switchingTabsKeepsTheWindowsTopEdgeInPlace() async throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        let excluded = ExcludedApps(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let navigation = SettingsNavigation(tab: .general)
        let controller = SettingsWindowController {
            SettingsView(history: history, excluded: excluded, forgetting: ForgetScheduler(history: history), navigation: navigation)
        }
        controller.show()
        let window = try #require(controller.currentWindow)
        defer { window.close() }
        try await Task.sleep(for: .seconds(1))

        let top = window.frame.maxY
        let left = window.frame.minX
        var heights: [CGFloat] = [window.frame.height]

        for tab in [SettingsTab.shortcuts, .about, .privacy, .appearance, .general] {
            let before = window.frame.height
            navigation.tab = tab
            // Watch the switch as it happens, not just where it ends up.
            var samples: [NSRect] = []
            for _ in 0..<45 {
                try await Task.sleep(for: .milliseconds(20))
                samples.append(window.frame)
            }
            let after = window.frame.height
            #expect(samples.allSatisfy { abs($0.maxY - top) < 1 }, "top edge moved during the switch to \(tab.title)")
            // Straight to the new height: no detour in the other direction.
            let low = min(before, after) - 1, high = max(before, after) + 1
            #expect(samples.allSatisfy { $0.height >= low && $0.height <= high }, "height overshot during the switch to \(tab.title)")
            print("Settings \(tab.title): top \(Int(window.frame.maxY)) left \(Int(window.frame.minX)) height \(Int(window.frame.height))")
            #expect(abs(window.frame.maxY - top) < 1, "top edge moved on \(tab.title)")
            #expect(abs(window.frame.minX - left) < 1, "left edge moved on \(tab.title)")
            heights.append(window.frame.height)
        }

        #expect(Set(heights.map { Int($0) }).count > 2) // it really did resize per tab
    }
}

@MainActor
struct SettingsFirstOpenTests {
    /// The first open must already have the right size, the same as after
    /// switching to another tab and back.
    @Test func generalOpensAtItsFullSize() async throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        let excluded = ExcludedApps(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let navigation = SettingsNavigation(tab: .general)
        let controller = SettingsWindowController {
            SettingsView(history: history, excluded: excluded, forgetting: ForgetScheduler(history: history), navigation: navigation)
        }
        controller.show()
        let window = try #require(controller.currentWindow)
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(600))
        let firstOpen = window.frame.height

        navigation.tab = .about
        try await Task.sleep(for: .milliseconds(800))
        navigation.tab = .general
        try await Task.sleep(for: .milliseconds(800))
        let afterSwitching = window.frame.height

        print("General: first open \(Int(firstOpen)), after switching back \(Int(afterSwitching))")
        #expect(abs(firstOpen - afterSwitching) < 1)
    }

    /// Measurements arrive in a varying order; every order must fit.
    @Test func everyOpeningHasTheSameSize() async throws {
        let history = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true))
        let excluded = ExcludedApps(defaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        var heights: [Int] = []
        for _ in 0..<40 {
            let controller = SettingsWindowController {
                SettingsView(history: history, excluded: excluded, forgetting: ForgetScheduler(history: history))
            }
            controller.show()
            try await Task.sleep(for: .milliseconds(250))
            let window = try #require(controller.currentWindow)
            heights.append(Int(window.frame.height))
            window.close()
        }
        print("Openings: \(Dictionary(grouping: heights, by: \.self).mapValues(\.count))")
        #expect(Set(heights).count == 1)
    }
}
