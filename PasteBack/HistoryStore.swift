import AppKit
import Foundation
import Observation
import OSLog
import SQLite3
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
    /// The database file, or nil when the history is kept in memory only.
    @ObservationIgnored private let storeURL: URL?
    @ObservationIgnored private let limit: Int
    @ObservationIgnored private let logger = Logger(
        subsystem: "io.github.srq95.pasteback", category: "history"
    )

    init(container: ModelContainer, limit: Int = defaultLimit) {
        self.context = ModelContext(container)
        // An in-memory store reports /dev/null as its location.
        let configuration = container.configurations.first
        self.storeURL = configuration?.isStoredInMemoryOnly == false ? configuration?.url : nil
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

    /// Deletes everything, including the leftover copies of deleted text
    /// that the database would otherwise keep in its unused space. Also
    /// empties the clipboard, so the last copy can't still be pasted.
    func clear(pasteboard: NSPasteboard = .general) {
        for item in items { context.delete(item) }
        save()
        wipeDeletedData()
        pasteboard.clearContents()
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
            var folder = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // Clipboard history can contain secrets: keep it out of Time Machine
            // and iCloud backups.
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try folder.setResourceValues(values)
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

    /// SQLite doesn't erase deleted rows: their text stays in the file's free
    /// space and in the write-ahead log until overwritten. VACUUM rebuilds the
    /// file without it, and the TRUNCATE checkpoint empties the log.
    private func wipeDeletedData() {
        guard let storeURL else { return }
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(storeURL.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
            logger.error("Couldn't open history to wipe deleted data")
            return
        }
        sqlite3_busy_timeout(db, 2_000)
        for sql in ["PRAGMA wal_checkpoint(TRUNCATE)", "VACUUM", "PRAGMA wal_checkpoint(TRUNCATE)"] {
            if sqlite3_exec(db, sql, nil, nil, nil) != SQLITE_OK {
                logger.error("Wiping deleted data failed at \(sql): \(String(cString: sqlite3_errmsg(db)))")
                return
            }
        }
    }

    private func trimToLimit() {
        guard items.count > limit else { return }
        for item in items[limit...] { context.delete(item) }
        save()
        wipeDeletedData()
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
