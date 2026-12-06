import Observation

/// Keeps the index and the analysis up to date, whether or not a window is open.
/// Every library change restarts it; each stage resumes from what it last saved.
@Observable
final class Pipeline {
    private(set) var isPaused = false
    private(set) var isRebuilding = false
    private var task: Task<Void, Never>?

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
        library.onChange = { [weak self] in if self?.isRebuilding == false { self?.run() } }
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

    private func run() {
        guard library.access.canRead, !isPaused else { return }
        task?.cancel()
        task = Task { [index, cleanup] in
            await index.sync()
            await cleanup.refresh()
        }
    }
}
