import SwiftUI

/// Everything staged, and the single Apply. The only place the accent fills a control.
struct TrayView: View {
    @Environment(Cleanup.self) private var cleanup
    @Environment(LibraryService.self) private var library

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Eyebrow("Staging tray")

            if cleanup.staged.isEmpty {
                Spacer(minLength: 0)
                TrayFigure().frame(maxWidth: 240).frame(maxWidth: .infinity)
                Text("Nothing staged").font(DS.Typeface.title).foregroundStyle(.ink)
                Text("Click a photo in Junk, Duplicates or Similar shots to stage it. Your library changes only when you apply the tray.")
                    .font(DS.Typeface.body).foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            } else {
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    let n = cleanup.staged.count
                    Text("Remove \(n == 1 ? "1 item" : "\(n.formatted()) items")").font(DS.Typeface.title).foregroundStyle(.ink)
                    Text(bytes(cleanup.stagedBytes)).font(DS.Typeface.technical).foregroundStyle(.muted)
                }

                List {
                    ForEach(cleanup.staged) { action in
                        HStack(spacing: DS.Space.m) {
                            AssetThumbnail(id: action.assetID)
                                .frame(width: 40, height: 40)
                                .clipShape(.rect(cornerRadius: DS.Radius.s))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(action.reason).font(DS.Typeface.label).foregroundStyle(.ink).lineLimit(1)
                                Text(bytes(action.bytes)).font(DS.Typeface.technical).foregroundStyle(.muted)
                            }
                            Spacer(minLength: 0)
                            Button { cleanup.unstage([action.assetID]) } label: {
                                Image(systemName: "xmark").foregroundStyle(.muted)
                            }
                            .buttonStyle(.borderless)
                            .help("Unstage")
                            .accessibilityLabel("Unstage")
                        }
                        .listRowSeparatorTint(.hairline)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)

                Button(cleanup.isApplying ? "Moving…" : "Move to Recently Deleted") {
                    Task { await cleanup.apply(with: library) }
                }
                .buttonStyle(.primary)
                .disabled(cleanup.isApplying)

                Text("Photos asks you to confirm each batch of up to 500, and keeps deleted items for 30 days.")
                    .font(DS.Typeface.technical).foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let message = cleanup.message {
                Text(message).font(DS.Typeface.body).foregroundStyle(.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            #if DEBUG
            DebugGate()
            #endif
        }
        .padding(DS.Space.l)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.paper)
    }
}

#if DEBUG
private struct DebugGate: View {
    @Environment(LibraryService.self) private var library

    var body: some View {
        @Bindable var library = library
        VStack(alignment: .leading, spacing: DS.Space.s) {
            Eyebrow("Debug")
            Toggle("This is a test library. Allow deletes.", isOn: $library.debugTestLibraryConfirmed)
                .toggleStyle(.checkbox)
                .font(DS.Typeface.label).foregroundStyle(.ink)
            Text("Off at every launch. Open Photos with Option held to switch to a test library first.")
                .font(DS.Typeface.technical).foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .hairlineCard(padding: DS.Space.m)
    }
}
#endif
