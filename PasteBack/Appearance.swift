import AppKit
import SwiftUI

/// How PasteBack's panel and menu look. Chosen in Settings.
enum Appearance: String, CaseIterable, Identifiable {
    /// Translucent glass that reflects what's behind it (macOS 26 and later).
    case liquidGlass
    /// Frosted material with solid edges; works on every supported macOS.
    case classic

    static let `default` = Appearance.liquidGlass
    static let storageKey = "appearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .liquidGlass: "Liquid Glass"
        case .classic: "Classic"
        }
    }

    static var isGlassAvailable: Bool {
        if #available(macOS 26, *) { true } else { false }
    }

    /// What's actually shown: Classic when Liquid Glass isn't available.
    func effective(glassAvailable: Bool = Appearance.isGlassAvailable) -> Appearance {
        self == .liquidGlass && !glassAvailable ? .classic : self
    }
}

/// What a copy looks like, for picking its icon.
enum ClipKind: Equatable {
    case text, link

    init(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let isLink = !trimmed.contains(where: \.isWhitespace)
            && (trimmed.hasPrefix("https://") || trimmed.hasPrefix("http://"))
            && URL(string: trimmed)?.host != nil
        self = isLink ? .link : .text
    }

    var symbol: String {
        switch self {
        case .text: "text.alignleft"
        case .link: "link"
        }
    }
}

extension View {
    /// The panel's background: Liquid Glass or Classic material, in `shape`.
    @ViewBuilder
    func surface(_ appearance: Appearance, in shape: some InsettableShape) -> some View {
        if #available(macOS 26, *), appearance.effective() == .liquidGlass {
            glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(.separator.opacity(0.6), lineWidth: 0.5))
        }
    }
}

/// Names and icons of the apps copies came from, looked up once per app.
@MainActor
enum SourceApps {
    private static var cache: [String: (name: String, icon: NSImage)?] = [:]

    /// Drops cached app icons; they're looked up again when next needed.
    static func purge() {
        cache.removeAll()
    }

    static func info(for bundleID: String?) -> (name: String, icon: NSImage)? {
        guard let bundleID else { return nil }
        if let cached = cache[bundleID] { return cached }
        let info = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map { url in
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 32, height: 32) // keep only a small rendition in use
            return (FileManager.default.displayName(atPath: url.path)
                .replacingOccurrences(of: ".app", with: ""), icon)
        }
        cache[bundleID] = info
        return info
    }
}
