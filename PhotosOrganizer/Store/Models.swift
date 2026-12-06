import Foundation
import SwiftData

/// Plain values read from one PHAsset. Sendable, so the Indexer can build them in parallel.
nonisolated struct AssetSnapshot: Sendable, Equatable {
    var localIdentifier: String
    var creationDate: Date?
    var mediaType: Int          // PHAssetMediaType raw value
    var mediaSubtypes: UInt     // PHAssetMediaSubtype raw value
    var burstIdentifier: String?
    var pixelWidth: Int
    var pixelHeight: Int
    var fileSizeBytes: Int64
    var isFavorite: Bool
    var isHidden: Bool
    var latitude: Double?
    var longitude: Double?
}

/// One per asset, keyed by localIdentifier. A cache: safe to delete and rebuild from the library.
@Model nonisolated final class AssetRecord {
    @Attribute(.unique) var localIdentifier: String
    var creationDate: Date?
    var mediaType: Int
    var mediaSubtypes: UInt
    var burstIdentifier: String?
    var pixelWidth: Int
    var pixelHeight: Int
    var fileSizeBytes: Int64
    var isFavorite: Bool
    var isHidden: Bool
    var latitude: Double?
    var longitude: Double?

    init(_ s: AssetSnapshot) {
        localIdentifier = s.localIdentifier
        creationDate = s.creationDate
        mediaType = s.mediaType
        mediaSubtypes = s.mediaSubtypes
        burstIdentifier = s.burstIdentifier
        pixelWidth = s.pixelWidth
        pixelHeight = s.pixelHeight
        fileSizeBytes = s.fileSizeBytes
        isFavorite = s.isFavorite
        isHidden = s.isHidden
        latitude = s.latitude
        longitude = s.longitude
    }
}

/// What the Analyzer measured on an image's thumbnail. Bump `Analyzer.version` to measure everything again.
@Model nonisolated final class AssetFeatures {
    @Attribute(.unique) var localIdentifier: String
    var analyzerVersion: Int
    /// Vision's overall aesthetics score, -1…1. Nil when no thumbnail was on this Mac.
    var aestheticsScore: Float?
    /// Vision's guess that this is a receipt, document, whiteboard or similar.
    var isUtility: Bool
    /// Variance of the Laplacian on the 256px grey thumbnail; low means blurry.
    var sharpness: Double?
    /// 64-bit difference hash of the thumbnail, as a bit pattern. Equal hashes: the same picture.
    var dHash: Int64?
    /// Vision's revision-2 feature print: raw Float32 values. Close prints: a similar picture.
    var featurePrint: Data?
    /// Capture quality of the best face, 0…1. Nil when Vision found no face.
    var faceQuality: Float?
    var analyzedAt: Date

    init(localIdentifier: String, analyzerVersion: Int, aestheticsScore: Float?, isUtility: Bool, sharpness: Double?,
         dHash: Int64? = nil, featurePrint: Data? = nil, faceQuality: Float? = nil) {
        self.localIdentifier = localIdentifier
        self.analyzerVersion = analyzerVersion
        self.aestheticsScore = aestheticsScore
        self.isUtility = isUtility
        self.sharpness = sharpness
        self.dHash = dHash
        self.featurePrint = featurePrint
        self.faceQuality = faceQuality
        analyzedAt = .now
    }
}

/// The staging tray. Nothing here touches the library until the user applies it.
@Model nonisolated final class StagedAction {
    @Attribute(.unique) var assetID: String
    var action: String  // "delete" for now
    var reason: String
    var bytes: Int64
    var createdAt: Date

    init(assetID: String, action: String = "delete", reason: String, bytes: Int64) {
        self.assetID = assetID
        self.action = action
        self.reason = reason
        self.bytes = bytes
        createdAt = .now
    }
}

/// A single row that drives incremental scans.
@Model nonisolated final class ScanState {
    /// Library state the cache matches, once a full scan has finished. Archived PHPersistentChangeToken.
    var changeToken: Data?
    /// Taken when a full scan starts and kept across quits, so a resumed scan catches up from there.
    var scanStartToken: Data?
    var lastFullScan: Date?

    init() {}
}

nonisolated enum Store {
    static let schema = Schema([AssetRecord.self, AssetFeatures.self, StagedAction.self, ScanState.self])

    /// The cache can always be rebuilt, so a store that fails to open (say, after a schema change) is deleted.
    static func makeContainer() -> ModelContainer {
        let config = ModelConfiguration(schema: schema)
        if let container = try? ModelContainer(for: schema, configurations: config) { return container }
        let url = config.url
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: url.path + suffix))
        }
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Cannot create the cache at \(url.path): \(error)")
        }
    }
}
