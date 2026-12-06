import Foundation
import Photos
import SwiftData
import Vision

/// Measures each image's thumbnail once and caches the result. Reads only; never changes the library.
@ModelActor
actor Analyzer {
    /// Bump to measure every image again (say, when Vision changes or a feature is added).
    nonisolated static let version = 1

    /// Analyzes every image whose features are missing or from an older version.
    /// Saves after every batch of 200, so a quit loses at most one batch.
    func analyze(progress: @Sendable (WorkProgress) -> Void) async throws {
        let imageType = PHAssetMediaType.image.rawValue
        var records = FetchDescriptor<AssetRecord>(predicate: #Predicate { $0.mediaType == imageType })
        records.propertiesToFetch = [\.localIdentifier]
        let images = try modelContext.fetch(records).map(\.localIdentifier)

        let version = Self.version
        var current = FetchDescriptor<AssetFeatures>(predicate: #Predicate { $0.analyzerVersion == version })
        current.propertiesToFetch = [\.localIdentifier]
        let done = Set(try modelContext.fetch(current).map(\.localIdentifier))

        let pending = images.filter { !done.contains($0) }
        var count = images.count - pending.count
        progress(WorkProgress(done: count, total: images.count))
        for batch in LibraryService.batches(pending, size: Indexer.batchSize) {
            try Task.checkCancellation()
            for result in await Self.measure(batch) {
                modelContext.insert(AssetFeatures(localIdentifier: result.id, analyzerVersion: version,
                                                  aestheticsScore: result.aesthetics, isUtility: result.isUtility,
                                                  sharpness: result.sharpness))
            }
            try modelContext.save()
            count += batch.count
            progress(WorkProgress(done: count, total: images.count))
        }
    }

    /// Junk suggestions from the cache. Favorites, hidden photos and photos in a user album never appear.
    func junk() throws -> [JunkItem] {
        let imageType = PHAssetMediaType.image.rawValue
        let records = try modelContext.fetch(FetchDescriptor<AssetRecord>(predicate: #Predicate { $0.mediaType == imageType }))
        let features = Dictionary(try modelContext.fetch(FetchDescriptor<AssetFeatures>()).map { ($0.localIdentifier, $0) },
                                  uniquingKeysWith: { a, _ in a })
        let inAlbums = Self.assetsInUserAlbums()

        return JunkRules.find(records.map { r in
            let f = features[r.localIdentifier]
            return JunkRules.Candidate(
                id: r.localIdentifier,
                isScreenshot: PHAssetMediaSubtype(rawValue: r.mediaSubtypes).contains(.photoScreenshot),
                isFavorite: r.isFavorite,
                isHidden: r.isHidden,
                inUserAlbum: inAlbums.contains(r.localIdentifier),
                isUtility: f?.isUtility ?? false,
                aesthetics: f?.aestheticsScore,
                sharpness: f?.sharpness,
                bytes: r.fileSizeBytes,
                creationDate: r.creationDate)
        })
    }

    // MARK: Measuring

    private struct Measurement: Sendable {
        let id: String
        var aesthetics: Float?
        var isUtility = false
        var sharpness: Double?
    }

    /// PHAsset is immutable and safe to read from any thread, but not marked Sendable.
    private struct UncheckedAsset: @unchecked Sendable { let asset: PHAsset }

    nonisolated private static func measure(_ ids: [String]) async -> [Measurement] {
        var assets: [UncheckedAsset] = []
        PHAsset.fetchAssets(withLocalIdentifiers: ids, options: Indexer.fetchOptions)
            .enumerateObjects { asset, _, _ in assets.append(UncheckedAsset(asset: asset)) }
        let manager = PHCachingImageManager()
        manager.startCachingImages(for: assets.map(\.asset), targetSize: CGSize(width: Thumbnails.side, height: Thumbnails.side),
                                   contentMode: .aspectFit, options: Thumbnails.options)
        defer { manager.stopCachingImagesForAllAssets() }
        let shared = UncheckedManager(manager: manager)

        var queue = assets.makeIterator()
        var results: [Measurement] = []
        await withTaskGroup(of: Measurement.self) { group in
            for _ in 0..<Indexer.workerCount {
                guard let next = queue.next() else { break }
                group.addTask { await measure(next.asset, shared.manager) }
            }
            while let result = await group.next() {
                results.append(result)
                if let next = queue.next() { group.addTask { await measure(next.asset, shared.manager) } }
            }
        }
        // An identifier that no longer fetches is gone; record it as measured with nothing, so it is not retried.
        let measured = Set(results.map(\.id))
        return results + ids.filter { !measured.contains($0) }.map { Measurement(id: $0) }
    }

    /// PHImageManager is safe to call from any thread, but not marked Sendable.
    private struct UncheckedManager: @unchecked Sendable { let manager: PHCachingImageManager }

    nonisolated private static func measure(_ asset: PHAsset, _ manager: PHImageManager) async -> Measurement {
        var m = Measurement(id: asset.localIdentifier)
        // shortcut: an image whose thumbnail is only in iCloud is measured as nothing and not retried;
        // a later pass with network access (opt-in, M5) should revisit those.
        guard let image = await Thumbnails.cgImage(for: asset, manager: manager) else { return m }
        if let scores = try? await CalculateImageAestheticsScoresRequest().perform(on: image, orientation: nil) {
            m.aesthetics = scores.overallScore
            m.isUtility = scores.isUtility
        }
        m.sharpness = Sharpness.of(image)
        return m
    }

    /// Every asset in a user-made album. Computed fresh, because album edits do not change the assets.
    nonisolated static func assetsInUserAlbums() -> Set<String> {
        var ids = Set<String>()
        let albums = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil)
        albums.enumerateObjects { album, _, _ in
            PHAsset.fetchAssets(in: album, options: nil).enumerateObjects { asset, _, _ in ids.insert(asset.localIdentifier) }
        }
        return ids
    }
}
