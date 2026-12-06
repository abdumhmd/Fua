import Foundation

nonisolated enum JunkReason: String, CaseIterable, Sendable, Identifiable {
    case screenshot, utility, lowQuality

    var id: Self { self }

    var title: String {
        switch self {
        case .screenshot: "Screenshot"
        case .utility: "Utility shot"
        case .lowQuality: "Low quality"
        }
    }

    /// Why this reason was given, in a sentence.
    var explanation: String {
        switch self {
        case .screenshot: "Saved as a screenshot."
        case .utility: "Vision reads it as a receipt, document, whiteboard or similar utility shot."
        case .lowQuality: "In the bottom 5% of your library for both sharpness and Vision's aesthetics score."
        }
    }
}

nonisolated struct JunkItem: Sendable, Identifiable, Equatable {
    let id: String
    let reasons: [JunkReason]
    let bytes: Int64
    let creationDate: Date?
    let aesthetics: Float?
    let sharpness: Double?

    var reasonText: String { reasons.map(\.title).joined(separator: " · ") }
    /// What the tray stores for it.
    var entry: (id: String, reason: String, bytes: Int64) { (id, reasonText, bytes) }
}

nonisolated enum JunkRules {
    struct Candidate: Sendable {
        var id: String
        var isScreenshot = false
        var isFavorite = false
        var isHidden = false
        var inUserAlbum = false
        var isUtility = false
        var aesthetics: Float?
        var sharpness: Double?
        var bytes: Int64 = 0
        var creationDate: Date?

        /// Never suggested for deletion, whatever their scores.
        var isProtected: Bool { isFavorite || isHidden || inUserAlbum }
    }

    static let lowQualityPercentile = 0.05
    /// Below this many scored images a bottom-5% cut means little, so low quality is not flagged.
    static let minimumScored = 100

    /// Flags screenshots, utility shots, and images in the bottom 5% for both sharpness and aesthetics.
    /// Newest first.
    static func find(_ candidates: [Candidate]) -> [JunkItem] {
        let scored = candidates.filter { $0.aesthetics != nil && $0.sharpness != nil }
        var aestheticsCut: Float?
        var sharpnessCut: Double?
        if scored.count >= minimumScored {
            aestheticsCut = percentile(scored.map { $0.aesthetics! }, lowQualityPercentile)
            sharpnessCut = percentile(scored.map { $0.sharpness! }, lowQualityPercentile)
        }

        return candidates.compactMap { c -> JunkItem? in
            guard !c.isProtected else { return nil }
            var reasons: [JunkReason] = []
            if c.isScreenshot { reasons.append(.screenshot) }
            if c.isUtility { reasons.append(.utility) }
            if let a = c.aesthetics, let s = c.sharpness, let aCut = aestheticsCut, let sCut = sharpnessCut,
               a <= aCut, s <= sCut {
                reasons.append(.lowQuality)
            }
            guard !reasons.isEmpty else { return nil }
            return JunkItem(id: c.id, reasons: reasons, bytes: c.bytes, creationDate: c.creationDate,
                            aesthetics: c.aesthetics, sharpness: c.sharpness)
        }
        .sorted { ($0.creationDate ?? .distantPast) > ($1.creationDate ?? .distantPast) }
    }

    /// The value at fraction `p` of the sorted values (nearest rank, rounded down).
    static func percentile<T: Comparable>(_ values: [T], _ p: Double) -> T {
        let sorted = values.sorted()
        return sorted[Int(Double(sorted.count - 1) * p)]
    }
}
