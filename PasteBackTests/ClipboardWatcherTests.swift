import AppKit
import Testing
@testable import PasteBack

/// Each test uses its own private pasteboard, so the real clipboard is never touched.
@MainActor
final class ClipboardWatcherTests {
    let pasteboard = NSPasteboard.withUniqueName()
    /// Text copies as their text; other kinds as a short description.
    var captured: [String] = []
    var contents: [ClipContent] = []
    var sources: [String?] = []
    lazy var watcher = ClipboardWatcher(
        pasteboard: pasteboard, frontmostAppID: { "com.example.Editor" }
    ) { [unowned self] copy in
        self.captured.append(copy.content.testDescription)
        self.contents.append(copy.content)
        self.sources.append(copy.sourceAppID)
    }

    init() {
        _ = watcher // start watching before the test copies anything
    }

    /// Marks a copy the way Safari and Chrome do in private windows.
    private func copyPrivately(_ text: String, to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.perform(NSSelectorFromString("_setExpirationDate:"), with: NSDate(timeIntervalSinceNow: 300))
        pasteboard.setString(text, forType: .string)
    }

    @Test(.enabled(if: PrivateCopy.isSupported)) func skipsCopiesFromPrivateWindows() {
        copyPrivately("private", to: pasteboard)
        watcher.poll()
        #expect(captured.isEmpty)

        // The next normal copy is saved again.
        pasteboard.clearContents()
        pasteboard.setString("normal", forType: .string)
        watcher.poll()
        #expect(captured == ["normal"])
    }

    @Test(.enabled(if: PrivateCopy.isSupported)) func savesPrivateCopiesWhenTheSettingIsOff() {
        let pasteboard = NSPasteboard.withUniqueName()
        let watcher = ClipboardWatcher(pasteboard: pasteboard, skipsPrivateBrowsing: { false }) { self.captured.append($0.content.testDescription) }
        copyPrivately("private", to: pasteboard)
        watcher.poll()
        #expect(captured == ["private"])
    }

    @Test func ignoresWhatWasAlreadyOnTheClipboardAtLaunch() {
        let pasteboard = NSPasteboard.withUniqueName()
        pasteboard.clearContents()
        pasteboard.setString("old", forType: .string)

        let watcher = ClipboardWatcher(pasteboard: pasteboard) { self.captured.append($0.content.testDescription) }
        watcher.poll()

        #expect(captured.isEmpty)
    }

    @Test func capturesNewlyCopiedText() {
        copy("hello")
        watcher.poll()

        #expect(captured == ["hello"])
    }

    @Test func recordsTheAppThatWasFrontmostWhenCopying() {
        copy("hello")
        watcher.poll()

        #expect(sources == ["com.example.Editor"])
    }

    @Test func skipsCopiesFromExcludedApps() {
        let watcher = ClipboardWatcher(
            pasteboard: pasteboard,
            frontmostAppID: { "com.example.PasswordManager" },
            isExcluded: { $0 == "com.example.PasswordManager" }
        ) { self.captured.append($0.content.testDescription) }
        copy("secret")
        watcher.poll()

        #expect(captured.isEmpty)
    }

    @Test func recordsNothingWhilePaused() {
        watcher.isPaused = true
        copy("private")
        watcher.poll()

        #expect(captured.isEmpty)
    }

    /// Resuming must not pick up what was copied during the pause.
    @Test func resumingDoesNotRecordWhatWasCopiedWhilePaused() {
        watcher.isPaused = true
        copy("private")
        watcher.poll()
        watcher.isPaused = false
        watcher.poll()
        copy("public")
        watcher.poll()

        #expect(captured == ["public"])
    }

    @Test func doesNotCaptureTheSameChangeTwice() {
        copy("hello")
        watcher.poll()
        watcher.poll()

        #expect(captured == ["hello"])
    }

    @Test func capturesEachNewCopy() {
        copy("one")
        watcher.poll()
        copy("two")
        watcher.poll()

        #expect(captured == ["one", "two"])
    }

    /// Putting a history item back on the clipboard must not count as a new
    /// copy, or the item would jump to the top. Windows keeps the order too.
    @Test func ownWritesAreNotRecordedAsNewCopies() {
        watcher.write(.text("from history"))
        watcher.poll()

        #expect(captured.isEmpty)
        #expect(pasteboard.string(forType: .string) == "from history")
    }

    @Test func aRealCopyAfterAnOwnWriteIsStillRecorded() {
        watcher.write(.text("from history"))
        watcher.poll()
        copy("typed by hand")
        watcher.poll()

        #expect(captured == ["typed by hand"])
    }

    /// An app clears the clipboard, then writes to it. If we look in between,
    /// we must look again rather than miss the copy.
    @Test func catchesACopyThatWasStillBeingWritten() {
        pasteboard.clearContents()
        watcher.poll()
        pasteboard.setString("late", forType: .string)
        watcher.poll()

        #expect(captured == ["late"])
    }

    /// Some apps announce what they'll put on the clipboard before the data
    /// is actually there.
    @Test func catchesACopyWhoseDataArrivedAfterItsType() {
        pasteboard.declareTypes([.string], owner: nil)
        watcher.poll()
        pasteboard.setString("late", forType: .string)
        watcher.poll()

        #expect(captured == ["late"])
    }

    @Test func givesUpOnAClipboardThatStaysEmpty() {
        pasteboard.clearContents()
        for _ in 0..<20 { watcher.poll() }
        pasteboard.setString("late", forType: .string)
        watcher.poll()

        #expect(captured.isEmpty)
    }

    @Test(arguments: [
        "org.nspasteboard.ConcealedType",
        "org.nspasteboard.TransientType",
        "org.nspasteboard.AutoGeneratedType",
    ])
    func skipsItemsMarkedAsSecretOrTemporary(marker: String) {
        pasteboard.clearContents()
        pasteboard.declareTypes([.string, NSPasteboard.PasteboardType(marker)], owner: nil)
        pasteboard.setString("hunter2", forType: .string)
        pasteboard.setString("", forType: NSPasteboard.PasteboardType(marker))
        watcher.poll()

        #expect(captured.isEmpty)
    }

    @Test func ignoresCopiesWithNothingItUnderstands() {
        pasteboard.clearContents()
        pasteboard.setData(Data([1, 2, 3]), forType: .init("com.example.private-format"))
        watcher.poll()

        #expect(captured.isEmpty)
    }

    @Test func keepsFormattingAlongsideTheText() throws {
        let rtf = try #require(NSAttributedString(string: "bold").rtf(from: NSRange(location: 0, length: 4)))
        pasteboard.clearContents()
        pasteboard.setString("bold", forType: .string)
        pasteboard.setData(rtf, forType: .rtf)
        watcher.poll()

        #expect(contents == [.text("bold", rtf: rtf)])
    }

    @Test func capturesImages() throws {
        let png = try Self.samplePNG()
        pasteboard.clearContents()
        pasteboard.setData(png, forType: .png)
        watcher.poll()

        #expect(contents == [.image(png: png)])
    }

    /// Many apps only put TIFF on the clipboard. PNG is far smaller on disk.
    @Test func storesTiffImagesAsPng() throws {
        let tiff = try #require(NSImage(data: try Self.samplePNG())?.tiffRepresentation)
        pasteboard.clearContents()
        pasteboard.setData(tiff, forType: .tiff)
        watcher.poll()

        guard case .image(let png) = try #require(contents.first) else {
            Issue.record("expected an image"); return
        }
        #expect(png.starts(with: [0x89, 0x50, 0x4E, 0x47]))
    }

    @Test func capturesCopiedFiles() {
        let files = [URL(fileURLWithPath: "/tmp/a.txt"), URL(fileURLWithPath: "/tmp/b.pdf")]
        pasteboard.clearContents()
        pasteboard.writeObjects(files as [NSURL])
        watcher.poll()

        #expect(contents == [.files(files)])
    }

    /// Finder puts a file's icon and name on the clipboard too; it's still a file.
    @Test func aCopiedFileWinsOverItsIconAndName() throws {
        let file = URL(fileURLWithPath: "/tmp/a.txt")
        pasteboard.clearContents()
        pasteboard.writeObjects([file as NSURL])
        pasteboard.setData(try Self.samplePNG(), forType: .png)
        pasteboard.setString("a.txt", forType: .string)
        watcher.poll()

        #expect(contents == [.files([file])])
    }

    @Test func skipsHugeCopies() {
        copy(String(repeating: "x", count: ClipboardWatcher.maxTextLength + 1))
        watcher.poll()

        #expect(captured.isEmpty)
    }

    /// A huge copy is skipped at once, not read again and again.
    @Test func doesNotRetryHugeCopies() {
        copy(String(repeating: "x", count: ClipboardWatcher.maxTextLength + 1))
        watcher.poll()
        copy("small")
        pasteboard.clearContents()
        pasteboard.setString("small", forType: .string)
        watcher.poll()

        #expect(captured == ["small"])
    }

    @Test func writesFormattedTextBack() throws {
        let rtf = try #require(NSAttributedString(string: "bold").rtf(from: NSRange(location: 0, length: 4)))

        watcher.write(.text("bold", rtf: rtf))

        #expect(pasteboard.string(forType: .string) == "bold")
        #expect(pasteboard.data(forType: .rtf) == rtf)
    }

    @Test func writesPlainTextOnlyWhenAsked() throws {
        let rtf = try #require(NSAttributedString(string: "bold").rtf(from: NSRange(location: 0, length: 4)))

        watcher.write(.text("bold", rtf: rtf), plainText: true)

        #expect(pasteboard.string(forType: .string) == "bold")
        #expect(pasteboard.data(forType: .rtf) == nil)
    }

    @Test func writesImagesAndFilesBack() throws {
        let png = try Self.samplePNG()
        watcher.write(.image(png: png))
        #expect(pasteboard.data(forType: .png) == png)

        let file = URL(fileURLWithPath: "/tmp/a.txt")
        watcher.write(.files([file]))
        let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL]
        #expect(urls == [file])
        watcher.poll()
        #expect(captured.isEmpty)
    }

    /// Images over the pixel limit are skipped before anything decodes them.
    /// (The real limit is 100 megapixels; a 4 × 4 image stands in here.)
    @Test(arguments: [NSPasteboard.PasteboardType.png, .tiff])
    func skipsImagesWithTooManyPixels(type: NSPasteboard.PasteboardType) throws {
        let watcher = ClipboardWatcher(pasteboard: pasteboard, maxImagePixels: 10) { self.captured.append($0.content.testDescription) }
        let png = try Self.samplePNG()
        let data = type == .png ? png : try #require(NSImage(data: png)?.tiffRepresentation)
        pasteboard.clearContents()
        pasteboard.setData(data, forType: type)
        watcher.poll()

        #expect(captured.isEmpty)
    }

    @Test func pixelLimitIsCheckedFromTheImageSize() throws {
        let png = try Self.samplePNG() // 4 × 4 = 16 pixels
        #expect(ClipContent.isReasonablySized(png, maxPixels: 16))
        #expect(!ClipContent.isReasonablySized(png, maxPixels: 15))
        #expect(!ClipContent.isReasonablySized(Data("not an image".utf8), maxPixels: 100))
    }

    static func samplePNG() throws -> Data {
        let image = NSImage(size: NSSize(width: 4, height: 4), flipped: false) { rect in
            NSColor.systemPink.setFill()
            rect.fill()
            return true
        }
        let tiff = try #require(image.tiffRepresentation)
        return try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
    }

    private func copy(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

extension ClipContent {
    var testDescription: String {
        switch self {
        case .text(let text, _): text
        case .image: "<image>"
        case .files(let urls): urls.map(\.path).joined(separator: "\n")
        }
    }
}
