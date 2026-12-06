import SwiftUI

/// Where the library's space goes, by kind and by year. Syncs the index on appear and on every library change.
struct DashboardView: View {
    @Environment(LibraryService.self) private var library
    @Environment(LibraryIndex.self) private var index

    var body: some View {
        ScrollView { DashboardContent() }
            .task { index.sync() }
            .onChange(of: library.changeCount) { index.sync() }
    }
}

struct DashboardContent: View {
    @Environment(LibraryService.self) private var library
    @Environment(LibraryIndex.self) private var index
    @Environment(\.openURL) private var openURL
    @State private var width: CGFloat = 0

    /// Wide enough for kinds and years side by side.
    private var isWide: Bool { width >= 1280 }

    var body: some View {
            VStack(alignment: .leading, spacing: DS.Space.xxl) {
                if let summary = index.summary {
                    header(summary)
                    if summary.total.count == 0 {
                        Text("Your library is empty.").font(DS.Typeface.callout).foregroundStyle(.muted)
                    } else {
                        let columns = isWide
                            ? AnyLayout(HStackLayout(alignment: .top, spacing: DS.Space.xxl))
                            : AnyLayout(VStackLayout(alignment: .leading, spacing: DS.Space.xxl))
                        columns {
                            kinds(summary)
                            years(summary)
                        }
                    }
                } else {
                    firstScan
                }

                if let error = index.error {
                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        Eyebrow("Index error")
                        Text(error).font(DS.Typeface.technical).foregroundStyle(.ink).textSelection(.enabled)
                    }
                }

                if library.access == .limited { limitedNote }

                #if DEBUG
                DebugGate()
                #endif
            }
            .padding(DS.Space.xxxl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    // MARK: Sections

    private var firstScan: some View {
        HStack(spacing: DS.Space.xxl) {
            PhotoStack().frame(width: 240)
            VStack(alignment: .leading, spacing: DS.Space.m) {
                Eyebrow("Indexing")
                Text("Reading your library").font(DS.Typeface.display).foregroundStyle(.ink)
                if let progress = index.activeProgress {
                    ProgressLine(progress: progress)
                }
                Text("Only details are read: dates, sizes, kinds. Quit any time; it picks up where it stopped.")
                    .font(DS.Typeface.body).foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 360, alignment: .leading)
        }
    }

    private func header(_ summary: StorageSummary) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Eyebrow("Library · \(items(summary.total.count)) · \(bytes(summary.total.bytes))")
            Text("Where your space goes").font(DS.Typeface.display).foregroundStyle(.ink)
            if let progress = index.activeProgress { ProgressLine(progress: progress) }
        }
    }

    private func kinds(_ summary: StorageSummary) -> some View {
        let present = summary.byKind.filter { $0.count > 0 }
        let lead = summary.largestKind!
        return VStack(alignment: .leading, spacing: DS.Space.l) {
            // The largest kind leads, wider and lit: it is where the eye should start.
            HStack(spacing: DS.Space.xl) {
                KindFigure(kind: AssetKind(rawValue: lead.id)!, lit: true).frame(width: 200)
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    Eyebrow(lead.id)
                    Text(bytes(lead.bytes)).font(DS.Typeface.display).foregroundStyle(.ink)
                    Text("\(items(lead.count)) · \(percent(lead.bytes, of: summary.total.bytes)) of the library")
                        .font(DS.Typeface.technical).foregroundStyle(.muted)
                }
                Spacer(minLength: 0)
            }
            .hairlineCard()

            HStack(alignment: .top, spacing: DS.Space.l) {
                ForEach(present.filter { $0.id != lead.id }) { bucket in
                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        KindFigure(kind: AssetKind(rawValue: bucket.id)!).frame(maxWidth: 160)
                        Eyebrow(bucket.id)
                        Text(bytes(bucket.bytes)).font(DS.Typeface.title).foregroundStyle(.ink)
                        Text(items(bucket.count)).font(DS.Typeface.technical).foregroundStyle(.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hairlineCard()
                }
            }
        }
    }

    private func years(_ summary: StorageSummary) -> some View {
        let largest = max(summary.byYear.map(\.bytes).max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: DS.Space.m) {
            Eyebrow("By year")
            Rectangle().fill(.hairline).frame(height: DS.Stroke.hairline)
            Grid(alignment: .leading, horizontalSpacing: DS.Space.l, verticalSpacing: DS.Space.s) {
                ForEach(summary.byYear) { year in
                    GridRow {
                        Text(year.id).font(DS.Typeface.technical).foregroundStyle(.ink)
                        Bar(fraction: Double(year.bytes) / Double(largest))
                        Text(bytes(year.bytes)).font(DS.Typeface.technical).foregroundStyle(.ink)
                            .gridColumnAlignment(.trailing)
                        Text(items(year.count)).font(DS.Typeface.technical).foregroundStyle(.muted)
                            .gridColumnAlignment(.trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var limitedNote: some View {
        HStack(spacing: DS.Space.l) {
            Text("Photos Organizer sees only part of your library. Allow full access to find everything.")
                .font(DS.Typeface.body).foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Privacy Settings") { openURL(.photosPrivacySettings) }.buttonStyle(.quiet)
        }
        .frame(maxWidth: 560, alignment: .leading)
        .hairlineCard()
    }

    // MARK: Formatting

    private func items(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count.formatted()) items"
    }

    private func bytes(_ value: Int64) -> String {
        value.formatted(.byteCount(style: .file))
    }

    private func percent(_ part: Int64, of whole: Int64) -> String {
        (whole > 0 ? Double(part) / Double(whole) : 0).formatted(.percent.precision(.fractionLength(0)))
    }
}

/// A hairline track with a muted fill.
private struct Bar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(.hairline)
                Rectangle().fill(.muted).frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: DS.Space.xs)
        .frame(minWidth: 120)
    }
}

private struct ProgressLine: View {
    let progress: Indexer.Progress

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Bar(fraction: Double(progress.done) / Double(max(progress.total, 1))).frame(maxWidth: 360)
            Text("\(progress.done.formatted()) of \(progress.total.formatted())")
                .font(DS.Typeface.technical).foregroundStyle(.muted)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
private struct DebugGate: View {
    @Environment(LibraryService.self) private var library

    var body: some View {
        @Bindable var library = library
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Eyebrow("Debug")
            Toggle("This is a test library. Allow destructive calls.", isOn: $library.debugTestLibraryConfirmed)
                .toggleStyle(.checkbox)
                .font(DS.Typeface.label).foregroundStyle(.ink)
            Text("Off at every launch. Open Photos with Option held to switch to a test library first.")
                .font(DS.Typeface.technical).foregroundStyle(.muted)
        }
        .frame(maxWidth: 560, alignment: .leading)
        .hairlineCard()
    }
}
#endif
