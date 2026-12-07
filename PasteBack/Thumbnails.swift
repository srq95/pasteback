import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Small previews of copied images, and file icons, kept in memory only
/// while needed.
@MainActor
enum Thumbnails {
    /// Previews are at most this many pixels on their longest side: sharp on
    /// Retina at the panel's size, and only a few KB.
    static let maxPixelSize = 360

    /// Writes a small PNG preview of `png` and returns the full image's size.
    static func write(from png: Data, to url: URL) -> (width: Int, height: Int)? {
        // No caching: each image is decoded once here, and a cached copy
        // would only take memory.
        guard let source = CGImageSourceCreateWithData(png as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              // Never decode an image that claims an enormous size.
              ClipContent.isReasonablySized(png),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                  kCGImageSourceShouldCacheImmediately: false,
              ] as CFDictionary),
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, thumbnail, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return (width, height)
    }

    private static let previews: NSCache<NSURL, NSImage> = {
        let cache = NSCache<NSURL, NSImage>()
        cache.countLimit = 60
        return cache
    }()

    static func preview(at url: URL) -> NSImage? {
        if let cached = previews.object(forKey: url as NSURL) { return cached }
        guard let image = NSImage(contentsOf: url) else { return nil }
        previews.setObject(image, forKey: url as NSURL)
        return image
    }

    private static let fileIcons: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 60
        return cache
    }()

    /// Drops cached previews and icons; they're reloaded when next needed.
    static func purge() {
        previews.removeAllObjects()
        fileIcons.removeAllObjects()
    }

    static func icon(forFile url: URL) -> NSImage {
        if let cached = fileIcons.object(forKey: url.path as NSString) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 32, height: 32)
        fileIcons.setObject(icon, forKey: url.path as NSString)
        return icon
    }
}
