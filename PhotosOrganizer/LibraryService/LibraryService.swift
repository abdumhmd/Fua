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
    /// Called on the main actor when access first allows reading, and on every library change.
    @ObservationIgnored var onChange: (() -> Void)?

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

    /// Re-reads the authorization status, which can change in System Settings.
    func refresh() {
        access = LibraryAccess(PHPhotoLibrary.authorizationStatus(for: .readWrite))
        reload()
    }

    private func reload() {
        guard access.canRead, !observing else { return }
        PHPhotoLibrary.shared().register(self)
        observing = true
        onChange?()
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor in self.onChange?() }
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
