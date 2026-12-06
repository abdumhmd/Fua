#if DEBUG
import SwiftUI

/// For tuning: every run of photos taken within a minute of each other, the feature-print distance
/// between neighbours, and the group each photo lands in at the current threshold.
struct SimilarityDebugView: View {
    @Environment(Cleanup.self) private var cleanup
    @State private var runs: [Grouper.Run] = []
    @State private var borderlineOnly = true

    /// Neighbour distances this close to the threshold are the ones a small move would change.
    private let margin = 0.15

    var body: some View {
        @Bindable var cleanup = cleanup
        let group = Dictionary(cleanup.similar.enumerated().flatMap { index, cluster in
            cluster.members.map { ($0.id, index + 1) }
        }, uniquingKeysWith: { a, _ in a })
        let shown = runs.filter { !borderlineOnly || $0.gaps.contains { abs($0 - cleanup.threshold) <= margin } }

        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.xl) {
                VStack(alignment: .leading, spacing: DS.Space.s) {
                    Eyebrow("Debug · similarity")
                    Text("Tune the threshold").font(DS.Typeface.display).foregroundStyle(.ink)
                    Text("Photos join a group when their feature prints are closer than the threshold. Lower is stricter.")
                        .font(DS.Typeface.callout).foregroundStyle(.muted)
                }

                VStack(alignment: .leading, spacing: DS.Space.s) {
                    HStack(spacing: DS.Space.l) {
                        Slider(value: $cleanup.threshold, in: 0.1...1.2, step: 0.05).frame(maxWidth: 360)
                        Text(String(format: "%.2f", cleanup.threshold)).font(DS.Typeface.technical).foregroundStyle(.ink)
                        Button("Reset") { cleanup.threshold = Grouper.defaultThreshold }.buttonStyle(.quiet)
                    }
                    Text("\(cleanup.similar.count.formatted()) groups · \(cleanup.similar.reduce(0) { $0 + $1.members.count }.formatted()) photos · \(runs.count.formatted()) runs within a minute")
                        .font(DS.Typeface.technical).foregroundStyle(.muted)
                    Toggle("Only runs with a distance within ±\(String(format: "%.2f", margin)) of the threshold", isOn: $borderlineOnly)
                        .toggleStyle(.checkbox).font(DS.Typeface.body).foregroundStyle(.ink)
                }

                LazyVStack(alignment: .leading, spacing: DS.Space.l) {
                    ForEach(shown.prefix(80)) { run in
                        RunRow(run: run, threshold: cleanup.threshold, group: group)
                    }
                }
                if shown.count > 80 {
                    Text("Showing the newest 80 of \(shown.count.formatted()).").font(DS.Typeface.technical).foregroundStyle(.muted)
                }
            }
            .padding(DS.Space.xxxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: cleanup.analysis?.done) { runs = await cleanup.runs() }
    }
}

private struct RunRow: View {
    let run: Grouper.Run
    let threshold: Double
    let group: [String: Int]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Eyebrow("\(run.photos.count) photos · \(run.photos[0].date!.formatted(.dateTime.year().month().day().hour().minute()))")
            ScrollView(.horizontal) {
                HStack(spacing: DS.Space.s) {
                    ForEach(Array(run.photos.enumerated()), id: \.element.id) { index, photo in
                        if index > 0 {
                            let gap = run.gaps[index - 1]
                            Text(String(format: "%.2f", gap))
                                .font(DS.Typeface.technical)
                                .foregroundStyle(gap < threshold ? .ink : .muted)
                                .underline(gap < threshold)
                        }
                        VStack(alignment: .leading, spacing: DS.Space.xs) {
                            AssetThumbnail(id: photo.id).frame(width: 88)
                                .clipShape(.rect(cornerRadius: DS.Radius.s))
                            Text(group[photo.id].map { "Group \($0)" } ?? "Alone")
                                .font(DS.Typeface.technical).foregroundStyle(group[photo.id] == nil ? .muted : .ink)
                        }
                    }
                }
            }
        }
        .hairlineCard(padding: DS.Space.m)
    }
}
#endif
