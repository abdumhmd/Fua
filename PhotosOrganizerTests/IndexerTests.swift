import Foundation
import Photos
import SwiftData
import Testing
@testable import PhotosOrganizer

struct IndexerTests {
    private let image = PHAssetMediaType.image.rawValue
    private let video = PHAssetMediaType.video.rawValue

    @Test func kindPrecedence() {
        let live = PHAssetMediaSubtype.photoLive.rawValue
        let shot = PHAssetMediaSubtype.photoScreenshot.rawValue
        #expect(AssetKind(mediaType: image, subtypes: 0, burstIdentifier: nil) == .photo)
        #expect(AssetKind(mediaType: image, subtypes: live, burstIdentifier: nil) == .livePhoto)
        #expect(AssetKind(mediaType: image, subtypes: live, burstIdentifier: "b") == .burst)
        #expect(AssetKind(mediaType: image, subtypes: shot | live, burstIdentifier: "b") == .screenshot)
        #expect(AssetKind(mediaType: video, subtypes: shot, burstIdentifier: "b") == .video)
    }

    @Test func summaryAddsUpByKindAndYear() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let y2023 = calendar.date(from: DateComponents(year: 2023, month: 6, day: 1))!
        let y2025 = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1))!

        let summary = StorageSummary([
            (y2023, .photo, 100),
            (y2025, .video, 1_000),
            (y2025, .photo, 50),
            (nil, .screenshot, 10),
        ], calendar: calendar)

        #expect(summary.total == .init(id: "All", count: 4, bytes: 1_160))
        #expect(summary.byKind.map(\.id) == AssetKind.allCases.map(\.rawValue))
        #expect(summary.byKind.reduce(0) { $0 + $1.bytes } == summary.total.bytes)
        #expect(summary.byKind.first { $0.id == "Photos" } == .init(id: "Photos", count: 2, bytes: 150))
        #expect(summary.byYear == [
            .init(id: "2025", count: 2, bytes: 1_050),
            .init(id: "2023", count: 1, bytes: 100),
            .init(id: "Undated", count: 1, bytes: 10),
        ])
        #expect(summary.largestKind?.id == "Videos")
    }

    @Test func emptySummaryHasNoYears() {
        let summary = StorageSummary([])
        #expect(summary.total.count == 0 && summary.byYear.isEmpty)
    }

    /// The Indexer relies on insert-replaces for updates.
    @Test func insertingAnExistingIdentifierReplacesTheRecord() throws {
        let container = try ModelContainer(for: Store.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        var snapshot = AssetSnapshot(localIdentifier: "A", creationDate: nil, mediaType: image, mediaSubtypes: 0,
                                     burstIdentifier: nil, pixelWidth: 10, pixelHeight: 10, fileSizeBytes: 1,
                                     isFavorite: false, isHidden: false, latitude: nil, longitude: nil)
        context.insert(AssetRecord(snapshot))
        try context.save()
        snapshot.fileSizeBytes = 99
        snapshot.isFavorite = true
        context.insert(AssetRecord(snapshot))
        try context.save()

        let records = try context.fetch(FetchDescriptor<AssetRecord>())
        #expect(records.count == 1)
        #expect(records.first?.fileSizeBytes == 99 && records.first?.isFavorite == true)
    }
}
