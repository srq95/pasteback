import AppKit

/// Recognizes copies made in private browsing windows.
///
/// Safari and Chrome (and browsers built on it) give what's copied in a private
/// window an expiration date, which tells macOS to leave it out of clipboard
/// history. macOS 26 and later can be asked about that mark. The method isn't
/// in the public SDK, so it's looked up by name and skipped if it's missing.
/// Firefox marks private copies as concealed instead, like passwords, and those
/// are always skipped (see `ClipboardWatcher.ignoredTypes`).
enum PrivateCopy {
    static let storageKey = "skipPrivateBrowsing"

    private static let shouldExclude = NSSelectorFromString("_shouldExcludeFromHistory")

    /// Whether this macOS can tell.
    static var isSupported: Bool { NSPasteboard.instancesRespond(to: shouldExclude) }

    static func isMarked(_ pasteboard: NSPasteboard) -> Bool {
        guard isSupported, let implementation = pasteboard.method(for: shouldExclude) else { return false }
        typealias Check = @convention(c) (NSPasteboard, Selector) -> ObjCBool
        return unsafeBitCast(implementation, to: Check.self)(pasteboard, shouldExclude).boolValue
    }
}
