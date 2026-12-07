import Photos
import SwiftUI

/// One photo, large, for deciding. ← → move through the same list, Space stages or unstages, Esc closes.
struct PhotoPreview: View {
    let ids: [String]
    @Binding var current: String?
    /// What the tile says about a photo, such as "Best · Keep · 2.1 MB · 14:02:11".
    let caption: (String) -> String
    let isStaged: (String) -> Bool
    let toggle: (String) -> Void

    var body: some View {
        let id = current ?? ids.first ?? ""
        let index = ids.firstIndex(of: id) ?? 0
        let staged = isStaged(id)

        VStack(alignment: .leading, spacing: DS.Space.m) {
            HStack {
                Eyebrow("\((index + 1).formatted()) of \(ids.count.formatted())")
                Spacer()
                Button("Close") { current = nil }
                    .buttonStyle(.quiet)
                    .keyboardShortcut(.cancelAction)
            }

            LargePhoto(id: id)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    RoundedRectangle(cornerRadius: DS.Radius.m)
                        .strokeBorder(staged ? .ink : .clear, lineWidth: 2)
                }

            HStack(spacing: DS.Space.m) {
                Text(caption(id)).font(DS.Typeface.technical).foregroundStyle(.muted).lineLimit(1)
                Spacer(minLength: DS.Space.l)
                Button("Previous", systemImage: "chevron.left") { current = ids[max(index - 1, 0)] }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.quiet)
                    .keyboardShortcut(.leftArrow, modifiers: [])
                    .disabled(index == 0)
                Button(staged ? "Unstage" : "Stage") { toggle(id) }
                    .buttonStyle(.quiet)
                    .keyboardShortcut(.space, modifiers: [])
                Button("Next", systemImage: "chevron.right") { current = ids[min(index + 1, ids.count - 1)] }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.quiet)
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .disabled(index == ids.count - 1)
            }
        }
        .padding(DS.Space.l)
        .frame(width: 820, height: 560)
        .background(.paper)
    }
}

/// The thumbnail at once, then a sharper copy from what is on this Mac. Never downloads from iCloud.
private struct LargePhoto: View {
    let id: String
    @State private var image: NSImage?
    @State private var onlyThumbnail = false

    private static let manager = PHCachingImageManager()

    var body: some View {
        ZStack {
            Rectangle().fill(.paper2)
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
            }
        }
        .clipShape(.rect(cornerRadius: DS.Radius.m))
        .overlay(alignment: .bottomLeading) {
            if onlyThumbnail {
                Text("Full size is in iCloud. Showing the thumbnail.")
                    .font(DS.Typeface.technical).foregroundStyle(.ink)
                    .padding(.horizontal, DS.Space.s).padding(.vertical, DS.Space.xs)
                    .background(.paper, in: .rect(cornerRadius: DS.Radius.s))
                    .padding(DS.Space.s)
            }
        }
        .task(id: id) {
            image = nil
            onlyThumbnail = false
            guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: Indexer.fetchOptions).firstObject
            else { return }
            image = await Thumbnails.image(for: asset, manager: Self.manager)
            if let large = await Thumbnails.image(for: asset, side: 1600, manager: Self.manager),
               large.size.width > Thumbnails.side || large.size.height > Thumbnails.side {
                image = large
            } else {
                onlyThumbnail = image != nil
            }
        }
        .accessibilityLabel("Photo preview")
    }
}
