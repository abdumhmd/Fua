import Photos
import Observation

enum LibraryAccess: Equatable {
    case notDetermined, denied, restricted, limited, full

    nonisolated init(_ status: PHAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notDetermined
        case .restricted: self = .restricted
        case .limited: self = .limited
        case .authorized: self = .full
        case .denied: self = .denied
        @unknown default: self = .denied // fail closed
        }
    }

    var canRead: Bool { self == .full || self == .limited }
}

/// The only door into the Photos library. Everything goes through PhotoKit; the library
/// package on disk is never touched.
@Observable
final class LibraryService: NSObject, PHPhotoLibraryChangeObserver {
    private(set) var access = LibraryAccess(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    private(set) var assetCount: Int?

    #if DEBUG
    /// Set by hand each launch, never persisted: destructive calls stay blocked until you
    /// confirm that the active library is a test library.
    var debugTestLibraryConfirmed = false
    #endif

    private var observing = false

    func requestAccess() async {
        access = LibraryAccess(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
        reload()
    }

    /// Re-reads the authorization status (it can change in System Settings) and the count.
    func refresh() {
        access = LibraryAccess(PHPhotoLibrary.authorizationStatus(for: .readWrite))
        reload()
    }

    private func reload() {
        guard access.canRead else { assetCount = nil; return }
        if !observing {
            PHPhotoLibrary.shared().register(self)
            observing = true
        }
        assetCount = PHAsset.fetchAssets(with: nil).count
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        // shortcut: a full recount on every change; the Indexer (M2) will use change details instead.
        Task { @MainActor in self.reload() }
    }

    // MARK: Applying approved changes

    enum ApplyError: Error, Equatable {
        case testLibraryNotConfirmed
    }

    nonisolated static let batchSize = 500

    nonisolated static func batches<T>(_ items: [T], size: Int = batchSize) -> [[T]] {
        precondition(size > 0)
        return stride(from: 0, to: items.count, by: size).map { Array(items[$0..<min($0 + size, items.count)]) }
    }

    /// Moves assets to Recently Deleted, one `performChanges` per batch of at most 500.
    /// macOS shows its own confirmation for each batch. Call only after the user approves.
    func delete(localIdentifiers ids: [String]) async throws {
        #if DEBUG
        guard debugTestLibraryConfirmed else { throw ApplyError.testLibraryNotConfirmed }
        #endif
        for batch in Self.batches(ids) {
            try await Self.deleteBatch(batch)
        }
    }

    nonisolated private static func deleteBatch(_ ids: [String]) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil))
        }
    }
}
