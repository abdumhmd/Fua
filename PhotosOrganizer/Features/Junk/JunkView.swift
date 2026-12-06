import SwiftUI

/// Screenshots, utility shots and low-quality photos, each with the reason it is here.
/// Clicking a photo stages it; nothing changes in the library until the tray is applied.
struct JunkView: View {
    var body: some View {
        ScrollView { JunkContent() }
    }
}

struct JunkContent: View {
    @Environment(Cleanup.self) private var cleanup
    @State private var filter: JunkReason?

    private var items: [JunkItem] {
        guard let filter else { return cleanup.junk }
        return cleanup.junk.filter { $0.reasons.contains(filter) }
    }

    var body: some View {
        let items = items
        let allStaged = !items.isEmpty && items.allSatisfy { cleanup.isStaged($0.id) }

        VStack(alignment: .leading, spacing: DS.Space.xl) {
            VStack(alignment: .leading, spacing: DS.Space.s) {
                Eyebrow("Junk · \(count(cleanup.junk.count)) · \(bytes(cleanup.junk.reduce(0) { $0 + $1.bytes }))")
                Text("Screenshots, receipts and blurry shots").font(DS.Typeface.display).foregroundStyle(.ink)
                if let progress = cleanup.analysis, progress.isActive {
                    ProgressLine(done: progress.done, total: progress.total, noun: "photos analyzed")
                    Text("Utility and low-quality flags appear as photos are analyzed.")
                        .font(DS.Typeface.body).foregroundStyle(.muted)
                }
            }

            // Segmented when it fits, a menu when the window is narrow.
            ViewThatFits(in: .horizontal) {
                filterPicker.pickerStyle(.segmented).fixedSize()
                filterPicker.pickerStyle(.menu).fixedSize()
            }

            HStack(alignment: .firstTextBaseline, spacing: DS.Space.l) {
                Text(filter?.explanation ?? "Click a photo to stage it. Favorites, hidden photos and photos in your albums are never suggested.")
                    .font(DS.Typeface.callout).foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !items.isEmpty {
                    Button(allStaged ? "Unstage all \(items.count.formatted())" : "Stage all \(items.count.formatted())") {
                        allStaged ? cleanup.unstage(items.map(\.id)) : cleanup.stage(items)
                    }
                    .buttonStyle(.quiet)
                }
            }

            if items.isEmpty {
                HStack(spacing: DS.Space.xl) {
                    PhotoStack().frame(width: 200)
                    Text(cleanup.analysis?.isActive == true ? "Still looking." : "Nothing to clean up here.")
                        .font(DS.Typeface.title).foregroundStyle(.ink)
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: DS.Space.m)],
                          alignment: .leading, spacing: DS.Space.l) {
                    ForEach(items) { item in
                        JunkTile(item: item, staged: cleanup.isStaged(item.id)) { cleanup.toggle(item) }
                    }
                }
            }
        }
        .padding(DS.Space.xxxl)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var filterPicker: some View {
        Picker("Show", selection: $filter) {
            Text("All · \(cleanup.junk.count.formatted())").tag(JunkReason?.none)
            ForEach(JunkReason.allCases) { reason in
                Text("\(reason.title) · \(cleanup.junk.count { $0.reasons.contains(reason) }.formatted())")
                    .tag(Optional(reason))
            }
        }
        .labelsHidden()
    }

    private func count(_ n: Int) -> String { n == 1 ? "1 item" : "\(n.formatted()) items" }
}

private struct JunkTile: View {
    let item: JunkItem
    let staged: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                AssetThumbnail(id: item.id)
                    .clipShape(.rect(cornerRadius: DS.Radius.m))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.m)
                        .strokeBorder(staged ? .ink : .hairline, lineWidth: staged ? 2 : DS.Stroke.hairline))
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
                Text(item.reasonText.uppercased())
                    .font(DS.Typeface.eyebrow).tracking(1.2).foregroundStyle(.muted).lineLimit(1)
                Text(detail).font(DS.Typeface.technical).foregroundStyle(.muted).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel("\(item.reasonText), \(detail)")
        .accessibilityHint(staged ? "Staged. Activate to unstage." : "Activate to stage for removal.")
        .accessibilityAddTraits(staged ? .isSelected : [])
    }

    private var detail: String {
        [bytes(item.bytes), item.creationDate?.formatted(.dateTime.year().month().day())]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private var help: String {
        var lines = item.reasons.map(\.explanation)
        if let a = item.aesthetics, let s = item.sharpness {
            lines.append(String(format: "Aesthetics %.2f · sharpness %.0f", a, s))
        }
        return lines.joined(separator: "\n")
    }
}

func bytes(_ value: Int64) -> String {
    value.formatted(.byteCount(style: .file))
}
