import SwiftUI

@main
struct PhotosOrganizerApp: App {
    @State private var library: LibraryService
    @State private var index: LibraryIndex
    @State private var cleanup: Cleanup
    @State private var pipeline: Pipeline

    init() {
        let container = Store.makeContainer()
        let library = LibraryService(), index = LibraryIndex(container: container), cleanup = Cleanup(container: container)
        let pipeline = Pipeline(library: library, index: index, cleanup: cleanup)
        _library = State(initialValue: library)
        _index = State(initialValue: index)
        _cleanup = State(initialValue: cleanup)
        _pipeline = State(initialValue: pipeline)
        if !Self.isTesting { pipeline.start() }
    }

    /// Unit tests run inside the app; keep them from indexing the real library.
    private static let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var body: some Scene {
        WindowGroup("Photos Organizer") {
            if !Self.isTesting {
                RootView().environment(library).environment(index).environment(cleanup).environment(pipeline)
            }
        }
        .windowStyle(.hiddenTitleBar)
        .commands { AppCommands() }

        Settings {
            SettingsView().environment(cleanup).environment(pipeline)
        }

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
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.light

    var body: some View {
        Group {
            if library.access.canRead {
                MainView()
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
