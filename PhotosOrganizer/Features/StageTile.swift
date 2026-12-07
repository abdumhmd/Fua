import SwiftUI

/// A photo that stages or unstages itself when clicked. Staged: an ink border and a check.
struct StageTile: View {
    let id: String
    let label: String
    let detail: String
    var help = ""
    /// A word over the corner of the photo, such as "Best".
    var badge: String?
    let staged: Bool
    /// Where the arrow keys are: a ring just outside the photo.
    var focused = false
    /// Opens the larger preview, from a button that shows on hover.
    var preview: (() -> Void)?
    let toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: toggle) {
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                AssetThumbnail(id: id)
                    .clipShape(.rect(cornerRadius: DS.Radius.m))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.m)
                        .strokeBorder(staged ? .ink : .hairline, lineWidth: staged ? 2 : DS.Stroke.hairline))
                    .overlay {
                        if focused {
                            RoundedRectangle(cornerRadius: DS.Radius.l)
                                .strokeBorder(.muted, lineWidth: DS.Stroke.hairline)
                                .padding(-DS.Space.xs)
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        if let badge {
                            Text(badge.uppercased())
                                .font(DS.Typeface.eyebrow).tracking(1.2).foregroundStyle(.ink)
                                .padding(.horizontal, DS.Space.s).padding(.vertical, DS.Space.xs)
                                .background(.paper, in: .rect(cornerRadius: DS.Radius.s))
                                .padding(DS.Space.s)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if staged {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.paper)
                                .frame(width: 20, height: 20)
                                .background(.ink, in: .circle)
                                .padding(DS.Space.s)
                        }
                    }
                Text(label.uppercased())
                    .font(DS.Typeface.eyebrow).tracking(1.2).foregroundStyle(.muted).lineLimit(1)
                Text(detail).font(DS.Typeface.technical).foregroundStyle(.muted).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A sibling of the tile's button, not inside it, so clicking it never stages.
        // The square matches the photo above the labels.
        .overlay(alignment: .top) {
            if let preview, hovering || focused {
                Color.clear.aspectRatio(1, contentMode: .fit)
                    .overlay(alignment: .bottomTrailing) {
                        Button("Preview", systemImage: "arrow.up.left.and.arrow.down.right", action: preview)
                            .labelStyle(.iconOnly)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.ink)
                            .frame(width: 24, height: 24)
                            .background(.paper, in: .rect(cornerRadius: DS.Radius.s))
                            .buttonStyle(.plain)
                            .padding(DS.Space.s)
                            .help("Preview (Return)")
                    }
            }
        }
        .onHover { hovering = $0 }
        .accessibilityAction(named: "Preview") { preview?() }
        .help(help)
        .accessibilityLabel([badge, label, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(staged ? "Staged. Activate to unstage." : "Activate to stage for removal.")
        .accessibilityAddTraits(staged ? .isSelected : [])
    }
}
