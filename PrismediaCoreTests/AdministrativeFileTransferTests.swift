import Foundation
import XCTest

@testable import PrismediaCore

final class AdministrativeFileTransferTests: XCTestCase {
    @MainActor
    func testUploadCancelledBeforeStartingDoesNotSendFiles() async {
        let service = FileTransferServiceStub()
        let selected = items
        let root = rootID
        let operation = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await FileUploadUseCase(service: service).upload(selected, rootID: root, targetPath: "") { _ in }
        }
        let result = await operation.value
        XCTAssertTrue(result.isCancelled)
        XCTAssertTrue(result.successfulPaths.isEmpty)
        let calls = await service.uploadCalls
        XCTAssertEqual(calls, 0)
    }
    @MainActor
    func testCancelledUploadPreservesConfirmedFilesAndDoesNotTryRemainingItems() async {
        for cancellation: any Error in [CancellationError(), URLError(.cancelled)] {
            let service = FileTransferServiceStub()
            await service.failUpload(at: 1, error: cancellation)
            let result = await FileUploadUseCase(service: service).upload(items, rootID: rootID, targetPath: "") { _ in
            }
            XCTAssertTrue(result.isCancelled)
            XCTAssertEqual(result.successfulPaths, ["one.txt"])
            XCTAssertTrue(result.failures.isEmpty)
            let calls = await service.uploadCalls
            XCTAssertEqual(calls, 2)
        }
    }

    @MainActor
    func testUploadFailureRemainsDistinctFromCancellationAndKeepsLaterSuccesses() async {
        let service = FileTransferServiceStub()
        await service.failUpload(at: 1, error: URLError(.cannotConnectToHost))
        let result = await FileUploadUseCase(service: service).upload(items, rootID: rootID, targetPath: "") { _ in }
        XCTAssertFalse(result.isCancelled)
        XCTAssertEqual(result.successfulPaths, ["one.txt", "three.txt"])
        XCTAssertEqual(result.failures.map(\.relativePath), ["two.txt"])
    }

    @MainActor
    func testReviewPrecedesWritesAndRetryKeepsOnlyFailedFileAndOriginalFolder() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let urls = try items.map { item in
            let file = folder.appending(path: item.relativePath)
            try Data("test".utf8).write(to: file)
            return file
        }
        let service = FileTransferServiceStub()
        await service.failUpload(at: 1, error: URLError(.cannotConnectToHost))
        let destination = AdministrativeFileLocation(rootID: rootID, rootLabel: "Books", path: "Imports/Today")
        let session = AdministrativeFileTransferSession(request: .upload(urls, destination), service: service)
        await session.run()
        XCTAssertEqual(session.phase, .review)
        let calls = await service.uploadCalls
        XCTAssertEqual(calls, 0)
        await session.run()
        XCTAssertEqual(session.phase, .failed)
        XCTAssertEqual(session.pendingUploads.map(\.relativePath), ["two.txt"])
        await session.run()
        XCTAssertEqual(session.phase, .completed)
        XCTAssertEqual(session.uploadResult?.successfulPaths, ["one.txt", "three.txt", "two.txt"])
        let targets = await service.targets
        XCTAssertEqual(targets, ["one.txt", "two.txt", "three.txt", "two.txt"].map { "Imports/Today/\($0)" })
    }

    func testUploadPlanSkipsBothAmbiguousNamesAndExistingFiles() throws {
        let plan = try AdministrativeFileUploadPlan(selection: items + [items[0]], existingNames: ["two.txt"])
        XCTAssertEqual(plan.items.map(\.relativePath), ["three.txt"])
        XCTAssertEqual(plan.skippedPaths, ["one.txt", "two.txt"])
    }

    func testDestinationChecksReadOnlyRootsAndNestedUploadConflicts() async throws {
        let root = """
            {"roots":[{"id":"\(rootID)","label":"Books","path":"/books","enabled":true,"isReadOnly":true}]}
            """
        let children = """
            {"rootId":"\(rootID)","path":"","entries":[
                {"rootId":"\(rootID)","path":"Books","name":"Books","kind":"directory"}
            ]}
            """
        let nested = """
            {"rootId":"\(rootID)","path":"Books","entries":[
                {"rootId":"\(rootID)","path":"Books/A.pdf","name":"A.pdf","kind":"file","sizeBytes":"1024"}
            ]}
            """
        let loader = MockHTTPDataLoader(responses: [
            .json(root), .json(root.replacingOccurrences(of: "\"isReadOnly\":true", with: "\"isReadOnly\":false")),
            .json(children), .json(nested),
        ])
        let service = FileAdministrationService(client: PrismediaAPIClient(
            serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: loader))
        let location = AdministrativeFileLocation(rootID: rootID, rootLabel: "Books", path: "")
        let selection = ["Books/A.pdf", "Books/B.pdf"].map {
            AdministrativeFileUploadItem(localURL: URL(fileURLWithPath: "/fixture/" + $0), relativePath: $0)
        }
        do {
            _ = try await service.uploadConflicts(for: selection, at: location)
            XCTFail("Read-only destinations must reject transfers.")
        } catch {
            XCTAssertEqual(error as? AdministrativeFileValidationError, .destinationUnavailable)
        }
        XCTAssertEqual(loader.requests.count, 1)
        let conflicts = try await service.uploadConflicts(for: selection, at: location)
        XCTAssertEqual(conflicts, ["Books/A.pdf"])
        XCTAssertTrue(loader.requests.allSatisfy { $0.httpMethod == "GET" })
    }

    func testUploadStreamsFileAndDestinationFieldsTogether() async throws {
        let server = try await LoopbackUploadServer.start(responseJSON: #"{"scansQueued":1}"#)
        defer { server.stop() }
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("Fixture content".utf8).write(to: file)
        let service = FileAdministrationService(client: PrismediaAPIClient(serverURL: server.url, accessToken: "token"))
        let result = try await service.upload(
            item: .init(localURL: file, relativePath: "Nested/test.txt"), rootID: rootID, targetPath: "Imports")
        XCTAssertEqual(result.scansQueued, 1)
        let head = try XCTUnwrap(server.requestHead)
        XCTAssertTrue(head.hasPrefix("POST /api/files/upload HTTP/1.1"))
        let body = String(decoding: server.requestBody, as: UTF8.self)
        XCTAssertTrue(body.contains("name=\"rootId\"\r\n\r\n\(rootID.uuidString.lowercased())\r\n"))
        XCTAssertTrue(body.contains("name=\"targetPath\"\r\n\r\nImports\r\n"))
        XCTAssertTrue(body.contains("name=\"relativePaths\"\r\n\r\nNested/test.txt\r\n"))
        XCTAssertTrue(body.contains("name=\"files\"; filename="))
        XCTAssertTrue(body.contains("\r\n\r\nFixture content\r\n"))
    }

    @MainActor
    func testCancelledSessionDoesNotStartWork() async {
        let service = FileTransferServiceStub()
        let session = AdministrativeFileTransferSession(request: .download(entry), service: service)
        session.cancel()
        await session.run()
        XCTAssertEqual(session.phase, .cancelled)
        XCTAssertFalse(session.isWorking)
        XCTAssertFalse(session.isCancelling)
        let calls = await service.downloadCalls
        XCTAssertEqual(calls, 0)
    }

    @MainActor
    func testCancelledDownloadDiscardsLateResponseAndExcludesDuplicateRequests() async {
        let service = FileTransferServiceStub()
        await service.holdDownload()
        let session = AdministrativeFileTransferSession(request: .download(entry), service: service)
        let operation = Task { await session.run() }
        while !(await service.isDownloadHeld) { await Task.yield() }
        await session.run()
        session.cancel()
        await service.finishDownload()
        await operation.value
        XCTAssertEqual(session.phase, .cancelled)
        XCTAssertFalse(session.isCancelling)
        XCTAssertNil(session.download)
        XCTAssertNil(session.errorMessage)
        let calls = await service.downloadCalls
        let discarded = await service.discardedDownloads
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(discarded.count, 1)
    }

    @MainActor
    func testReadyDownloadIsRetainedUntilPresentationClosesThenDiscardedOnce() async {
        let service = FileTransferServiceStub()
        let session = AdministrativeFileTransferSession(request: .download(entry), service: service)
        await session.run()
        XCTAssertEqual(session.phase, .ready)
        XCTAssertNotNil(session.download)
        await session.close()
        await session.close()
        XCTAssertNil(session.download)
        let discarded = await service.discardedDownloads
        XCTAssertEqual(discarded.count, 1)
    }

    @MainActor
    func testDownloadFailureCanRetryAndCancellationIsNotAnError() async {
        let service = FileTransferServiceStub()
        await service.failDownload(URLError(.notConnectedToInternet))
        let session = AdministrativeFileTransferSession(request: .download(entry), service: service)
        await session.run()
        XCTAssertEqual(session.phase, .failed)
        XCTAssertNotNil(session.errorMessage)
        await service.failDownload(nil)
        await session.run()
        XCTAssertEqual(session.phase, .ready)
        XCTAssertNil(session.errorMessage)
        await session.close()
        await service.failDownload(URLError(.cancelled))
        let cancelled = AdministrativeFileTransferSession(request: .download(entry), service: service)
        await cancelled.run()
        XCTAssertEqual(cancelled.phase, .cancelled)
        XCTAssertNil(cancelled.errorMessage)
    }

    func testDownloadStorageOnlyDiscardsItsOwnTemporaryDirectory() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = AdministrativeDownloadStorage(directory: directory)
        let download = try storage.store(Data("test".utf8), suggestedName: "example.txt")
        XCTAssertEqual(try Data(contentsOf: download.localURL), Data("test".utf8))
        try storage.discard(download)
        XCTAssertFalse(FileManager.default.fileExists(atPath: download.localURL.deletingLastPathComponent().path))
        let outside = directory.appending(path: "keep.txt")
        try Data("keep".utf8).write(to: outside)
        XCTAssertThrowsError(try storage.discard(.init(localURL: outside, suggestedFileName: "keep.txt")))
        XCTAssertEqual(try Data(contentsOf: outside), Data("keep".utf8))
    }

    private let rootID = UUID()
    private var entry: AdministrativeFileEntry {
        .init(
            rootID: rootID, path: "example.txt", name: "example.txt", kind: "file",
            sizeBytes: 4, mimeType: "text/plain", modifiedAt: nil, excluded: false)
    }
    private var items: [AdministrativeFileUploadItem] {
        ["one.txt", "two.txt", "three.txt"].map {
            .init(localURL: URL(fileURLWithPath: "/fixture/" + $0), relativePath: $0)
        }
    }
}

private actor FileTransferServiceStub: FileTransferServicing {
    private(set) var uploadCalls = 0
    private(set) var targets: [String] = []
    private(set) var downloadCalls = 0
    private(set) var discardedDownloads: [AdministrativeDownloadedFile] = []
    private var uploadFailure: (Int, any Error)?
    private var downloadError: (any Error)?
    private var shouldHoldDownload = false
    private var continuation: CheckedContinuation<AdministrativeDownloadedFile, any Error>?
    var isDownloadHeld: Bool { continuation != nil }

    func failUpload(at index: Int, error: any Error) { uploadFailure = (index, error) }
    func failDownload(_ error: (any Error)?) { downloadError = error }
    func holdDownload() { shouldHoldDownload = true }
    func finishDownload() {
        continuation?.resume(returning: file)
        continuation = nil
    }
    func upload(item: AdministrativeFileUploadItem, rootID: UUID, targetPath: String) async throws
        -> AdministrativeFileOperationResponse
    {
        let index = uploadCalls
        uploadCalls += 1
        targets.append(targetPath + "/" + item.relativePath)
        if let (failureIndex, error) = uploadFailure, index == failureIndex { throw error }
        return .init(scansQueued: 1)
    }
    func downloadFile(rootID: UUID, path: String) async throws -> AdministrativeDownloadedFile {
        downloadCalls += 1
        if let downloadError { throw downloadError }
        if shouldHoldDownload {
            return try await withCheckedThrowingContinuation { continuation = $0 }
        }
        return file
    }
    func discardDownload(_ downloaded: AdministrativeDownloadedFile) async throws {
        discardedDownloads.append(downloaded)
    }
    func prepareArchive(rootID: UUID, path: String) async throws -> AdministrativeFileArchivePreparation {
        .init(
            id: UUID(), fileName: "folder.zip", ready: true, progressPercent: 100,
            processedFiles: 1, totalFiles: 1, error: nil)
    }
    func archiveStatus(id: UUID) async throws -> AdministrativeFileArchivePreparation {
        try await prepareArchive(rootID: UUID(), path: "")
    }
    func downloadArchive(_ preparation: AdministrativeFileArchivePreparation) async throws
        -> AdministrativeDownloadedFile
    { file }
    private var file: AdministrativeDownloadedFile {
        .init(localURL: URL(fileURLWithPath: "/fixture/example.txt"), suggestedFileName: "example.txt")
    }
}
