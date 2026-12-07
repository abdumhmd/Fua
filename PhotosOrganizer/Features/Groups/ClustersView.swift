import SwiftUI

/// Duplicates or similar shots, one card per group, best first. "Keep best" stages the rest;
/// protected photos (favorites, hidden, in an album) are never staged for you.
struct ClustersView: View {
    let kind: Grouper.Kind

    var body: some View {
        ScrollView { ClustersContent(kind: kind) }
    }
}

struct ClustersContent: View {
    let kind: Grouper.Kind
    @Environment(Cleanup.self) private var cleanup
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var focused: String?
    @State private var previewing: String?
    @State private var width: CGFloat = 0

    var body: some View {
        let clusters = kind == .duplicate ? cleanup.duplicates : cleanup.similar
        // The card's grid is narrower than the list by the card's padding on both sides.
        let columns = KeyboardGrid.columns(width: width - 2 * DS.Space.l)
        let rows = clusters.flatMap { KeyboardGrid.rows($0.members.map(\.id), columns: columns) }
        let suggested = clusters.flatMap(\.suggested)
        let allStaged = !suggested.isEmpty && suggested.allSatisfy { cleanup.isStaged($0.id) }

        ScrollViewReader { proxy in
        VStack(alignment: .leading, spacing: DS.Space.xl) {
            VStack(alignment: .leading, spacing: DS.Space.s) {
                Eyebrow("\(kind == .duplicate ? "Duplicates" : "Similar shots") · \(groups(clusters.count)) · \(bytes(suggested.reduce(0) { $0 + $1.bytes })) to reclaim")
                Text(kind == .duplicate ? "The same photo, more than once" : "Different takes of one moment")
                    .font(DS.Typeface.display).foregroundStyle(.ink)
                if let progress = cleanup.analysis, progress.isActive {
                    ProgressLine(done: progress.done, total: progress.total, noun: "photos analyzed")
                    Text("Groups appear as photos are analyzed.").font(DS.Typeface.body).foregroundStyle(.muted)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: DS.Space.l) {
                Text(kind == .duplicate
                     ? "The same picture at the same size. The copy kept is a favorite, one in an album, or the largest file."
                     : "Taken within a minute of each other and alike, or one burst. The best is picked on sharpness, aesthetics and faces; favorites always win.")
                    .font(DS.Typeface.callout).foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !suggested.isEmpty {
                    Button(allStaged ? "Unstage all \(suggested.count.formatted())" : "Keep the best of every group") {
                        allStaged ? cleanup.unstage(suggested.map(\.id)) : cleanup.stage(suggested.map(entry))
                    }
                    .buttonStyle(.quiet)
                }
            }

            if clusters.isEmpty {
                HStack(spacing: DS.Space.xl) {
                    PhotoStack().frame(width: 200)
                    Text(cleanup.analysis?.isActive == true ? "Still looking." : "No groups found.")
                        .font(DS.Typeface.title).foregroundStyle(.ink)
                }
            } else {
                LazyVStack(alignment: .leading, spacing: DS.Space.l) {
                    ForEach(clusters) { ClusterCard(cluster: $0, entry: entry, focused: $focused, previewing: $previewing) }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            }
        }
        .padding(DS.Space.xxxl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(KeyboardGrid(rows: rows, focused: $focused, toggle: { id in
            if let photo = clusters.lazy.flatMap(\.members).first(where: { $0.id == id }) { cleanup.toggle(entry(photo)) }
        }, preview: { previewing = $0 }))
        .sheet(isPresented: Binding(get: { previewing != nil }, set: { if !$0 { previewing = nil } })) {
            // ← → walk through every group in order, so the best and its rivals sit next to each other.
            PhotoPreview(ids: clusters.flatMap { $0.members.map(\.id) }, current: $previewing,
                         caption: { id in caption(id, in: clusters) },
                         isStaged: cleanup.isStaged,
                         toggle: { id in
                             if let photo = clusters.lazy.flatMap(\.members).first(where: { $0.id == id }) { cleanup.toggle(entry(photo)) }
                         })
        }
        .onChange(of: previewing) { _, id in if let id { focused = id } }
        .onChange(of: focused) { _, id in
            // Lazy cards may not exist yet, so scroll to the card, which the outer stack knows.
            guard let id, let card = clusters.first(where: { $0.members.contains { $0.id == id } }) else { return }
            withAnimation(reduceMotion ? nil : DS.Motion.choose) { proxy.scrollTo(card.id) }
        }
        }
    }

    private func entry(_ photo: Grouper.Photo) -> Cleanup.Entry {
        (photo.id, kind == .duplicate ? "Duplicate" : "Similar shot", photo.bytes)
    }

    private func caption(_ id: String, in clusters: [Grouper.Cluster]) -> String {
        guard let g = clusters.firstIndex(where: { $0.members.contains { $0.id == id } }),
              let photo = clusters[g].members.first(where: { $0.id == id }) else { return "" }
        let cluster = clusters[g]
        let isBest = photo.id == cluster.best.id
        return (["Group \((g + 1).formatted()) of \(clusters.count.formatted())", isBest ? "Best" : nil,
                 ClusterCard.label(photo, isBest: isBest), ClusterCard.detail(photo, kind: cluster.kind)] as [String?])
            .compactMap { $0 }.joined(separator: " · ")
    }

    private func groups(_ n: Int) -> String { n == 1 ? "1 group" : "\(n.formatted()) groups" }
}

private struct ClusterCard: View {
    let cluster: Grouper.Cluster
    let entry: (Grouper.Photo) -> Cleanup.Entry
    @Binding var focused: String?
    @Binding var previewing: String?
    @Environment(Cleanup.self) private var cleanup

    var body: some View {
        let suggested = cluster.suggested
        let allStaged = !suggested.isEmpty && suggested.allSatisfy { cleanup.isStaged($0.id) }
        let sharpest = cluster.members.compactMap(\.sharpness).max() ?? 0

        VStack(alignment: .leading, spacing: DS.Space.m) {
            HStack(alignment: .firstTextBaseline) {
                Eyebrow(title)
                Spacer(minLength: DS.Space.l)
                if suggested.isEmpty {
                    Text("All protected").font(DS.Typeface.technical).foregroundStyle(.muted)
                } else {
                    Button(allStaged ? "Unstage" : "Keep best · stage \(suggested.count.formatted())") {
                        allStaged ? cleanup.unstage(suggested.map(\.id)) : cleanup.stage(suggested.map(entry))
                    }
                    .buttonStyle(.quiet)
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: DS.Space.m)],
                      alignment: .leading, spacing: DS.Space.l) {
                ForEach(cluster.members) { photo in
                    let isBest = photo.id == cluster.best.id
                    StageTile(id: photo.id, label: Self.label(photo, isBest: isBest), detail: Self.detail(photo, kind: cluster.kind),
                              help: help(photo, sharpest: sharpest), badge: isBest ? "Best" : nil,
                              staged: cleanup.isStaged(photo.id), focused: focused == photo.id,
                              preview: { previewing = photo.id }) {
                        focused = photo.id
                        cleanup.toggle(entry(photo))
                    }
                }
            }
        }
        .hairlineCard()
    }

    private var title: String {
        var parts = ["\(cluster.members.count) photos"]
        if cluster.members.contains(where: { $0.burstID != nil }) { parts.append("Burst") }
        if let date = cluster.members.compactMap(\.date).min() {
            parts.append(date.formatted(.dateTime.year().month().day().hour().minute()))
        }
        return parts.joined(separator: " · ")
    }

    static func label(_ photo: Grouper.Photo, isBest: Bool) -> String {
        if photo.isFavorite { return "Favorite" }
        if photo.isProtected { return "In an album or hidden" }
        return isBest ? "Keep" : "Suggested"
    }

    static func detail(_ photo: Grouper.Photo, kind: Grouper.Kind) -> String {
        let when = kind == .duplicate
            ? photo.date?.formatted(.dateTime.year().month().day())
            : photo.date?.formatted(.dateTime.hour().minute().second())
        return [bytes(photo.bytes), when].compactMap { $0 }.joined(separator: " · ")
    }

    private func help(_ photo: Grouper.Photo, sharpest: Double) -> String {
        var lines = ["\(photo.width) × \(photo.height)"]
        if let a = photo.aesthetics { lines.append(String(format: "Aesthetics %.2f", a)) }
        if let s = photo.sharpness { lines.append(String(format: "Sharpness %.0f", s)) }
        if let f = photo.faceQuality { lines.append(String(format: "Best face %.2f", f)) }
        if cluster.kind == .similar {
            lines.append(String(format: "Score %.2f", Grouper.quality(.similar, photo, sharpest: sharpest)))
        }
        return lines.joined(separator: "\n")
    }
}
