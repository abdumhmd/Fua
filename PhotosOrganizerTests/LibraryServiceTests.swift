import Photos
import Testing
@testable import PhotosOrganizer

@MainActor
struct LibraryServiceTests {
    @Test(arguments: [
        (PHAuthorizationStatus.notDetermined, LibraryAccess.notDetermined),
        (.restricted, .restricted),
        (.denied, .denied),
        (.limited, .limited),
        (.authorized, .full),
    ])
    func mapsAuthorizationStatus(status: PHAuthorizationStatus, expected: LibraryAccess) {
        #expect(LibraryAccess(status) == expected)
    }

    @Test func onlyFullAndLimitedCanRead() {
        #expect(LibraryAccess.full.canRead && LibraryAccess.limited.canRead)
        #expect(![LibraryAccess.notDetermined, .denied, .restricted].contains { $0.canRead })
    }

    @Test func batchesAreAtMost500() {
        #expect(LibraryService.batches([Int]()).isEmpty)
        #expect(LibraryService.batches(Array(0..<500)).map(\.count) == [500])
        let split = LibraryService.batches(Array(0..<1201))
        #expect(split.map(\.count) == [500, 500, 201])
        #expect(split.flatMap { $0 } == Array(0..<1201)) // nothing lost, order kept
    }

    #if DEBUG
    @Test func deleteIsBlockedUntilTestLibraryIsConfirmed() async {
        let library = LibraryService()
        await #expect(throws: LibraryService.ApplyError.testLibraryNotConfirmed) {
            try await library.delete(localIdentifiers: ["any"])
        }
    }
    #endif
}
