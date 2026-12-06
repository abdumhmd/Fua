import Photos
import SwiftUI

/// A square, cropped thumbnail of one asset, loaded when it appears.
struct AssetThumbnail: View {
    let id: String
    @State private var image: NSImage?

    private static let manager = PHCachingImageManager()

    var body: some View {
        Rectangle().fill(.paper2)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .task(id: id) {
                guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: Indexer.fetchOptions).firstObject
                else { return }
                image = await Thumbnails.image(for: asset, manager: Self.manager)
            }
            .accessibilityHidden(true)
    }
}
