import AppKit
import Photos

/// ~256px thumbnails through PhotoKit. Network access is off: an image only in iCloud returns nil.
nonisolated enum Thumbnails {
    static let side: CGFloat = 256

    static var options: PHImageRequestOptions {
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat // one callback, never a degraded first pass
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false
        return options
    }

    /// `side` above 256 is for showing a photo larger, never for analysis.
    static func image(for asset: PHAsset, side: CGFloat = side, manager: PHImageManager) async -> NSImage? {
        await withCheckedContinuation { continuation in
            manager.requestImage(for: asset, targetSize: CGSize(width: side, height: side),
                                 contentMode: .aspectFit, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    static func cgImage(for asset: PHAsset, manager: PHImageManager) async -> CGImage? {
        await image(for: asset, manager: manager)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}
