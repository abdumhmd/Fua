import Observation
import Photos
import SwiftData

/// Junk suggestions, the staging tray, and the one path that applies it.
@Observable
final class Cleanup {
    private(set) var junk: [JunkItem] = []
    private(set) var staged: [StagedAction] = []
    private(set) var stagedIDs = Set<String>()
    private(set) var analysis: WorkProgress?
    private(set) var isApplying = false
    private(set) var message: String?
    private(set) var error: String?

    private let analyzer: Analyzer
    private let context: ModelContext

    init(container: ModelContainer) {
        analyzer = Analyzer(modelContainer: container)
        context = container.mainContext
        loadStaged()
    }

    /// Run after each index sync: shows what is known now, analyzes what is new, then shows the result.
    func refresh() async {
        loadStaged()
        do {
            junk = try await analyzer.junk()
            try await analyzer.analyze { progress in
                Task { @MainActor in self.analysis = progress }
            }
            junk = try await analyzer.junk()
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }

    var stagedBytes: Int64 { staged.reduce(0) { $0 + $1.bytes } }

    func isStaged(_ id: String) -> Bool { stagedIDs.contains(id) }

    func toggle(_ item: JunkItem) {
        isStaged(item.id) ? unstage([item.id]) : stage([item])
    }

    func stage(_ items: [JunkItem]) {
        for item in items where !isStaged(item.id) {
            context.insert(StagedAction(assetID: item.id, reason: item.reasonText, bytes: item.bytes))
        }
        save()
    }

    func unstage(_ ids: [String]) {
        try? context.delete(model: StagedAction.self, where: #Predicate { ids.contains($0.assetID) })
        save()
    }

    /// Moves every staged asset to Recently Deleted, in batches of at most 500; macOS asks to confirm each.
    /// A batch that fails stops the rest and keeps them staged. Batches already done leave the tray
    /// when the library change arrives.
    func apply(with library: LibraryService) async {
        let ids = staged.map(\.assetID)
        guard !ids.isEmpty, !isApplying else { return }
        isApplying = true
        message = nil
        defer { isApplying = false }
        do {
            try await library.delete(localIdentifiers: ids)
            unstage(ids)
            message = "Moved \(ids.count == 1 ? "1 item" : "\(ids.count.formatted()) items") to Recently Deleted. Photos keeps them for 30 days."
        } catch LibraryService.ApplyError.testLibraryNotConfirmed {
            message = "Blocked in this debug build: tick “This is a test library” first."
        } catch let error as PHPhotosError where error.code == .userCancelled {
            message = "Cancelled. Nothing else was deleted."
        } catch {
            message = error.localizedDescription
        }
    }

    private func save() {
        do { try context.save() } catch { self.error = error.localizedDescription }
        loadStaged()
    }

    private func loadStaged() {
        staged = (try? context.fetch(FetchDescriptor<StagedAction>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        stagedIDs = Set(staged.map(\.assetID))
    }
}
