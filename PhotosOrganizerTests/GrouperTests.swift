import CoreGraphics
import Foundation
import Testing
import Vision
@testable import PhotosOrganizer

struct ImageHashTests {
    /// 9×8 rows that fall left to right: every bit set. Rising: none.
    @Test func bitsFollowBrightnessSteps() {
        let falling = (0..<72).map { UInt8(255 - ($0 % 9) * 20) }
        let rising = (0..<72).map { UInt8(($0 % 9) * 20) }
        #expect(ImageHash.hash(falling) == .max)
        #expect(ImageHash.hash(rising) == 0)
    }

    @Test func samePictureAtTwoSizesHashesTheSame() throws {
        let big = try #require(Pictures.blobs(side: 256)), small = try #require(Pictures.blobs(side: 128))
        let a = try #require(ImageHash.dHash(big)), b = try #require(ImageHash.dHash(small))
        #expect((a ^ b).nonzeroBitCount <= 2)
        #expect(Grouper.isDistinctive(a))
    }
}

struct GrouperTests {
    typealias P = Grouper.Photo
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    private func photo(_ id: String, _ seconds: Double, _ print: [Float]?, burst: String? = nil) -> P {
        P(id: id, date: t0.addingTimeInterval(seconds), burstID: burst, print: print)
    }

    @Test func distanceMatchesVision() async throws {
        let a = try await GenerateImageFeaturePrintRequest().perform(on: try #require(Pictures.blobs(side: 256)))
        let b = try await GenerateImageFeaturePrintRequest().perform(on: try #require(Pictures.blobs(side: 256, seed: 7)))
        func floats(_ o: FeaturePrintObservation) -> [Float] { o.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) } }
        #expect(a.elementType == .float)
        #expect(abs(Grouper.distance(floats(a), floats(b)) - (try a.distance(to: b))) < 1e-3)
    }

    @Test func aChainSplitsAroundTheBest() {
        let groups = Grouper.similar([
            photo("a", 0, [0, 0]), photo("b", 20, [0.3, 0]), photo("c", 40, [0.8, 0]), // a–b, b–c close; a–c not
            photo("d", 50, [0.9, 0]), photo("far", 30, [5, 5]),
        ], threshold: 0.5)
        // a is best (earliest, all else equal): b joins it; c and d are close to each other but not to a.
        #expect(Set(groups.map { Set($0.members.map(\.id)) }) == [["a", "b"], ["c", "d"]])
    }

    @Test func aBurstStaysWholeWhenOneFrameIsNear() {
        let groups = Grouper.similar([
            photo("a", 0, [0, 0]), photo("b", 1, [0.1, 0], burst: "x"), photo("c", 2, [3, 0], burst: "x"),
        ], threshold: 0.5)
        #expect(groups.map { Set($0.members.map(\.id)) } == [["a", "b", "c"]])
    }

    @Test func aMinuteApartIsNeverCompared() {
        #expect(Grouper.similar([photo("a", 0, [0, 0]), photo("b", 61, [0, 0])], threshold: 0.5).isEmpty)
    }

    @Test func aBurstIsAlwaysOneGroup() {
        let groups = Grouper.similar([photo("a", 0, [0, 0], burst: "x"), photo("b", 300, nil, burst: "x")], threshold: 0.5)
        #expect(groups.count == 1 && groups[0].members.count == 2)
    }

    @Test func duplicatesNeedTheSameHashAndSizeAndADistinctiveHash() {
        let hash: UInt64 = 0xF0F0_F0F0_0F0F_0F0F
        let groups = Grouper.duplicates([
            P(id: "a", dHash: hash, width: 10, height: 10), P(id: "b", dHash: hash, width: 10, height: 10),
            P(id: "resized", dHash: hash, width: 20, height: 20),
            P(id: "flat1", dHash: 0, width: 10, height: 10), P(id: "flat2", dHash: 0, width: 10, height: 10),
        ])
        #expect(groups.map { Set($0.members.map(\.id)) } == [["a", "b"]])
    }

    @Test func aSimilarGroupInsideADuplicateGroupIsDropped() {
        var a = photo("a", 0, [0]), b = photo("b", 1, [0])
        (a.dHash, b.dHash) = (0xF0F0_F0F0_0F0F_0F0F, 0xF0F0_F0F0_0F0F_0F0F)
        let duplicates = Grouper.duplicates([a, b])
        #expect(duplicates.count == 1)
        #expect(Grouper.similar([a, b], threshold: 0.5, excluding: duplicates).isEmpty)
    }

    @Test func favoritesWinThenQuality() {
        var blurry = photo("blurry", 0, [0]), sharp = photo("sharp", 1, [0]), fav = photo("fav", 2, [0])
        (blurry.sharpness, blurry.aesthetics) = (10, 0)
        (sharp.sharpness, sharp.aesthetics, sharp.faceQuality) = (100, 0.2, 0.8)
        (fav.sharpness, fav.aesthetics, fav.isFavorite, fav.isProtected) = (5, -0.5, true, true)
        #expect(Grouper.ranked(.similar, [blurry, sharp, fav]).map(\.id) == ["fav", "sharp", "blurry"])
        #expect(Grouper.ranked(.similar, [blurry, sharp]).map(\.id) == ["sharp", "blurry"])
    }

    @Test func protectedPhotosAreNeverSuggested() {
        var album = photo("album", 1, [0])
        album.isProtected = true
        var best = photo("best", 0, [0])
        best.aesthetics = 1
        let group = Grouper.similar([best, album, photo("other", 2, [0])], threshold: 0.5)[0]
        #expect(group.best.id == "album") // protected outranks quality: it is kept anyway
        #expect(Set(group.suggested.map(\.id)) == ["best", "other"])
    }

    @Test func runsSplitOnAMinuteGapAndMeasureNeighbours() {
        let runs = Grouper.runs([photo("a", 0, [0, 0]), photo("b", 30, [3, 4]), photo("c", 200, [0, 0]), photo("d", 210, [0, 0])])
        #expect(runs.map { $0.photos.map(\.id) } == [["c", "d"], ["a", "b"]])
        #expect(runs[1].gaps == [25])
    }
}

/// Seeded soft blobs: a picture with structure, so hashes and prints mean something.
enum Pictures {
    static func blobs(side: Int, seed: UInt64 = 1) -> CGImage? {
        var rng = seed
        func next() -> Double { rng = rng &* 6364136223846793005 &+ 1442695040888963407; return Double(rng >> 33) / Double(1 << 31) }
        guard let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.setFillColor(CGColor(red: 0.9, green: 0.85, blue: 0.7, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        for _ in 0..<12 {
            context.setFillColor(CGColor(red: next(), green: next(), blue: next(), alpha: 1))
            let r = Double(side) * (0.1 + next() * 0.25)
            context.fillEllipse(in: CGRect(x: next() * Double(side) - r / 2, y: next() * Double(side) - r / 2, width: r, height: r))
        }
        return context.makeImage()
    }
}

struct KeyboardGridTests {
    let rows = [["a", "b", "c"], ["d"], ["e", "f"]]

    @Test func leftAndRightFollowReadingOrderAcrossRows() {
        #expect(KeyboardGrid.move(from: "c", key: .rightArrow, in: rows) == "d")
        #expect(KeyboardGrid.move(from: "d", key: .leftArrow, in: rows) == "c")
        #expect(KeyboardGrid.move(from: "f", key: .rightArrow, in: rows) == "f")
    }

    @Test func upAndDownKeepTheColumnClampedToShortRows() {
        #expect(KeyboardGrid.move(from: "c", key: .downArrow, in: rows) == "d")
        #expect(KeyboardGrid.move(from: "d", key: .downArrow, in: rows) == "e")
        #expect(KeyboardGrid.move(from: "f", key: .upArrow, in: rows) == "d")
        #expect(KeyboardGrid.move(from: "a", key: .upArrow, in: rows) == "a")
    }

    @Test func nothingFocusedStartsAtTheFirst() {
        #expect(KeyboardGrid.move(from: nil, key: .downArrow, in: rows) == "a")
        #expect(KeyboardGrid.columns(width: 136) == 1 && KeyboardGrid.columns(width: 3 * 136 + 2 * 12) == 3)
    }
}
