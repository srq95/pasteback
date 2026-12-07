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

    @Test func remembersWhichAppTheCopyCameFrom() {
        store.add("one", sourceAppID: "com.apple.Safari")

        #expect(store.items.first?.sourceAppID == "com.apple.Safari")
    }

    @Test func copyingAgainFromAnotherAppUpdatesTheSource() {
        store.add("one", sourceAppID: "com.apple.Safari")
        store.add("one", sourceAppID: "com.apple.Notes")

        #expect(store.items.map(\.sourceAppID) == ["com.apple.Notes"])
    }

    @Test(arguments: ["", "   ", "\n\t "])
    func ignoresBlankText(text: String) {
        store.add(text)

        #expect(store.items.isEmpty)
    }

    @Test func clearRemovesEverything() {
        store.add("one")
        store.add("two")
        store.clear(pasteboard: NSPasteboard.withUniqueName())

        #expect(store.items.isEmpty)
    }

    @Test func clearAlsoEmptiesTheClipboard() {
        let pasteboard = NSPasteboard.withUniqueName()
        pasteboard.clearContents()
        pasteboard.setString("secret", forType: .string)
        store.add("secret")

        store.clear(pasteboard: pasteboard)

        #expect(pasteboard.string(forType: .string) == nil)
    }

    @Test func clearLeavesNoTraceOfTheTextOnDisk() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PasteBackTests-\(UUID().uuidString)")
            .appendingPathComponent("History.store")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = HistoryStore(container: try HistoryStore.makeContainer(url: url))
        let secret = "s3cr3t-token-\(UUID().uuidString)"

        store.add(secret)
        store.clear(pasteboard: NSPasteboard.withUniqueName())

        let folder = url.deletingLastPathComponent()
        for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
            let bytes = try Data(contentsOf: folder.appendingPathComponent(name))
            #expect(bytes.range(of: Data(secret.utf8)) == nil, "secret still in \(name)")
        }
    }

    @Test func savedHistoryIsExcludedFromBackups() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PasteBackTests-\(UUID().uuidString)")
            .appendingPathComponent("History.store")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        _ = try HistoryStore.makeContainer(url: url)

        let values = try url.deletingLastPathComponent()
            .resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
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
