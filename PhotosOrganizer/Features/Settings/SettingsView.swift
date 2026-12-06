import SwiftUI

/// ⌘, — appearance, how alike similar shots must be, and a way to start the cache over.
struct SettingsView: View {
    @Environment(Cleanup.self) private var cleanup
    @Environment(Pipeline.self) private var pipeline
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.light
    @State private var confirmRebuild = false

    var body: some View {
        @Bindable var cleanup = cleanup
        VStack(alignment: .leading, spacing: DS.Space.xl) {
            section("Appearance") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }

            section("Similar shots") {
                HStack(spacing: DS.Space.m) {
                    Text("Stricter").font(DS.Typeface.technical).foregroundStyle(.muted)
                    Slider(value: $cleanup.threshold, in: 0.05...1.0, step: 0.05)
                    Text("Looser").font(DS.Typeface.technical).foregroundStyle(.muted)
                }
                HStack {
                    Text(String(format: "Threshold %.2f · %@ groups", cleanup.threshold, cleanup.similar.count.formatted()))
                        .font(DS.Typeface.technical).foregroundStyle(.muted)
                    Spacer()
                    Button("Reset to \(String(format: "%.2f", Grouper.defaultThreshold))") {
                        cleanup.threshold = Grouper.defaultThreshold
                    }
                    .buttonStyle(.quiet)
                    .disabled(cleanup.threshold == Grouper.defaultThreshold)
                }
                Text("Photos taken within a minute of each other join a group when they look closer than this.")
                    .font(DS.Typeface.body).foregroundStyle(.muted).fixedSize(horizontal: false, vertical: true)
            }

            section("Cache") {
                Text("What Photos Organizer knows about your library: sizes, dates and analysis. Your photos and the staging tray are not touched.")
                    .font(DS.Typeface.body).foregroundStyle(.muted).fixedSize(horizontal: false, vertical: true)
                Button(pipeline.isRebuilding ? "Rebuilding…" : "Rebuild Cache…") { confirmRebuild = true }
                    .buttonStyle(.quiet)
                    .disabled(pipeline.isRebuilding)
                    .confirmationDialog("Rebuild the cache?", isPresented: $confirmRebuild) {
                        Button("Rebuild") { Task { await pipeline.rebuild() } }
                    } message: {
                        Text("Every photo is scanned and analyzed again. On a large library this takes a few minutes.")
                    }
            }
        }
        .padding(DS.Space.xl)
        .frame(width: 440)
        .background(.paper)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Eyebrow(title)
            content()
        }
    }
}
