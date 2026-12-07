import Foundation

/// Search: every word must appear somewhere, ignoring case and accents.
enum SearchMatch {
    static func matches(query: String, in fields: [String]) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        return words.allSatisfy { word in
            fields.contains { $0.range(of: word, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    /// The items matching `query`, in order.
    @MainActor
    static func filter(_ items: [ClipItem], query: String) -> [ClipItem] {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return items }
        return items.filter { matches(query: query, in: fields(of: $0)) }
    }

    /// What a history item can be found by.
    @MainActor
    static func fields(of item: ClipItem) -> [String] {
        var fields: [String] = []
        switch item.kind {
        case .text: fields.append(item.text)
        case .files: fields += item.fileURLs.map(\.lastPathComponent) + [item.text]
        case .image: fields += ["image", "picture", "screenshot"]
        }
        if let app = SourceApps.info(for: item.sourceAppID)?.name { fields.append(app) }
        return fields
    }
}
