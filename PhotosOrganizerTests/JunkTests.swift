import Foundation
import Testing
@testable import PhotosOrganizer

struct SharpnessTests {
    @Test func flatImageHasNoEdges() {
        #expect(Sharpness.laplacianVariance([UInt8](repeating: 128, count: 64), width: 8, height: 8) == 0)
    }

    @Test func checkerboardIsSharperThanItsBlur() {
        let w = 16
        let sharp = (0..<w * w).map { i in ((i % w) + (i / w)) % 2 == 0 ? UInt8(255) : 0 }
        let soft = (0..<w * w).map { i in ((i % w) + (i / w)) % 2 == 0 ? UInt8(144) : 112 }
        let s = Sharpness.laplacianVariance(sharp, width: w, height: w)
        #expect(s > Sharpness.laplacianVariance(soft, width: w, height: w))
        #expect(s > 0)
    }

    @Test func tooSmallOrShortInputIsZero() {
        #expect(Sharpness.laplacianVariance([1, 2, 3, 4], width: 2, height: 2) == 0)
        #expect(Sharpness.laplacianVariance([1, 2, 3], width: 3, height: 3) == 0)
    }
}

struct JunkRulesTests {
    typealias C = JunkRules.Candidate

    /// 100 ordinary scored photos with scores 0.00…0.99 for both measures.
    private func library() -> [C] {
        (0..<100).map { i in C(id: "p\(i)", aesthetics: Float(i) / 100, sharpness: Double(i)) }
    }

    @Test func flagsScreenshotsAndUtilityShotsWithTheirReasons() {
        let found = JunkRules.find([
            C(id: "shot", isScreenshot: true),
            C(id: "receipt", isUtility: true),
            C(id: "both", isScreenshot: true, isUtility: true),
            C(id: "plain"),
        ])
        let reasons = Dictionary(uniqueKeysWithValues: found.map { ($0.id, $0.reasons) })
        #expect(reasons == ["shot": [.screenshot], "receipt": [.utility], "both": [.screenshot, .utility]])
    }

    @Test func neverSuggestsFavoritesHiddenOrAlbumPhotos() {
        let found = JunkRules.find([
            C(id: "fav", isScreenshot: true, isFavorite: true),
            C(id: "hidden", isHidden: true, isUtility: true),
            C(id: "album", isScreenshot: true, inUserAlbum: true),
            C(id: "worstButFavorite", isFavorite: true, aesthetics: -1, sharpness: 0),
        ] + library())
        #expect(found.allSatisfy { !["fav", "hidden", "album", "worstButFavorite"].contains($0.id) })
    }

    @Test func lowQualityNeedsBothScoresInTheBottomFivePercent() {
        let found = JunkRules.find(library() + [
            C(id: "blurryAndUgly", aesthetics: -0.5, sharpness: -1),
            C(id: "blurryButPretty", aesthetics: 0.9, sharpness: -1),
            C(id: "sharpButUgly", aesthetics: -0.5, sharpness: 99),
        ])
        let ids = Set(found.filter { $0.reasons == [.lowQuality] }.map(\.id))
        #expect(ids.contains("blurryAndUgly"))
        #expect(!ids.contains("blurryButPretty") && !ids.contains("sharpButUgly"))
        #expect(ids.count <= 6) // about 5% of 103, no more
    }

    @Test func noLowQualityFlagsInASmallSample() {
        let small = Array(library().prefix(JunkRules.minimumScored - 1))
        #expect(JunkRules.find(small).isEmpty)
    }

    @Test func newestFirst() {
        let found = JunkRules.find([
            C(id: "old", isScreenshot: true, creationDate: Date(timeIntervalSince1970: 0)),
            C(id: "undated", isScreenshot: true),
            C(id: "new", isScreenshot: true, creationDate: Date(timeIntervalSince1970: 100)),
        ])
        #expect(found.map(\.id) == ["new", "old", "undated"])
    }

    @Test func percentileIsNearestRankRoundedDown() {
        #expect(JunkRules.percentile(Array(0..<100), 0.05) == 4)
        #expect(JunkRules.percentile([7], 0.05) == 7)
    }
}
