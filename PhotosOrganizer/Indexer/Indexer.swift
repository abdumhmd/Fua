import Foundation
import Photos
import SwiftData

/// How far a long job has got.
nonisolated struct WorkProgress: Sendable, Equatable {
    var done: Int
    var total: Int
    var isActive: Bool { done < total }
}

/// Keeps the AssetRecord cache in step with the library. Reads only; never changes the library.
@ModelActor
actor Indexer {
    nonisolated static let batchSize = 200

    /// What the cache holds now, or nil until a first full scan has finished.
    /// Deletes everything cached about the library. Staged actions stay: they name real assets.
    func reset() throws {
        try modelContext.delete(model: AssetFeatures.self)
        try modelContext.delete(model: AssetRecord.self)
        try modelContext.delete(model: ScanState.self)
        try modelContext.save()
    }

    func cachedSummary() throws -> StorageSummary? {
        try state().changeToken == nil ? nil : summary()
    }

    /// Brings the cache up to date: from the change history when it can, by a full scan when it must.
    /// A full scan saves after every batch, so one cut short by a quit resumes where it stopped.
    func sync(progress: @Sendable (WorkProgress) -> Void) async throws -> StorageSummary {
        let state = try state()
        if let data = state.changeToken, let token = Self.decode(data) {
            do {
                try await applyChanges(since: token, state: state)
                return try summary()
            } catch let error as PHPhotosError where error.code == .persistentChangeTokenExpired
                        || error.code == .persistentChangeDetailsUnavailable {
                state.changeToken = nil // history no longer reaches back far enough: rescan
            }
        }
        try await fullScan(state: state, progress: progress)
        return try summary()
    }

    // MARK: Scans

    private func fullScan(state: ScanState, progress: (WorkProgress) -> Void) async throws {
        if state.scanStartToken == nil {
            state.scanStartToken = try Self.encode(PHPhotoLibrary.shared().currentChangeToken)
            try modelContext.save()
        }

        let fetch = PHAsset.fetchAssets(with: Self.fetchOptions)
        let cached = try cachedIdentifiers()
        var seen = Set<String>(minimumCapacity: fetch.count)
        var pending: [PHAsset] = []
        fetch.enumerateObjects { asset, _, _ in
            seen.insert(asset.localIdentifier)
            if !cached.contains(asset.localIdentifier) { pending.append(asset) }
        }
        try deleteRecords(cached.subtracting(seen))

        var done = fetch.count - pending.count
        progress(WorkProgress(done: done, total: fetch.count))
        for batch in LibraryService.batches(pending, size: Self.batchSize) {
            try Task.checkCancellation()
            try await upsert(batch)
            done += batch.count
            progress(WorkProgress(done: done, total: fetch.count))
        }

        let start = state.scanStartToken!
        state.changeToken = start
        state.scanStartToken = nil
        state.lastFullScan = .now
        try modelContext.save()
        // Catch up with anything that changed while the scan ran.
        if let token = Self.decode(start) { try await applyChanges(since: token, state: state) }
    }

    private func applyChanges(since token: PHPersistentChangeToken, state: ScanState) async throws {
        let library = PHPhotoLibrary.shared()
        let current = library.currentChangeToken
        var upserts = Set<String>()
        var deletes = Set<String>()
        for change in try library.fetchPersistentChanges(since: token) {
            let details = try change.changeDetails(for: .asset)
            upserts.subtract(details.deletedLocalIdentifiers)
            deletes.formUnion(details.deletedLocalIdentifiers)
            upserts.formUnion(details.insertedLocalIdentifiers)
            upserts.formUnion(details.updatedLocalIdentifiers)
        }
        try deleteRecords(deletes.subtracting(upserts))

        if !upserts.isEmpty {
            let fetch = PHAsset.fetchAssets(withLocalIdentifiers: Array(upserts), options: Self.fetchOptions)
            var assets: [PHAsset] = []
            fetch.enumerateObjects { asset, _, _ in assets.append(asset) }
            // An identifier that no longer fetches is gone from what we index.
            try deleteRecords(upserts.subtracting(assets.map(\.localIdentifier)))
            for batch in LibraryService.batches(assets, size: Self.batchSize) {
                try await upsert(batch)
            }
        }
        state.changeToken = try Self.encode(current)
        try modelContext.save()
    }

    // MARK: Store

    /// Inserting a record whose localIdentifier exists replaces it (unique attribute).
    private func upsert(_ assets: [PHAsset]) async throws {
        for snapshot in await Self.snapshots(assets) {
            modelContext.insert(AssetRecord(snapshot))
        }
        try modelContext.save()
    }

    private func deleteRecords(_ ids: Set<String>) throws {
        guard !ids.isEmpty else { return }
        let list = Array(ids)
        try modelContext.delete(model: AssetRecord.self, where: #Predicate { list.contains($0.localIdentifier) })
        try modelContext.delete(model: AssetFeatures.self, where: #Predicate { list.contains($0.localIdentifier) })
        try modelContext.delete(model: StagedAction.self, where: #Predicate { list.contains($0.assetID) })
        try modelContext.save()
    }

    private func cachedIdentifiers() throws -> Set<String> {
        var descriptor = FetchDescriptor<AssetRecord>()
        descriptor.propertiesToFetch = [\.localIdentifier]
        return Set(try modelContext.fetch(descriptor).map(\.localIdentifier))
    }

    private func summary() throws -> StorageSummary {
        var descriptor = FetchDescriptor<AssetRecord>()
        descriptor.propertiesToFetch = [\.creationDate, \.mediaType, \.mediaSubtypes, \.burstIdentifier, \.fileSizeBytes]
        return StorageSummary(try modelContext.fetch(descriptor).map {
            ($0.creationDate,
             AssetKind(mediaType: $0.mediaType, subtypes: $0.mediaSubtypes, burstIdentifier: $0.burstIdentifier),
             $0.fileSizeBytes)
        })
    }

    private func state() throws -> ScanState {
        if let state = try modelContext.fetch(FetchDescriptor<ScanState>()).first { return state }
        let state = ScanState()
        modelContext.insert(state)
        return state
    }

    // MARK: Reading assets

    nonisolated static var fetchOptions: PHFetchOptions {
        let options = PHFetchOptions()
        options.includeHiddenAssets = true    // hidden photos still take space; they are never suggested
        options.includeAllBurstAssets = true  // every frame of a burst, not only its pick
        return options
    }

    /// Performance cores, so a scan leaves the efficiency cores to the rest of the Mac.
    nonisolated static let workerCount: Int = {
        var cores: Int32 = 0
        var size = MemoryLayout<Int32>.size
        let ok = sysctlbyname("hw.perflevel0.physicalcpu", &cores, &size, nil, 0) == 0 && cores > 0
        return ok ? Int(cores) : ProcessInfo.processInfo.activeProcessorCount
    }()

    /// PHAsset is immutable and safe to read from any thread, but not marked Sendable.
    private struct UncheckedAsset: @unchecked Sendable { let asset: PHAsset }

    nonisolated private static func snapshots(_ assets: [PHAsset]) async -> [AssetSnapshot] {
        var queue = assets.map(UncheckedAsset.init).makeIterator()
        return await withTaskGroup(of: AssetSnapshot.self) { group in
            for _ in 0..<workerCount {
                guard let next = queue.next() else { break }
                group.addTask { snapshot(next.asset) }
            }
            var results: [AssetSnapshot] = []
            results.reserveCapacity(assets.count)
            while let result = await group.next() {
                results.append(result)
                if let next = queue.next() { group.addTask { snapshot(next.asset) } }
            }
            return results
        }
    }

    nonisolated static func snapshot(_ asset: PHAsset) -> AssetSnapshot {
        AssetSnapshot(
            localIdentifier: asset.localIdentifier,
            creationDate: asset.creationDate,
            mediaType: asset.mediaType.rawValue,
            mediaSubtypes: asset.mediaSubtypes.rawValue,
            burstIdentifier: asset.burstIdentifier,
            pixelWidth: asset.pixelWidth,
            pixelHeight: asset.pixelHeight,
            fileSizeBytes: fileSize(of: asset),
            isFavorite: asset.isFavorite,
            isHidden: asset.isHidden,
            latitude: asset.location?.coordinate.latitude,
            longitude: asset.location?.coordinate.longitude)
    }

    /// Sum of every resource: original, Live Photo video, edited render.
    nonisolated private static func fileSize(of asset: PHAsset) -> Int64 {
        // shortcut: PhotoKit has no public API for a resource's size; "fileSize" is the undocumented
        // property everyone reads. Checked with responds(to:) so a removal reads 0 instead of crashing.
        let key = "fileSize"
        return PHAssetResource.assetResources(for: asset).reduce(0) { sum, resource in
            guard resource.responds(to: Selector((key))) else { return sum }
            return sum + ((resource.value(forKey: key) as? NSNumber)?.int64Value ?? 0)
        }
    }

    nonisolated static func encode(_ token: PHPersistentChangeToken) throws -> Data {
        try NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true)
    }

    nonisolated static func decode(_ data: Data) -> PHPersistentChangeToken? {
        try? NSKeyedUnarchiver.unarchivedObject(ofClass: PHPersistentChangeToken.self, from: data)
    }
}
