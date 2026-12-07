import AppKit
import ImageIO
import SwiftUI

/// The larger preview shown beside the panel (⌘Y). Follows the highlight.
struct PreviewView: View {
    static let size = CGSize(width: 460, height: 500)
    private static let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    let history: HistoryStore
    let model: PanelModel

    @AppStorage(Appearance.storageKey) private var appearance = Appearance.default

    var body: some View {
        let items = SearchMatch.filter(history.items, query: model.query)
        let item = model.selection.flatMap { items.indices.contains($0) ? items[$0] : nil }

        Group {
            if let item {
                content(for: item)
            } else {
                Text("Highlight an item to preview it")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .surface(appearance, in: Self.shape)
        .clipShape(Self.shape)
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func content(for item: ClipItem) -> some View {
        switch item.kind {
        case .text:
            ScrollView {
                Text(item.text)
                    .font(.system(size: 13))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .overlay(alignment: .bottomTrailing) {
                Text("\(item.text.count) characters")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(.background.opacity(0.7)))
                    .padding(12)
            }
        case .image:
            VStack(spacing: 10) {
                if let url = history.imageURL(of: item), let image = Self.largePreview(at: url) {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                Text("\(item.imageWidth) × \(item.imageHeight) pixels")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        case .files:
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(item.fileURLs, id: \.self) { url in
                        HStack(spacing: 10) {
                            Image(nsImage: Thumbnails.icon(forFile: url))
                                .resizable()
                                .frame(width: 32, height: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(url.lastPathComponent).font(.system(size: 13, weight: .medium))
                                Text((url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
        }
    }

    /// A screen-sized version of the image, decoded only as large as needed.
    private static func largePreview(at url: URL) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 1_200,
                  kCGImageSourceShouldCacheImmediately: false,
              ] as CFDictionary)
        else { return nil }
        return NSImage(cgImage: image, size: .zero)
    }
}

/// A panel that never takes keyboard focus; the history panel keeps it.
final class PreviewPanel: NSPanel {
    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(origin: .zero, size: PreviewView.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        self.contentView = contentView
        isFloatingPanel = true
        level = .floating
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
