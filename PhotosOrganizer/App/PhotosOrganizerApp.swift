import SwiftUI

@main
struct PhotosOrganizerApp: App {
    @State private var library = LibraryService()
    @State private var index = LibraryIndex(container: Store.makeContainer())

    /// Unit tests run inside the app; keep them from indexing the real library.
    private static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var body: some Scene {
        WindowGroup("Photos Organizer") {
            if !Self.isTesting {
                RootView().environment(library).environment(index)
            }
        }
        .windowStyle(.hiddenTitleBar)
        .commands { AppCommands() }

        Window("Acknowledgements", id: "acknowledgements") {
            AcknowledgementsView()
        }
        .windowResizability(.contentSize)

        #if DEBUG
        Window("Style Guide", id: "style-guide") {
            StyleGuide().frame(minWidth: 720, minHeight: 640)
        }
        #endif
    }
}

private struct AppCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Acknowledgements…") { openWindow(id: "acknowledgements") }
            #if DEBUG
            Button("Style Guide") { openWindow(id: "style-guide") }
            #endif
        }
    }
}

struct RootView: View {
    @Environment(LibraryService.self) private var library

    var body: some View {
        Group {
            if library.access.canRead {
                DashboardView()
            } else {
                AccessView()
            }
        }
        .frame(minWidth: 720, minHeight: 480)
        .background(.paper)
        // Access can change in System Settings while the app is in the background.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            library.refresh()
        }
    }
}
