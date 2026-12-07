import Observation

/// Keeps the index and the analysis up to date, whether or not a window is open.
/// A library change during a run queues one more run instead of cancelling this one: iCloud sync sends
/// changes every few seconds, and restarting on each threw away work. Each stage resumes from what it saved.
@Observable
final class Pipeline {
    private(set) var isPaused = false
    private(set) var isRebuilding = false
    private var task: Task<Void, Never>?
    private var changedSinceStart = false

    private let library: LibraryService
    private let index: LibraryIndex
    private let cleanup: Cleanup

    init(library: LibraryService, index: LibraryIndex, cleanup: Cleanup) {
        self.library = library
        self.index = index
        self.cleanup = cleanup
    }

    /// Call once at launch. Access granted later, and every library change, run it again.
    func start() {
        // A change during a rebuild waits: the rebuild runs once the reset is done.
        library.onChange = { [weak self] in self?.changed() }
        library.refresh()
        run()
    }

    func pause() {
        isPaused = true
        task?.cancel()
        task = nil
    }

    func resume() {
        isPaused = false
        run()
    }

    /// Throws away the cache (never the library or the tray) and scans again from scratch.
    func rebuild() async {
        guard !isRebuilding else { return }
        isRebuilding = true
        defer { isRebuilding = false }
        let running = task
        running?.cancel()
        await running?.value
        await index.reset()
        isPaused = false
        run()
    }

    private func changed() {
        guard !isRebuilding else { return }
        if task == nil { run() } else { changedSinceStart = true }
    }

    private func run() {
        guard library.access.canRead, !isPaused else { return }
        task?.cancel()
        changedSinceStart = false
        task = Task { [index, cleanup] in
            await index.sync()
            await cleanup.refresh()
            guard !Task.isCancelled else { return } // pause or rebuild took over
            if changedSinceStart {
                // Let a burst of changes settle; more that arrive meanwhile join this run.
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { run() }
            } else {
                task = nil
            }
        }
    }
}
