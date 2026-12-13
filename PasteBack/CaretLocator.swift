import AppKit
import ApplicationServices
import OSLog

/// Finds where you're typing, through Accessibility (the permission pasting
/// already needs). Reads positions only, never the text.
@MainActor
enum CaretLocator {
    struct Found: Equatable {
        /// `field`: only the text field is known, so where in it is a guess.
        enum Kind { case caret, field }
        var kind: Kind
        /// In AppKit screen coordinates.
        var rect: NSRect
    }

    /// All questions to the other app together may take this long; a slow app
    /// must not make the shortcut feel slow.
    static let timeLimit: TimeInterval = 0.12
    /// The first time an app is asked. Chrome, for one, says it has no text
    /// field until something has shown interest in its accessibility, then
    /// answers properly a moment later.
    static let firstTimeLimit: TimeInterval = 0.35
    private static var asked: Set<pid_t> = []
    private static let logger = Logger(subsystem: "io.github.srq95.pasteback", category: "caret")

    /// Only a field up to this tall is a useful place by itself. In a whole
    /// page or editor, its edge can be far from where you're typing.
    static let maxFieldHeight: CGFloat = 120

    /// The typing cursor; else the text field it's in, if small; else nil.
    static func locate(in pid: pid_t?) -> Found? {
        guard let pid, pid != getpid(), AXIsProcessTrusted() else { return nil }
        let isFirstTime = asked.insert(pid).inserted
        let start = Date.now
        let reader = Reader(deadline: start.addingTimeInterval(isFirstTime ? firstTimeLimit : timeLimit))
        let app = AXUIElementCreateApplication(pid)

        var found = attempt(app, reader)
        if isFirstTime {
            reader.wake(app)
            while found?.kind != .caret, reader.hasTime {
                usleep(15_000)
                found = attempt(app, reader) ?? found
            }
        }
        logger.info("Typing cursor: \(found.map { "\($0.kind)" } ?? "not found", privacy: .public), \(Int(Date.now.timeIntervalSince(start) * 1000)) ms")
        return found
    }

    private static func attempt(_ app: AXUIElement, _ reader: Reader) -> Found? {
        guard let element = reader.element(app, kAXFocusedUIElementAttribute) else { return nil }
        return find(in: element, reader)
    }

    /// In one text view (also for trying it on a sample window).
    static func find(in element: AXUIElement) -> Found? {
        find(in: element, Reader(deadline: Date.now.addingTimeInterval(timeLimit)))
    }

    private static func find(in element: AXUIElement, _ reader: Reader) -> Found? {
        guard let primary = NSScreen.screens.first else { return nil }

        let field = reader.frame(of: element)
        if let caret = reader.caret(in: element), isPlausible(caret, in: field) {
            return Found(kind: .caret, rect: flipped(caret, primaryHeight: primary.frame.height))
        }
        if let field, reader.isTextField(element), field.width > 1, (1...maxFieldHeight).contains(field.height) {
            let spot = estimatedCaret(in: field, charactersBefore: reader.caretPosition(in: element))
            return Found(kind: .field, rect: flipped(spot, primaryHeight: primary.frame.height))
        }
        return nil
    }

    /// Roughly where the cursor is in a one-line field that won't say, such as
    /// Chrome's address bar: from how many characters come before it, at an
    /// average width. (Measuring the text would be exact, but means reading it.)
    nonisolated static func estimatedCaret(in field: CGRect, charactersBefore: Int?) -> CGRect {
        let isOneLine = field.height <= 40
        let offset = 4 + CGFloat(isOneLine ? charactersBefore ?? 0 : 0) * 7
        return CGRect(x: min(field.minX + offset, field.maxX - 4), y: field.minY, width: 1, height: field.height)
    }

    /// Some apps answer with an empty rectangle, the corner of the screen, or
    /// the whole page. Those must not be trusted.
    nonisolated static func isPlausible(_ caret: CGRect, in field: CGRect?) -> Bool {
        guard caret.origin.x.isFinite, caret.origin.y.isFinite, (4...200).contains(caret.height) else { return false }
        guard let field, field.width > 1, field.height > 1 else { return caret.origin != .zero }
        return field.insetBy(dx: -8, dy: -8).intersects(caret.insetBy(dx: -0.5, dy: 0))
    }

    // Numbers from other apps are checked here, before anything is calculated
    // with them. "No cursor" often comes as NSNotFound, the largest integer:
    // adding 1 to it crashed PasteBack.

    /// Far beyond any real text position or line number.
    nonisolated static let maxIndex = Int(Int32.max)

    nonisolated static func usable(_ range: CFRange) -> CFRange? {
        (0...maxIndex).contains(range.location) && (0...maxIndex).contains(range.length) ? range : nil
    }

    nonisolated static func usable(index: Int) -> Int? {
        (0...maxIndex).contains(index) ? index : nil
    }

    nonisolated static func usable(_ rect: CGRect) -> CGRect? {
        let numbers = [rect.origin.x, rect.origin.y, rect.size.width, rect.size.height]
        return numbers.allSatisfy { $0.isFinite && abs($0) < 1_000_000 } ? rect : nil
    }

    /// Accessibility measures from the top left of the main screen; AppKit
    /// from its bottom left.
    nonisolated static func flipped(_ rect: CGRect, primaryHeight: CGFloat) -> NSRect {
        NSRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Asks one app, giving up at the deadline.
    private struct Reader {
        let deadline: Date

        var hasTime: Bool { deadline.timeIntervalSinceNow > 0.02 }

        /// Asking for its role is what makes Chrome start answering.
        func wake(_ app: AXUIElement) { _ = value(app, kAXRoleAttribute) }

        private func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
            guard prepare(element) else { return nil }
            var value: CFTypeRef?
            return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
        }

        private func value(_ element: AXUIElement, _ attribute: String, for parameter: CFTypeRef) -> CFTypeRef? {
            guard prepare(element) else { return nil }
            var value: CFTypeRef?
            return AXUIElementCopyParameterizedAttributeValue(element, attribute as CFString, parameter, &value) == .success ? value : nil
        }

        private func prepare(_ element: AXUIElement) -> Bool {
            let left = deadline.timeIntervalSinceNow
            guard left > 0.002 else { return false }
            AXUIElementSetMessagingTimeout(element, Float(left))
            return true
        }

        func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
            guard let value = value(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
            return (value as! AXUIElement)
        }

        private func rect(_ value: CFTypeRef?) -> CGRect? {
            guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
            var rect = CGRect.zero
            return AXValueGetValue(value as! AXValue, .cgRect, &rect) ? CaretLocator.usable(rect) : nil
        }

        private func range(_ value: CFTypeRef?) -> CFRange? {
            guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
            var range = CFRange()
            return AXValueGetValue(value as! AXValue, .cfRange, &range) ? CaretLocator.usable(range) : nil
        }

        private func index(_ value: CFTypeRef?) -> Int? {
            (value as? Int).flatMap(CaretLocator.usable(index:))
        }

        func frame(of element: AXUIElement) -> CGRect? { rect(value(element, "AXFrame")) }

        func isTextField(_ element: AXUIElement) -> Bool {
            let role = value(element, kAXRoleAttribute) as? String
            return [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role)
        }

        func caretPosition(in element: AXUIElement) -> Int? {
            range(value(element, kAXSelectedTextRangeAttribute)).map { $0.location + $0.length }
        }

        func caret(in element: AXUIElement) -> CGRect? {
            if let end = caretPosition(in: element) {
                if let caret = bounds(element, CFRange(location: end, length: 0)), caret.height >= 4 {
                    return CGRect(x: caret.minX, y: caret.minY, width: 1, height: caret.height)
                }
                if let caret = pastEndOfLine(element, position: end) { return caret }
                // Some apps only measure real characters: use the edge of the
                // one before the cursor, or the one after it.
                if end > 0, let before = bounds(element, CFRange(location: end - 1, length: 1)), before.height >= 4, before.width < 100 {
                    return CGRect(x: before.maxX, y: before.minY, width: 1, height: before.height)
                }
                if let after = bounds(element, CFRange(location: end, length: 1)), after.height >= 4 {
                    return CGRect(x: after.minX, y: after.minY, width: 1, height: after.height)
                }
            }
            // Safari and other WebKit views.
            if let markers = value(element, "AXSelectedTextMarkerRange"),
               let caret = rect(value(element, "AXBoundsForTextMarkerRange", for: markers)), caret.height >= 4 {
                return CGRect(x: caret.maxX, y: caret.maxY - min(caret.height, 40), width: 1, height: min(caret.height, 40))
            }
            return nil
        }

        /// Terminal programs can put the cursor past the end of a line's text
        /// (Claude Code does after a space). The position then counts into the
        /// next line, but the line number is still right: use that line's end.
        private func pastEndOfLine(_ element: AXUIElement, position: Int) -> CGRect? {
            guard let line = index(value(element, kAXInsertionPointLineNumberAttribute)),
                  let counted = index(value(element, kAXLineForIndexParameterizedAttribute, for: position as CFNumber)),
                  counted == line + 1,
                  let range = range(value(element, kAXRangeForLineParameterizedAttribute, for: line as CFNumber)), range.length > 0,
                  let lineEnd = bounds(element, CFRange(location: range.location + range.length - 1, length: 1)),
                  let first = bounds(element, CFRange(location: range.location, length: 1)), lineEnd.height >= 4
            else { return nil }
            // At least one space past the text; how many isn't reported.
            let space = first.width < 40 ? first.width : 0
            return CGRect(x: lineEnd.minX + space, y: lineEnd.minY, width: 1, height: lineEnd.height)
        }

        private func bounds(_ element: AXUIElement, _ range: CFRange) -> CGRect? {
            var range = range
            guard let parameter = AXValueCreate(.cfRange, &range) else { return nil }
            return rect(value(element, kAXBoundsForRangeParameterizedAttribute, for: parameter))
        }
    }
}
