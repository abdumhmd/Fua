import Accelerate
import Foundation

/// Groups the same photo saved twice, and different takes of one moment, then ranks each group best first.
/// Pure functions over cached features: fast enough to rerun on every move of the threshold slider.
nonisolated enum Grouper {
    /// Only photos taken this close together are compared.
    static let window: TimeInterval = 60
    static let defaultThreshold = 0.5
    static let thresholdKey = "similarityThreshold"

    struct Photo: Sendable, Identifiable {
        var id: String
        var date: Date?
        var burstID: String?
        var dHash: UInt64?
        /// Vision's feature print, revision 2.
        var print: [Float]?
        var width = 0
        var height = 0
        var bytes: Int64 = 0
        var isFavorite = false
        /// A favorite, hidden, or in one of the user's albums: always kept, never suggested.
        var isProtected = false
        var aesthetics: Float?
        var sharpness: Double?
        var faceQuality: Float?
    }

    enum Kind: String, Sendable { case duplicate, similar }

    struct Cluster: Sendable, Identifiable {
        let id: String
        let kind: Kind
        /// Best first.
        let members: [Photo]

        var best: Photo { members[0] }
        /// What "keep the best" stages: everything else that is not protected.
        var suggested: [Photo] { members.dropFirst().filter { !$0.isProtected } }
        var reclaimable: Int64 { suggested.reduce(0) { $0 + $1.bytes } }
        var date: Date? { members.compactMap(\.date).max() }
    }

    /// A run of photos with no gap over `window`, and the distance from each photo to the next. For tuning.
    struct Run: Sendable, Identifiable {
        let photos: [Photo]
        let gaps: [Double]
        var id: String { photos[0].id }
    }

    /// Squared Euclidean: the same number Vision's `distance(to:)` gives for revision-2 prints (tested),
    /// so the threshold reads on Vision's scale.
    static func distance(_ a: [Float], _ b: [Float]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return .infinity }
        return Double(vDSP.distanceSquared(a, b))
    }

    // MARK: Grouping

    /// The same hash at the same pixel size.
    static func duplicates(_ photos: [Photo]) -> [Cluster] {
        struct Key: Hashable { let hash: UInt64, width: Int, height: Int }
        let hashed = photos.filter { $0.dHash.map(isDistinctive) ?? false }
        return Dictionary(grouping: hashed) { Key(hash: $0.dHash!, width: $0.width, height: $0.height) }
            .values.filter { $0.count > 1 }
            .map { cluster(.duplicate, $0) }
            .sorted(by: newestFirst)
    }

    /// shortcut: a near-flat image (black frame, blank page) hashes to almost all 0s or 1s, so any two
    /// would "match"; those are skipped. Confirm with the feature print if real duplicates get missed.
    static func isDistinctive(_ hash: UInt64) -> Bool { (4...60).contains(hash.nonzeroBitCount) }

    /// Photos within `window` of each other whose prints are closer than `threshold`. Joined transitively
    /// to find candidates, then each candidate set is split around its best photo, so every photo in a group
    /// is close to the one kept, not merely to a neighbour (A~B~C chains drifted into 99-photo groups).
    /// A burst is always kept together. Groups wholly inside a duplicate group are left to that one.
    static func similar(_ photos: [Photo], threshold: Double, excluding duplicates: [Cluster] = []) -> [Cluster] {
        let dated = photos.filter { $0.date != nil }.sorted { $0.date! < $1.date! }
        var sets = UnionFind(dated.count)
        var firstOfBurst: [String: Int] = [:]
        for (i, photo) in dated.enumerated() {
            if let burst = photo.burstID {
                if let first = firstOfBurst[burst] { sets.union(first, i) } else { firstOfBurst[burst] = i }
            }
            guard let print = photo.print else { continue }
            var j = i + 1
            while j < dated.count, dated[j].date!.timeIntervalSince(photo.date!) <= window {
                if let other = dated[j].print, distance(print, other) < threshold { sets.union(i, j) }
                j += 1
            }
        }
        let duplicateSets = duplicates.map { Set($0.members.map(\.id)) }
        return Dictionary(grouping: dated.indices) { sets.find($0) }
            .values.filter { $0.count > 1 }
            .flatMap { split($0.map { dated[$0] }, threshold: threshold) }
            .filter { group in
                let ids = Set(group.members.map(\.id))
                return !duplicateSets.contains { ids.isSubset(of: $0) }
            }
            .sorted(by: newestFirst)
    }

    /// Takes the best photo left, gathers what is close to it plus any burst among those, and repeats.
    /// What gathers nothing is left ungrouped.
    private static func split(_ members: [Photo], threshold: Double) -> [Cluster] {
        var rest = ranked(.similar, members)
        var clusters: [Cluster] = []
        while let center = rest.first {
            let near = rest.filter { p in
                p.id == center.id || (center.print.flatMap { a in p.print.map { distance(a, $0) < threshold } } ?? false)
            }
            let ids = Set(near.map(\.id)), bursts = Set(near.compactMap(\.burstID))
            let group = rest.filter { ids.contains($0.id) || $0.burstID.map(bursts.contains) == true }
            let taken = Set(group.map(\.id))
            rest.removeAll { taken.contains($0.id) }
            if group.count > 1 { clusters.append(cluster(.similar, group)) }
        }
        return clusters
    }

    static func runs(_ photos: [Photo]) -> [Run] {
        let dated = photos.filter { $0.date != nil && $0.print != nil }.sorted { $0.date! < $1.date! }
        var runs: [[Photo]] = []
        for photo in dated {
            if let last = runs.last?.last, photo.date!.timeIntervalSince(last.date!) <= window {
                runs[runs.count - 1].append(photo)
            } else {
                runs.append([photo])
            }
        }
        return runs.filter { $0.count > 1 }.reversed().map { run in
            Run(photos: run, gaps: zip(run, run.dropFirst()).map { distance($0.print!, $1.print!) })
        }
    }

    // MARK: Ranking

    /// Favorites first, then other protected photos, then quality, then the earliest.
    static func ranked(_ kind: Kind, _ members: [Photo]) -> [Photo] {
        let sharpest = members.compactMap(\.sharpness).max() ?? 0
        return members.sorted { a, b in
            if a.isFavorite != b.isFavorite { return a.isFavorite }
            if a.isProtected != b.isProtected { return a.isProtected }
            let (qa, qb) = (quality(kind, a, sharpest: sharpest), quality(kind, b, sharpest: sharpest))
            if qa != qb { return qa > qb }
            if a.date != b.date { return (a.date ?? .distantFuture) < (b.date ?? .distantFuture) }
            return a.id < b.id
        }
    }

    /// Duplicates: the larger file keeps more detail. Similar: aesthetics (-1…1), plus sharpness relative
    /// to the sharpest in the group (0…1), plus the best face's capture quality (0…1) when there are faces.
    static func quality(_ kind: Kind, _ photo: Photo, sharpest: Double) -> Double {
        switch kind {
        case .duplicate:
            Double(photo.bytes)
        case .similar:
            Double(photo.aesthetics ?? -1)
                + (sharpest > 0 ? (photo.sharpness ?? 0) / sharpest : 0)
                + Double(photo.faceQuality ?? 0)
        }
    }

    private static func cluster(_ kind: Kind, _ members: [Photo]) -> Cluster {
        Cluster(id: "\(kind.rawValue):\(members.map(\.id).min()!)", kind: kind, members: ranked(kind, members))
    }

    private static func newestFirst(_ a: Cluster, _ b: Cluster) -> Bool {
        (a.date ?? .distantPast, a.id) > (b.date ?? .distantPast, b.id)
    }
}

nonisolated private struct UnionFind {
    private var parent: [Int]
    init(_ count: Int) { parent = Array(0..<count) }

    mutating func find(_ i: Int) -> Int {
        var root = i
        while parent[root] != root { root = parent[root] }
        var i = i
        while parent[i] != root { (parent[i], i) = (root, parent[i]) }
        return root
    }

    mutating func union(_ a: Int, _ b: Int) { parent[find(a)] = find(b) }
}
