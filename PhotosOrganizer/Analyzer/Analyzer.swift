import Foundation
import Photos
import SwiftData
import Vision

/// Measures each image's thumbnail once and caches the result. Reads only; never changes the library.
@ModelActor
actor Analyzer {
    /// Bump to measure every image again (say, when Vision changes or a feature is added).
    nonisolated static let version = 2  // 2: dHash, feature print, face quality

    /// Built by `suggestions`, so moving the similarity threshold regroups without reading the store.
    private var photos: [Grouper.Photo] = []
    private var duplicates: [Grouper.Cluster] = []
    /// Photos whose thumbnail was not on this Mac are measured as nothing; they get one more try per launch.
    private var retriedMissing = false

    struct Suggestions: Sendable {
        var junk: [JunkItem]
        var duplicates: [Grouper.Cluster]
        var similar: [Grouper.Cluster]
    }

    /// Analyzes every image whose features are missing or from an older version.
    /// Saves after every batch of 200, so a quit loses at most one batch. Returns how many it measured.
    @discardableResult
    func analyze(progress: @Sendable (WorkProgress) -> Void) async throws -> Int {
        let imageType = PHAssetMediaType.image.rawValue
        var records = FetchDescriptor<AssetRecord>(predicate: #Predicate { $0.mediaType == imageType })
        records.propertiesToFetch = [\.localIdentifier]
        let images = try modelContext.fetch(records).map(\.localIdentifier)

        let version = Self.version
        let retry = !retriedMissing
        var current = FetchDescriptor<AssetFeatures>(predicate: #Predicate {
            $0.analyzerVersion == version && (!retry || $0.dHash != nil)
        })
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
                                                  sharpness: result.sharpness, dHash: result.dHash.map { Int64(bitPattern: $0) },
                                                  featurePrint: result.featurePrint, faceQuality: result.faceQuality))
            }
            try modelContext.save()
            count += batch.count
            progress(WorkProgress(done: count, total: images.count))
        }
        retriedMissing = true
        return pending.count
    }

    /// Junk, duplicates and similar shots from the cache.
    /// Favorites, hidden photos and photos in a user album are never suggested.
    func suggestions(threshold: Double) throws -> Suggestions {
        let imageType = PHAssetMediaType.image.rawValue
        let records = try modelContext.fetch(FetchDescriptor<AssetRecord>(predicate: #Predicate { $0.mediaType == imageType }))
        let features = Dictionary(try modelContext.fetch(FetchDescriptor<AssetFeatures>()).map { ($0.localIdentifier, $0) },
                                  uniquingKeysWith: { a, _ in a })
        let inAlbums = Self.assetsInUserAlbums()

        var candidates: [JunkRules.Candidate] = []
        var photos: [Grouper.Photo] = []
        for r in records {
            let f = features[r.localIdentifier]
            let candidate = JunkRules.Candidate(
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
            candidates.append(candidate)
            photos.append(Grouper.Photo(
                id: r.localIdentifier, date: r.creationDate, burstID: r.burstIdentifier,
                dHash: f?.dHash.map { UInt64(bitPattern: $0) },
                print: f?.featurePrint.map { $0.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) } },
                width: r.pixelWidth, height: r.pixelHeight, bytes: r.fileSizeBytes,
                isFavorite: r.isFavorite, isProtected: candidate.isProtected,
                aesthetics: f?.aestheticsScore, sharpness: f?.sharpness, faceQuality: f?.faceQuality))
        }
        self.photos = photos
        duplicates = Grouper.duplicates(photos)
        return Suggestions(junk: JunkRules.find(candidates), duplicates: duplicates, similar: similar(threshold: threshold))
    }

    /// Regroups the photos read by the last `suggestions`.
    func similar(threshold: Double) -> [Grouper.Cluster] {
        Grouper.similar(photos, threshold: threshold, excluding: duplicates)
    }

    func runs() -> [Grouper.Run] { Grouper.runs(photos) }

    // MARK: Measuring

    private struct Measurement: Sendable {
        let id: String
        var aesthetics: Float?
        var isUtility = false
        var sharpness: Double?
        var dHash: UInt64?
        var featurePrint: Data?
        var faceQuality: Float?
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
        // A thumbnail only in iCloud measures as nothing; `analyze` retries those once per launch.
        guard let image = await Thumbnails.cgImage(for: asset, manager: manager) else { return m }
        if let scores = try? await CalculateImageAestheticsScoresRequest().perform(on: image, orientation: nil) {
            m.aesthetics = scores.overallScore
            m.isUtility = scores.isUtility
        }
        m.sharpness = Sharpness.of(image)
        m.dHash = ImageHash.dHash(image)
        if let print = try? await GenerateImageFeaturePrintRequest().perform(on: image, orientation: nil),
           print.elementType == .float {
            m.featurePrint = print.data
        }
        if let faces = try? await DetectFaceCaptureQualityRequest().perform(on: image, orientation: nil) {
            m.faceQuality = faces.compactMap(\.captureQuality?.score).max()
        }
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
