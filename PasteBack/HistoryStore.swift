import AppKit
import Foundation
import Observation
import OSLog
import SwiftData

/// One entry in the clipboard history.
@Model
final class ClipItem {
    var text: String
    /// When this text was last copied. Copying it again moves it to the top.
    var copiedAt: Date

    init(text: String, copiedAt: Date = .now) {
        self.text = text
        self.copiedAt = copiedAt
    }
}

/// The clipboard history: newest first, no duplicates, saved to disk.
@MainActor
@Observable
final class HistoryStore {
    /// Windows keeps 25 items, so that's the default.
    static let defaultLimit = 25

    private(set) var items: [ClipItem] = []

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let limit: Int
    @ObservationIgnored private let logger = Logger(
        subsystem: "io.github.srq95.pasteback", category: "history"
    )

    init(container: ModelContainer, limit: Int = defaultLimit) {
        self.context = ModelContext(container)
        self.limit = limit
        reload()
    }

    /// Adds a copy, or moves it to the top if the same text is already there.
    func add(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        if let existing = items.first(where: { $0.text == text }) {
            existing.copiedAt = .now
        } else {
            context.insert(ClipItem(text: text))
        }
        save()
        trimToLimit()
    }

    func clear() {
        for item in items { context.delete(item) }
        save()
    }

    /// Puts an item back on the clipboard. The watcher then sees the change
    /// and moves the item to the top of the history.
    func copy(_ item: ClipItem, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        pasteboard.setString(item.text, forType: .string)
    }

    // MARK: - Storage

    /// The on-disk history, in `~/Library/Application Support/<bundle ID>/`.
    ///
    /// An explicit location matters: without one, SwiftData uses a shared
    /// `default.store` that other non-sandboxed apps could also be using.
    static func makeContainer(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            let url = try url ?? defaultStoreURL()
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            configuration = ModelConfiguration(url: url)
        }
        return try ModelContainer(for: ClipItem.self, configurations: configuration)
    }

    private static func defaultStoreURL() throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: true
        )
        let folder = Bundle.main.bundleIdentifier ?? "io.github.srq95.pasteback"
        return appSupport.appendingPathComponent(folder).appendingPathComponent("History.store")
    }

    private func trimToLimit() {
        guard items.count > limit else { return }
        for item in items[limit...] { context.delete(item) }
        save()
    }

    private func save() {
        do {
            try context.save()
        } catch {
            logger.error("Couldn't save history: \(error.localizedDescription)")
        }
        reload()
    }

    private func reload() {
        let newestFirst = FetchDescriptor<ClipItem>(sortBy: [SortDescriptor(\.copiedAt, order: .reverse)])
        do {
            items = try context.fetch(newestFirst)
        } catch {
            logger.error("Couldn't load history: \(error.localizedDescription)")
        }
    }
}
