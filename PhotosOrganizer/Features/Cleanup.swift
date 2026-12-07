import Observation
import Photos
import SwiftData

/// Junk suggestions, the staging tray, and the one path that applies it.
@Observable
final class Cleanup {
    private(set) var junk: [JunkItem] = []
    private(set) var duplicates: [Grouper.Cluster] = []
    private(set) var similar: [Grouper.Cluster] = []
    /// How close two feature prints must be to count as the same moment. Kept across launches.
    var threshold = UserDefaults.standard.object(forKey: Grouper.thresholdKey) as? Double ?? Grouper.defaultThreshold {
        didSet {
            UserDefaults.standard.set(threshold, forKey: Grouper.thresholdKey)
            regroup()
        }
    }
    private var regrouping: Task<Void, Never>?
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
            show(try await analyzer.suggestions(threshold: threshold))
            let measured = try await analyzer.analyze { progress in
                Task { @MainActor in self.analysis = progress }
            }
            if measured > 0 { show(try await analyzer.suggestions(threshold: threshold)) }
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func show(_ suggestions: Analyzer.Suggestions) {
        junk = suggestions.junk
        duplicates = suggestions.duplicates
        similar = suggestions.similar
    }

    /// The latest move of the slider wins; earlier regroups are dropped.
    private func regroup() {
        regrouping?.cancel()
        let threshold = threshold
        regrouping = Task {
            let groups = await analyzer.similar(threshold: threshold)
            if !Task.isCancelled { similar = groups }
        }
    }

    func runs() async -> [Grouper.Run] { await analyzer.runs() }

    var stagedBytes: Int64 { staged.reduce(0) { $0 + $1.bytes } }

    func isStaged(_ id: String) -> Bool { stagedIDs.contains(id) }

    typealias Entry = (id: String, reason: String, bytes: Int64)

    func toggle(_ entry: Entry) {
        isStaged(entry.id) ? unstage([entry.id]) : stage([entry])
    }

    func stage(_ entries: [Entry]) {
        message = nil
        for entry in entries where !isStaged(entry.id) {
            context.insert(StagedAction(assetID: entry.id, reason: entry.reason, bytes: entry.bytes))
        }
        save()
    }

    func unstage(_ ids: [String]) {
        message = nil
        try? context.delete(model: StagedAction.self, where: #Predicate { ids.contains($0.assetID) })
        save()
    }

    /// Moves every staged asset to Recently Deleted, in batches of at most 500; macOS asks to confirm each.
    /// A photo that has become a favorite, hidden or part of an album since it was staged is skipped and
    /// stays staged. A batch that fails stops the rest and keeps them staged. Batches already done leave
    /// the tray when the library change arrives.
    func apply(with library: LibraryService) async {
        let all = staged.map(\.assetID)
        guard !all.isEmpty, !isApplying else { return }
        isApplying = true
        message = nil
        defer { isApplying = false }
        let kept = Self.protected(all)
        let ids = all.filter { !kept.contains($0) }
        let skipped = kept.isEmpty ? "" : " Skipped \(Self.items(kept.count)) now a favorite, hidden or in an album; they stay in the tray."
        guard !ids.isEmpty else {
            message = "Nothing moved." + skipped
            return
        }
        do {
            try await library.delete(localIdentifiers: ids)
            unstage(ids)
            forget(Set(ids))
            message = "Moved \(Self.items(ids.count)) to Recently Deleted. Photos keeps them for 30 days." + skipped
        } catch LibraryService.ApplyError.testLibraryNotConfirmed {
            message = "Blocked in this debug build: tick “This is a test library” first."
        } catch let error as PHPhotosError where error.code == .userCancelled {
            message = "Cancelled. Nothing else was deleted."
        } catch {
            message = error.localizedDescription
        }
    }

    /// Which of these are protected right now, read from the library rather than the cache.
    private static func protected(_ ids: [String]) -> Set<String> {
        let inAlbums = Analyzer.assetsInUserAlbums()
        var found = Set<String>()
        PHAsset.fetchAssets(withLocalIdentifiers: ids, options: Indexer.fetchOptions).enumerateObjects { asset, _, _ in
            if asset.isFavorite || asset.isHidden || inAlbums.contains(asset.localIdentifier) { found.insert(asset.localIdentifier) }
        }
        return found
    }

    /// Drops deleted photos from what is shown now; the next refresh, after any work under way, rebuilds it all.
    private func forget(_ ids: Set<String>) {
        junk.removeAll { ids.contains($0.id) }
        duplicates = Self.without(ids, duplicates)
        similar = Self.without(ids, similar)
    }

    nonisolated static func without(_ ids: Set<String>, _ clusters: [Grouper.Cluster]) -> [Grouper.Cluster] {
        clusters.compactMap { c in
            let members = c.members.filter { !ids.contains($0.id) }
            return members.count > 1 ? Grouper.Cluster(id: c.id, kind: c.kind, members: members) : nil
        }
    }

    private static func items(_ n: Int) -> String { n == 1 ? "1 item" : "\(n.formatted()) items" }

    private func save() {
        do { try context.save() } catch { self.error = error.localizedDescription }
        loadStaged()
    }

    private func loadStaged() {
        staged = (try? context.fetch(FetchDescriptor<StagedAction>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        stagedIDs = Set(staged.map(\.assetID))
    }
}
