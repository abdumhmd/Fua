import Observation
import SwiftData

/// The UI's view of the Indexer: the latest summary and scan progress.
@Observable
final class LibraryIndex {
    private(set) var summary: StorageSummary?
    private(set) var progress: WorkProgress?
    private(set) var error: String?

    private let indexer: Indexer

    init(container: ModelContainer) {
        indexer = Indexer(modelContainer: container)
    }

    /// Run from `task(id:)`: a library change cancels a sync under way and starts a fresh one,
    /// which picks up where the cancelled one saved.
    func sync() async {
        if summary == nil { summary = try? await indexer.cachedSummary() }
        do {
            summary = try await indexer.sync { progress in
                Task { @MainActor in self.progress = progress }
            }
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }

    func reset() async {
        do {
            try await indexer.reset()
            summary = nil
            progress = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Progress of a scan still under way; nil when there is nothing to show.
    var activeProgress: WorkProgress? {
        progress?.isActive == true ? progress : nil
    }
}
