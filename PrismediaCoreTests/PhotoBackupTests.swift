import XCTest

@testable import PrismediaCore

final class PhotoBackupTests: XCTestCase {
    private let account = PhotoBackupAccount(serverURL: URL(string: "https://media.example.test")!, userID: UUID())
    private let configuration = PhotoBackupConfiguration(
        destination: PhotoBackupDestination(
            library: PhotoBackupLibrary(id: UUID(), label: "Photos"),
            folder: PhotoBackupFolder(path: "Phone", name: "Phone")))
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    func testOnlyEnabledLibraryCreatorsCanConnectADeviceBackup() {
        func connected(_ role: UserRole, creator: Bool = false, enabled: Bool = true) -> PhotoBackupAccount? {
            let user = UserAccount(id: account.userID, username: "sample", displayName: "Sample",
                                   role: role, canCreateLibraries: creator, enabled: enabled)
            return PhotoBackupAccount(session: AuthSession(serverURL: account.serverURL, accessToken: "test", user: user))
        }
        XCTAssertEqual(connected(.admin), account)
        XCTAssertEqual(connected(.member, creator: true), account)
        XCTAssertNil(connected(.member))
        XCTAssertNil(connected(.admin, enabled: false))
    }

    // MARK: Planning

    func testPlansOnlyPartsThatAreChosenAndMissing() {
        let edited = Date(timeIntervalSince1970: 200)
        let assets = [
            asset("sent"), asset("new"), asset("movie", isVideo: true), asset("live", isLivePhoto: true),
            asset("edited", modifiedAt: edited, isEdited: true),
        ]
        var choices = configuration
        choices.includesVideos = false
        let ledger = PhotoBackupLedger([
            PhotoBackupLedgerEntry(asset: "sent", part: .original, modifiedAt: nil),
            PhotoBackupLedgerEntry(asset: "live", part: .original, modifiedAt: nil),
            PhotoBackupLedgerEntry(asset: "edited", part: .original, modifiedAt: nil),
            PhotoBackupLedgerEntry(asset: "edited", part: .edit, modifiedAt: Date(timeIntervalSince1970: 100)),
        ])

        let pending = PhotoBackupPlanner.pending(assets, ledger: ledger, configuration: choices)
        XCTAssertEqual(pending.map(\.asset.id), ["new", "edited"])
        XCTAssertEqual(pending.map(\.parts), [[.original], [.edit]])

        choices.includesLivePhotoVideos = true
        XCTAssertEqual(
            PhotoBackupPlanner.pending(assets, ledger: ledger, configuration: choices)
                .first { $0.asset.id == "live" }?.parts,
            [.liveVideo])
    }

    func testNamesOriginalsAndEditsSoThatBothFitInOneFolder() {
        XCTAssertEqual(PhotoBackupFileNaming.original("IMG_0001.HEIC", fallbackExtension: "heic"), "IMG_0001.HEIC")
        XCTAssertEqual(PhotoBackupFileNaming.original("../a/b", fallbackExtension: "jpg"), "_a_b.JPG")
        XCTAssertEqual(PhotoBackupFileNaming.original("", fallbackExtension: nil), "Photo")
        XCTAssertEqual(PhotoBackupFileNaming.edit(ofOriginal: "IMG_0001.HEIC", fileExtension: "jpg"), "IMG_E0001.JPG")
        XCTAssertEqual(PhotoBackupFileNaming.edit(ofOriginal: "Trip.png", fileExtension: "jpg"), "Trip_E.JPG")
    }

    // MARK: Ledger

    func testLedgerSurvivesAnInterruptedWriteAndStaysPerFolder() async throws {
        let store = PhotoBackupLedgerStore(directory: directory)
        let destination = configuration.destination
        let first = PhotoBackupLedgerEntry(asset: "1", part: .original, modifiedAt: Date(timeIntervalSince1970: 1.5))
        try await store.append(first, for: destination, account: account)
        let file = try XCTUnwrap(
            FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first)
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("\n{\"asset\":\"hal".utf8))
        try handle.close()
        let second = PhotoBackupLedgerEntry(asset: "2", part: .edit, modifiedAt: nil)
        try await store.append(second, for: destination, account: account)

        let loaded = await store.load(for: destination, account: account)
        XCTAssertEqual(loaded, PhotoBackupLedger([first, second]))
        let other = PhotoBackupDestination(
            library: destination.library, folder: PhotoBackupFolder(path: "Other", name: "Other"))
        let unrelated = await store.load(for: other, account: account)
        XCTAssertEqual(unrelated, PhotoBackupLedger())
    }

    // MARK: Running

    func testRunSendsMissingPhotosOnceAndSkipsThoseThatFail() async throws {
        let service = PhotoBackupServiceStub(
            stored: ["already.jpg"],
            uploadErrors: ["refused.jpg": [PrismediaAPIError.httpStatus(413, nil)]])
        let source = PhotoBackupSourceStub(
            assets: ["already", "unavailable", "refused", "new"].map { asset($0) }, unavailable: ["unavailable"])
        let runner = runner(service, source)

        try await runner.run(configuration) { _ in }
        let sent = await service.uploaded
        XCTAssertEqual(sent, ["new.jpg"])
        let progress = await runner.progress(configuration)
        XCTAssertEqual(progress, PhotoBackupProgress(backedUp: 2, total: 4))

        // The refused photo is offered again; nothing that arrived is.
        try await runner.run(configuration) { _ in }
        let sentAfterSecondRun = await service.uploaded
        XCTAssertEqual(sentAfterSecondRun, ["new.jpg", "refused.jpg"])
    }

    func testRunRidesOutShortInterruptionsAndSkipsAPhotoThatAlwaysBreaksTheConnection() async throws {
        let lost = URLError(.networkConnectionLost)
        let service = PhotoBackupServiceStub(uploadErrors: ["a.jpg": [lost], "b.jpg": [lost, lost, lost]])

        try await runner(service, PhotoBackupSourceStub(assets: [asset("a"), asset("b"), asset("c")]))
            .run(configuration) { _ in }
        let sent = await service.uploaded
        XCTAssertEqual(sent, ["a.jpg", "c.jpg"])
    }

    func testRunStopsWhenTheWholeBackupIsRefused() async throws {
        let service = PhotoBackupServiceStub(uploadErrors: ["a.jpg": [PrismediaAPIError.httpStatus(404, nil)]])
        do {
            try await runner(service, PhotoBackupSourceStub(assets: [asset("a"), asset("b")]))
                .run(configuration) { _ in }
            XCTFail("Expected the run to stop")
        } catch {
            XCTAssertEqual(PhotoBackupStopReason(error), .folderMissing)
        }
        let sent = await service.uploaded
        XCTAssertEqual(sent, [])
    }

    // MARK: Requests

    func testUploadNamesItsDestinationAndRespectsTheCellularChoice() async throws {
        let uploader = HTTPFileUploaderSpy()
        let client = PrismediaAPIClient(serverURL: account.serverURL).authenticated(with: "token")
        let photo = PhotoBackupExport(
            fileURL: directory, name: "IMG 1+2.HEIC", sizeBytes: 3, sha256: "abc",
            capturedAt: Date(timeIntervalSince1970: 0))

        try await PhotoBackupService(client: client, uploader: uploader)
            .upload(photo, configuration: configuration) { _ in }

        let sent = await uploader.request
        let request = try XCTUnwrap(sent)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertFalse(request.allowsCellularAccess)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token")
        let components = try XCTUnwrap(URLComponents(url: XCTUnwrap(request.url), resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.path, "/api/photo-backup/files")
        // A literal plus would reach the server as a space.
        XCTAssertTrue(try XCTUnwrap(components.percentEncodedQuery).contains("name=IMG%201%2B2.HEIC"))
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) })
        XCTAssertEqual(items["folder"], "Phone")
        XCTAssertEqual(items["capturedAt"], "1970-01-01T00:00:00Z")
        XCTAssertEqual(items["hideNsfw"], "false")
    }

    // MARK: Session

    @MainActor
    func testTurningOnBacksUpAndSigningOutKeepsTheChoices() async throws {
        let suite = "photo-backup-tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let service = PhotoBackupServiceStub()
        let session = PhotoBackupSession(
            source: PhotoBackupSourceStub(assets: [asset("a")]),
            configurations: PhotoBackupConfigurationStore(defaults: defaults),
            ledger: PhotoBackupLedgerStore(directory: directory))
        session.connect(account: account, service: service)

        XCTAssertTrue(session.showsTimelineCard)
        session.dismissSetup()
        XCTAssertFalse(session.showsTimelineCard)
        session.connect(account: PhotoBackupAccount(serverURL: account.serverURL, userID: UUID()), service: service)
        XCTAssertTrue(session.showsTimelineCard)
        session.connect(account: account, service: service)
        XCTAssertFalse(session.showsTimelineCard)

        await session.turnOn(configuration, isNewFolder: true)
        XCTAssertTrue(session.showsTimelineCard)
        let finished = await session.waitUntilFinished()
        XCTAssertTrue(finished)
        XCTAssertEqual(session.progress, PhotoBackupProgress(backedUp: 1, total: 1))

        session.connect(account: nil, service: nil)
        XCTAssertNil(session.configuration)
        session.connect(account: account, service: service)
        XCTAssertEqual(session.configuration, configuration)

        session.turnOff()
        session.connect(account: nil, service: nil)
        session.connect(account: account, service: service)
        XCTAssertNil(session.configuration)
    }

    private func asset(
        _ id: String, modifiedAt: Date? = nil, isVideo: Bool = false, isLivePhoto: Bool = false, isEdited: Bool = false
    ) -> PhotoBackupAsset {
        PhotoBackupAsset(
            id: id, modifiedAt: modifiedAt, isVideo: isVideo, isLivePhoto: isLivePhoto, isEdited: isEdited)
    }

    private func runner(_ service: PhotoBackupServiceStub, _ source: PhotoBackupSourceStub) -> PhotoBackupRunner {
        PhotoBackupRunner(
            account: account, service: service, source: source,
            ledger: PhotoBackupLedgerStore(directory: directory.appending(path: "ledger")),
            temporaryDirectory: directory.appending(path: "exports"), retryDelays: [.zero, .zero])
    }
}

private struct PhotoBackupSourceStub: PhotoBackupSource {
    let assets: [PhotoBackupAsset]
    var unavailable: Set<String> = []

    func access() -> PhotoLibraryAccess { .full }
    func requestAccess() async -> PhotoLibraryAccess { .full }
    func assets() async -> [PhotoBackupAsset] { assets }

    func export(
        _ asset: PhotoBackupAsset, part: PhotoBackupPart, to directory: URL
    ) async throws -> [PhotoBackupExport] {
        guard !unavailable.contains(asset.id) else { throw PhotoBackupExportError() }
        return [
            PhotoBackupExport(fileURL: directory, name: "\(asset.id).jpg", sizeBytes: 1, sha256: "", capturedAt: nil)
        ]
    }
}

private actor PhotoBackupServiceStub: PhotoBackupServicing {
    private(set) var uploaded: [String] = []
    private var stored: Set<String>
    private var uploadErrors: [String: [any Error]]

    init(stored: Set<String> = [], uploadErrors: [String: [any Error]] = [:]) {
        self.stored = stored
        self.uploadErrors = uploadErrors
    }

    func libraries() async throws -> [PhotoBackupLibrary] { [] }
    func folders(in library: PhotoBackupLibrary, path: String) async throws -> [PhotoBackupFolder] { [] }
    func createFolder(named name: String, in library: PhotoBackupLibrary) async throws -> PhotoBackupFolder {
        PhotoBackupFolder(path: name, name: name)
    }
    func verify(_ configuration: PhotoBackupConfiguration) async throws {}

    func contains(_ photo: PhotoBackupExport, configuration: PhotoBackupConfiguration) async throws -> Bool {
        stored.contains(photo.name)
    }

    func upload(
        _ photo: PhotoBackupExport, configuration: PhotoBackupConfiguration,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        if var errors = uploadErrors[photo.name], !errors.isEmpty {
            let error = errors.removeFirst()
            uploadErrors[photo.name] = errors
            throw error
        }
        uploaded.append(photo.name)
        stored.insert(photo.name)
    }
}

private actor HTTPFileUploaderSpy: HTTPFileUploading {
    private(set) var request: URLRequest?

    func upload(
        for request: URLRequest, fromFile fileURL: URL, progress: @escaping @Sendable (Double) -> Void
    ) async throws -> (Data, URLResponse) {
        self.request = request
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (Data("{}".utf8), response)
    }
}
