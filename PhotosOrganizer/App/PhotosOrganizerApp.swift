import SwiftUI

@main
struct PhotosOrganizerApp: App {
    @State private var library = LibraryService()
    @State private var index: LibraryIndex
    @State private var cleanup: Cleanup

    init() {
        let container = Store.makeContainer()
        _index = State(initialValue: LibraryIndex(container: container))
        _cleanup = State(initialValue: Cleanup(container: container))
    }

    /// Unit tests run inside the app; keep them from indexing the real library.
    private static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var body: some Scene {
        WindowGroup("Photos Organizer") {
            if !Self.isTesting {
                RootView().environment(library).environment(index).environment(cleanup)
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
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.light

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Acknowledgements…") { openWindow(id: "acknowledgements") }
            #if DEBUG
            Button("Style Guide") { openWindow(id: "style-guide") }
            #endif
        }
        CommandGroup(before: .toolbar) {
            Picker("Appearance", selection: $appearance) {
                ForEach(Appearance.allCases) { Text($0.title).tag($0) }
            }
            Divider()
        }
    }
}

struct RootView: View {
    @Environment(LibraryService.self) private var library
    @Environment(LibraryIndex.self) private var index
    @Environment(Cleanup.self) private var cleanup
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.light

    var body: some View {
        Group {
            if library.access.canRead {
                MainView()
                    // Every library change restarts the pipeline; each stage resumes from what it saved.
                    .task(id: library.changeCount) {
                        await index.sync()
                        await cleanup.refresh()
                    }
            } else {
                AccessView()
            }
        }
        .frame(minWidth: 960, minHeight: 600)
        .background(.paper)
        .onChange(of: appearance, initial: true) { appearance.apply() }
        // Access can change in System Settings while the app is in the background.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            library.refresh()
        }
    }
}
