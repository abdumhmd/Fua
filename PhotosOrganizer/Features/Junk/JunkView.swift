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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var focused: String?
    @State private var previewing: String?
    @State private var gridWidth: CGFloat = 0

    private var items: [JunkItem] {
        guard let filter else { return cleanup.junk }
        return cleanup.junk.filter { $0.reasons.contains(filter) }
    }

    var body: some View {
        let items = items
        let allStaged = !items.isEmpty && items.allSatisfy { cleanup.isStaged($0.id) }

        ScrollViewReader { proxy in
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
                        allStaged ? cleanup.unstage(items.map(\.id)) : cleanup.stage(items.map(\.entry))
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
                        JunkTile(item: item, staged: cleanup.isStaged(item.id), focused: focused == item.id,
                                 preview: { previewing = item.id }) {
                            focused = item.id
                            cleanup.toggle(item.entry)
                        }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
            }
        }
        .padding(DS.Space.xxxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(KeyboardGrid(rows: KeyboardGrid.rows(items.map(\.id), columns: KeyboardGrid.columns(width: gridWidth)),
                               focused: $focused, toggle: { id in
            if let item = items.first(where: { $0.id == id }) { cleanup.toggle(item.entry) }
        }, preview: { previewing = $0 }))
        .sheet(isPresented: Binding(get: { previewing != nil }, set: { if !$0 { previewing = nil } })) {
            PhotoPreview(ids: items.map(\.id), current: $previewing,
                         caption: { id in items.first { $0.id == id }.map { "\($0.reasonText) · \(JunkTile.detail($0))" } ?? "" },
                         isStaged: cleanup.isStaged,
                         toggle: { id in if let item = items.first(where: { $0.id == id }) { cleanup.toggle(item.entry) } })
        }
        // The ring follows the last photo previewed.
        .onChange(of: previewing) { _, id in if let id { focused = id } }
        .onChange(of: focused) { _, id in
            if let id { withAnimation(reduceMotion ? nil : DS.Motion.choose) { proxy.scrollTo(id) } }
        }
        }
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
    let focused: Bool
    let preview: () -> Void
    let toggle: () -> Void

    var body: some View {
        StageTile(id: item.id, label: item.reasonText, detail: Self.detail(item), help: help, staged: staged,
                  focused: focused, preview: preview, toggle: toggle)
    }

    static func detail(_ item: JunkItem) -> String {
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
