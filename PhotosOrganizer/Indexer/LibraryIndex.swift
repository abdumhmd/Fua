import Observation
import SwiftData

/// The UI's view of the Indexer: the latest summary and scan progress.
@Observable
final class LibraryIndex {
    private(set) var summary: StorageSummary?
    private(set) var progress: Indexer.Progress?
    private(set) var error: String?

    private let indexer: Indexer
    private var running = false
    private var syncAgain = false

    init(container: ModelContainer) {
        indexer = Indexer(modelContainer: container)
    }

    /// Safe to call often: a call during a sync queues one more pass.
    func sync() {
        guard !running else { syncAgain = true; return }
        running = true
        Task {
            if summary == nil { summary = try? await indexer.cachedSummary() }
            repeat {
                syncAgain = false
                do {
                    summary = try await indexer.sync { progress in
                        Task { @MainActor in self.progress = progress }
                    }
                    error = nil
                } catch {
                    self.error = error.localizedDescription
                }
            } while syncAgain
            running = false
        }
    }

    /// Progress of a scan still under way; nil when there is nothing to show.
    var activeProgress: Indexer.Progress? {
        guard let progress, progress.done < progress.total else { return nil }
        return progress
    }
}
