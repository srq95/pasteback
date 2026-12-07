import AppKit

/// What a copy holds, in the forms PasteBack keeps and pastes back.
enum ClipContent: Equatable {
    /// Text, with its formatting (RTF) when the app provided it.
    case text(String, rtf: Data? = nil)
    /// An image, kept as PNG.
    case image(png: Data)
    /// Files or folders copied in Finder.
    case files([URL])
}

extension ClipContent {
    /// Reads the most useful form from a pasteboard: files first (Finder also
    /// adds their icons and names), then text, then images. Nil if there's
    /// nothing PasteBack understands, or it's too large to keep.
    init?(pasteboard: NSPasteboard, maxTextLength: Int, maxImageBytes: Int) {
        let types = Set(pasteboard.types ?? [])

        if types.contains(.fileURL),
           let urls = pasteboard.readObjects(
               forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]
           ) as? [URL], !urls.isEmpty {
            self = .files(urls)
        } else if let text = pasteboard.string(forType: .string) {
            guard text.utf16.count <= maxTextLength else { return nil }
            let rtf = pasteboard.data(forType: .rtf).flatMap { $0.count <= maxTextLength ? $0 : nil }
            self = .text(text, rtf: rtf)
        } else if let png = pasteboard.data(forType: .png) {
            guard png.count <= maxImageBytes else { return nil }
            self = .image(png: png)
        } else if let tiff = pasteboard.data(forType: .tiff) {
            guard tiff.count <= maxImageBytes * 4,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]),
                  png.count <= maxImageBytes
            else { return nil }
            self = .image(png: png)
        } else {
            return nil
        }
    }

    /// Puts this on a pasteboard. `plainText` leaves out formatting.
    func write(to pasteboard: NSPasteboard, plainText: Bool = false) {
        pasteboard.clearContents()
        switch self {
        case .text(let text, let rtf):
            pasteboard.setString(text, forType: .string)
            if !plainText, let rtf { pasteboard.setData(rtf, forType: .rtf) }
        case .image(let png):
            pasteboard.setData(png, forType: .png)
            // Plenty of apps only read TIFF.
            if let tiff = NSImage(data: png)?.tiffRepresentation {
                pasteboard.setData(tiff, forType: .tiff)
            }
        case .files(let urls):
            pasteboard.writeObjects(urls as [NSURL])
        }
    }
}
