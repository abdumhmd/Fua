import SwiftUI

/// Milestone 1's home: the library count. The storage dashboard replaces it in Milestone 2.
struct LibraryOverview: View {
    @Environment(LibraryService.self) private var library
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.xl) {
            VStack(alignment: .leading, spacing: DS.Space.s) {
                Eyebrow(library.access == .limited ? "Library · limited access" : "Library")
                Text(countText).font(DS.Typeface.display).foregroundStyle(.ink)
            }

            if library.access == .limited {
                HStack(spacing: DS.Space.l) {
                    Text("Photos Organizer sees only part of your library. Allow full access to find everything.")
                        .font(DS.Typeface.body).foregroundStyle(.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open Privacy Settings") { openURL(.photosPrivacySettings) }.buttonStyle(.quiet)
                }
                .frame(maxWidth: 560, alignment: .leading)
                .hairlineCard()
            }

            #if DEBUG
            DebugGate()
            #endif

            Spacer()
        }
        .padding(DS.Space.xxxl)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var countText: String {
        guard let count = library.assetCount else { return "Counting…" }
        return count == 1 ? "1 item" : "\(count.formatted()) items"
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
