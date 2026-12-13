import AppKit
import CryptoKit
import Foundation
import Observation
import OSLog
import SQLite3
import SwiftData

/// One entry in the clipboard history.
@Model
final class ClipItem {
    enum Kind: String {
        case text, image, files
    }

    /// The text; for files, their paths one per line; empty for images.
    var text: String
    /// When this was last copied. Copying it again moves it to the top.
    var copiedAt: Date
    /// Bundle ID of the app it was copied from, if known.
    var sourceAppID: String?
    /// Optional: items saved before images were supported have none (text).
    var kindRaw: String? = Kind.text.rawValue
    /// Pinned items stay at the top, don't count toward the limit, and
    /// survive Clear History.
    var isPinned: Bool = false
    /// The text's formatting as RTF, when the app provided it.
    var rtf: Data?
    /// For images: the PNG's file name in the images folder (its SHA-256).
    var imageName: String?
    var imageWidth: Int = 0
    var imageHeight: Int = 0

    var kind: Kind { kindRaw.flatMap(Kind.init) ?? .text }

    var fileURLs: [URL] {
        kind == .files ? text.split(separator: "\n").map { URL(fileURLWithPath: String($0)) } : []
    }

    init(text: String, kind: Kind = .text, sourceAppID: String? = nil, rtf: Data? = nil, imageName: String? = nil) {
        self.text = text
        self.copiedAt = .now
        self.sourceAppID = sourceAppID
        self.kindRaw = kind.rawValue
        self.rtf = rtf
        self.imageName = imageName
    }
}

/// The panel's highlight, tracking history items.
typealias HistoryPanelModel = PanelModel<PersistentIdentifier>

/// The clipboard history: pinned items first, then newest first, no
/// duplicates, saved to disk. Images are kept as PNG files next to it.
@MainActor
@Observable
final class HistoryStore {
    /// Windows keeps 25 items, so that's the default.
    static let defaultLimit = 25
    static let limitOptions = [10, 25, 50, 100]
    static let limitKey = "historyLimit"

    /// How many unpinned items to keep. Lowering it drops the oldest right away.
    var limit: Int {
        didSet { trimToLimit() }
    }

    private(set) var items: [ClipItem] = []

    @ObservationIgnored private let context: ModelContext
    /// The database file, or nil when the history is kept in memory only.
    @ObservationIgnored private let storeURL: URL?
    @ObservationIgnored let imagesFolder: URL
    @ObservationIgnored private let logger = Logger(
        subsystem: "io.github.srq95.pasteback", category: "history"
    )

    init(container: ModelContainer, limit: Int = defaultLimit) {
        self.context = ModelContext(container)
        // An in-memory store reports /dev/null as its location.
        let configuration = container.configurations.first
        let storeURL = configuration?.isStoredInMemoryOnly == false ? configuration?.url : nil
        self.storeURL = storeURL
        self.imagesFolder = storeURL?.deletingLastPathComponent().appendingPathComponent("Images")
            ?? FileManager.default.temporaryDirectory.appendingPathComponent("PasteBack-\(UUID().uuidString)")
        self.limit = limit
        try? FileManager.default.createDirectory(at: imagesFolder, withIntermediateDirectories: true)
        reload()
    }

    func add(_ text: String, sourceAppID: String? = nil) {
        add(.text(text), sourceAppID: sourceAppID)
    }

    /// Adds a copy, or moves it to the top if the same thing is already there.
    func add(_ content: ClipContent, sourceAppID: String? = nil) {
        let new: ClipItem
        switch content {
        case .text(let text, let rtf):
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            new = ClipItem(text: text, sourceAppID: sourceAppID, rtf: rtf)
        case .files(let urls):
            new = ClipItem(text: urls.map(\.path).joined(separator: "\n"), kind: .files, sourceAppID: sourceAppID)
        case .image(let png):
            let name = SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined() + ".png"
            let url = imagesFolder.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: url.path) {
                do {
                    try png.write(to: url, options: .atomic)
                } catch {
                    logger.error("Couldn't save image: \(error.localizedDescription)")
                    return
                }
            }
            new = ClipItem(text: "", kind: .image, sourceAppID: sourceAppID, imageName: name)
            let thumbnail = imagesFolder.appendingPathComponent(Self.thumbnailName(for: name))
            if let size = Thumbnails.write(from: png, to: thumbnail) {
                new.imageWidth = size.width
                new.imageHeight = size.height
            }
        }

        if let existing = items.first(where: { $0.isSameContent(as: new) }) {
            existing.copiedAt = .now
            existing.sourceAppID = sourceAppID
            if new.rtf != nil { existing.rtf = new.rtf }
        } else {
            context.insert(new)
        }
        save()
        trimToLimit()
    }

    /// What to put back on the clipboard for an item.
    func content(of item: ClipItem) -> ClipContent? {
        switch item.kind {
        case .text: return .text(item.text, rtf: item.rtf)
        case .files: return .files(item.fileURLs)
        case .image:
            guard let url = imageURL(of: item), let png = try? Data(contentsOf: url) else { return nil }
            return .image(png: png)
        }
    }

    func imageURL(of item: ClipItem) -> URL? {
        item.imageName.map { imagesFolder.appendingPathComponent($0) }
    }

    func thumbnailURL(of item: ClipItem) -> URL? {
        item.imageName.map { imagesFolder.appendingPathComponent(Self.thumbnailName(for: $0)) }
    }

    private static func thumbnailName(for imageName: String) -> String {
        imageName.replacingOccurrences(of: ".png", with: "-preview.png")
    }

    func togglePin(_ item: ClipItem) {
        item.isPinned.toggle()
        save()
        trimToLimit()
    }

    /// Automatic forgetting. Unlike `clear`, leaves the clipboard alone.
    func forgetAll(includingPinned: Bool) {
        remove(items.filter { includingPinned || !$0.isPinned })
    }

    func forget(olderThan cutoff: Date, includingPinned: Bool) {
        remove(items.filter { $0.copiedAt < cutoff && (includingPinned || !$0.isPinned) })
    }

    func delete(_ item: ClipItem) {
        guard items.contains(where: { $0.id == item.id }) else { return } // already gone
        remove([item])
    }

    /// Deletes everything except pinned items, including the leftover copies
    /// of deleted text that the database would otherwise keep in its unused
    /// space. Also empties the clipboard, so the last copy can't still be pasted.
    func clear(pasteboard: NSPasteboard = .general) {
        remove(items.filter { !$0.isPinned })
        pasteboard.clearContents()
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
        let unpinned = items.filter { !$0.isPinned }
        guard unpinned.count > limit else { return }
        remove(Array(unpinned[limit...]))
    }

    private func remove(_ doomed: [ClipItem]) {
        guard !doomed.isEmpty else { return }
        for item in doomed {
            for url in [imageURL(of: item), thumbnailURL(of: item)].compactMap(\.self) {
                try? FileManager.default.removeItem(at: url)
            }
            context.delete(item)
        }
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
            let fetched = try context.fetch(newestFirst)
            items = fetched.filter(\.isPinned) + fetched.filter { !$0.isPinned }
        } catch {
            logger.error("Couldn't load history: \(error.localizedDescription)")
        }
    }
}

private extension ClipItem {
    func isSameContent(as other: ClipItem) -> Bool {
        guard kind == other.kind else { return false }
        return kind == .image ? imageName == other.imageName : text == other.text
    }
}
