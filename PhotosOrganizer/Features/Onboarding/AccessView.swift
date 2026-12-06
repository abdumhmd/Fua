import SwiftUI

extension URL {
    static let photosPrivacySettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Photos")!
}

/// Shown until the app can read the library: not yet asked, denied, or restricted.
struct AccessView: View {
    @Environment(LibraryService.self) private var library
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: DS.Space.xxl) {
            PhotoStack().frame(width: 320)

            VStack(alignment: .leading, spacing: DS.Space.l) {
                Eyebrow("Photos access")
                Text(title).font(DS.Typeface.display).foregroundStyle(.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(message).font(DS.Typeface.body).foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Everything stays on this Mac.").font(DS.Typeface.callout).foregroundStyle(.ink)

                switch library.access {
                case .notDetermined:
                    Button("Allow Access to Photos") { Task { await library.requestAccess() } }
                        .buttonStyle(.primary)
                case .denied:
                    Button("Open Privacy Settings") { openURL(.photosPrivacySettings) }
                        .buttonStyle(.primary)
                default:
                    EmptyView()
                }
            }
            .frame(maxWidth: 320, alignment: .leading)
        }
        .padding(DS.Space.xxxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var title: String {
        switch library.access {
        case .denied: "Access to Photos is off."
        case .restricted: "Access to Photos is restricted."
        default: "Tidy your library, one decision at a time."
        }
    }

    private var message: String {
        switch library.access {
        case .denied: "Turn on Photos Organizer in System Settings › Privacy & Security › Photos, then come back here."
        case .restricted: "A device management profile or Screen Time setting blocks access to Photos on this Mac."
        default: "Photos Organizer finds screenshots, duplicates and similar shots. Nothing in your library changes until you approve a batch."
        }
    }
}
