import Foundation
import Photos

/// What the dashboard shows. Every asset falls in exactly one kind, so the kinds add up to the total.
nonisolated enum AssetKind: String, CaseIterable, Sendable {
    case photo = "Photos"
    case livePhoto = "Live Photos"
    case screenshot = "Screenshots"
    case burst = "Bursts"
    case video = "Videos"

    /// First match wins: video, screenshot, burst, Live Photo, then photo.
    init(mediaType: Int, subtypes: UInt, burstIdentifier: String?) {
        let sub = PHAssetMediaSubtype(rawValue: subtypes)
        if mediaType == PHAssetMediaType.video.rawValue { self = .video }
        else if sub.contains(.photoScreenshot) { self = .screenshot }
        else if burstIdentifier != nil { self = .burst }
        else if sub.contains(.photoLive) { self = .livePhoto }
        else { self = .photo }
    }
}

nonisolated struct StorageSummary: Sendable, Equatable {
    struct Bucket: Sendable, Equatable, Identifiable {
        let id: String
        var count = 0
        var bytes: Int64 = 0

        mutating func add(_ size: Int64) { count += 1; bytes += size }
    }

    var total = Bucket(id: "All")
    /// In AssetKind order, every kind present even when empty.
    var byKind: [Bucket] = AssetKind.allCases.map { Bucket(id: $0.rawValue) }
    /// Newest year first; assets without a date last, as "Undated".
    var byYear: [Bucket] = []

    init() {}

    init(_ records: [(date: Date?, kind: AssetKind, bytes: Int64)], calendar: Calendar = .current) {
        var years: [Int: Bucket] = [:]
        var undated = Bucket(id: "Undated")
        for r in records {
            total.add(r.bytes)
            byKind[AssetKind.allCases.firstIndex(of: r.kind)!].add(r.bytes)
            if let date = r.date {
                let year = calendar.component(.year, from: date)
                years[year, default: Bucket(id: String(year))].add(r.bytes)
            } else {
                undated.add(r.bytes)
            }
        }
        byYear = years.keys.sorted(by: >).map { years[$0]! }
        if undated.count > 0 { byYear.append(undated) }
    }

    var largestKind: Bucket? { byKind.max { $0.bytes < $1.bytes } }
}
