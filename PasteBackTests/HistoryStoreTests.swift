import AppKit
import Foundation
import SwiftData
import Testing
@testable import PasteBack

@MainActor
struct HistoryStoreTests {
    let store: HistoryStore

    init() throws {
        store = HistoryStore(container: try HistoryStore.makeContainer(inMemory: true), limit: 3)
    }

    @Test func newestCopyComesFirst() {
        store.add("one")
        store.add("two")

        #expect(store.items.map(\.text) == ["two", "one"])
    }

    @Test func copyingTheSameTextAgainMovesItToTheTopWithoutDuplicating() {
        store.add("one")
        store.add("two")
        store.add("one")

        #expect(store.items.map(\.text) == ["one", "two"])
    }

    @Test func dropsTheOldestCopiesPastTheLimit() {
        for text in ["a", "b", "c", "d"] { store.add(text) }

        #expect(store.items.map(\.text) == ["d", "c", "b"])
    }

    @Test(arguments: ["", "   ", "\n\t "])
    func ignoresBlankText(text: String) {
        store.add(text)

        #expect(store.items.isEmpty)
    }

    @Test func clearRemovesEverything() {
        store.add("one")
        store.add("two")
        store.clear()

        #expect(store.items.isEmpty)
    }

    @Test func copyPutsTheItemBackOnTheClipboard() throws {
        let pasteboard = NSPasteboard.withUniqueName()
        store.add("hello")

        store.copy(try #require(store.items.first), to: pasteboard)

        #expect(pasteboard.string(forType: .string) == "hello")
    }

    @Test func historySurvivesARestart() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PasteBackTests-\(UUID().uuidString)")
            .appendingPathComponent("History.store")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        do {
            let first = HistoryStore(container: try HistoryStore.makeContainer(url: url))
            first.add("one")
            first.add("two")
        }
        let second = HistoryStore(container: try HistoryStore.makeContainer(url: url))

        #expect(second.items.map(\.text) == ["two", "one"])
    }
}
