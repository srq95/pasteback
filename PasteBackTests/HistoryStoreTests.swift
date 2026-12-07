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

    // MARK: Images and files

    @Test func savesImagesAsFilesNextToTheHistory() throws {
        let png = try ClipboardWatcherTests.samplePNG()

        store.add(.image(png: png))

        let item = try #require(store.items.first)
        #expect(item.kind == .image)
        #expect(store.content(of: item) == .image(png: png))
        #expect(item.imageWidth == 4 && item.imageHeight == 4)
    }

    /// The panel shows a small saved preview, so opening it never has to
    /// decode a big screenshot.
    @Test func savesASmallPreviewOfEachImage() throws {
        store.add(.image(png: try ClipboardWatcherTests.samplePNG()))

        let item = try #require(store.items.first)
        let preview = try #require(store.thumbnailURL(of: item))
        #expect(FileManager.default.fileExists(atPath: preview.path))
    }

    @Test func theSameImageTwiceIsNotDuplicated() throws {
        let png = try ClipboardWatcherTests.samplePNG()
        store.add(.image(png: png))
        store.add("text")
        store.add(.image(png: png))

        #expect(store.items.map(\.kind) == [.image, .text])
    }

    @Test func remembersCopiedFiles() throws {
        let files = [URL(fileURLWithPath: "/tmp/a.txt"), URL(fileURLWithPath: "/tmp/b.pdf")]

        store.add(.files(files))

        let item = try #require(store.items.first)
        #expect(item.kind == .files)
        #expect(item.fileURLs == files)
        #expect(store.content(of: item) == .files(files))
    }

    @Test func keepsFormattingForPasting() throws {
        let rtf = Data("{\\rtf1 bold}".utf8)
        store.add(.text("bold", rtf: rtf))

        #expect(store.content(of: try #require(store.items.first)) == .text("bold", rtf: rtf))
    }

    @Test func deletingAnImageAlsoDeletesItsFile() throws {
        store.add(.image(png: try ClipboardWatcherTests.samplePNG()))
        let item = try #require(store.items.first)
        let file = try #require(store.imageURL(of: item))

        let preview = try #require(store.thumbnailURL(of: item))

        store.delete(item)

        #expect(store.items.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(!FileManager.default.fileExists(atPath: preview.path))
    }

    // MARK: Pin and delete

    /// Items saved before images were supported have no kind stored; they
    /// are text.
    @Test func itemsWithoutAStoredKindAreText() {
        let item = ClipItem(text: "old")
        item.kindRaw = nil

        #expect(item.kind == .text)
    }

    @Test func pinnedItemsStayAtTheTop() throws {
        store.add("old")
        store.add("new")
        store.togglePin(try #require(store.items.last))
        store.add("newest")

        #expect(store.items.map(\.text) == ["old", "newest", "new"])
        #expect(store.items.first?.isPinned == true)
    }

    @Test func unpinning() throws {
        store.add("one")
        let item = try #require(store.items.first)
        store.togglePin(item)
        store.togglePin(item)

        #expect(item.isPinned == false)
    }

    @Test func pinnedItemsDontCountTowardTheLimit() throws {
        store.add("keep")
        store.togglePin(try #require(store.items.first))
        for text in ["a", "b", "c", "d"] { store.add(text) }

        #expect(store.items.map(\.text) == ["keep", "d", "c", "b"])
    }

    @Test func clearKeepsPinnedItems() throws {
        store.add("keep")
        store.togglePin(try #require(store.items.first))
        store.add("drop")

        store.clear(pasteboard: NSPasteboard.withUniqueName())

        #expect(store.items.map(\.text) == ["keep"])
    }

    @Test func deletingRemovesJustThatItem() throws {
        store.add("one")
        store.add("two")

        store.delete(try #require(store.items.first))

        #expect(store.items.map(\.text) == ["one"])
    }

    @Test func loweringTheLimitDropsTheOldestRightAway() {
        for text in ["a", "b", "c"] { store.add(text) }

        store.limit = 2

        #expect(store.items.map(\.text) == ["c", "b"])
    }

    @Test func raisingTheLimitKeepsMoreFromThenOn() {
        store.limit = 4
        for text in ["a", "b", "c", "d", "e"] { store.add(text) }

        #expect(store.items.count == 4)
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
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for file in files where !file.hasDirectoryPath {
            let name = file.lastPathComponent
            let bytes = try Data(contentsOf: file)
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
