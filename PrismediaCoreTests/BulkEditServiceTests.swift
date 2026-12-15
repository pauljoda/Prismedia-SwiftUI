import XCTest

@testable import PrismediaCore

@MainActor
final class BulkEditServiceTests: XCTestCase {
    private let changes = BulkEditChanges(addTagIDs: [UUID()], removeTagIDs: [], markOrganized: true)

    private func service(_ loader: MockHTTPDataLoader) -> BulkEditService {
        BulkEditService(client: PrismediaAPIClient(
            serverURL: URL(string: "https://media.example.test")!, accessToken: "token", loader: loader
        ))
    }

    private func previewJSON(_ ids: [UUID]) -> String {
        let items = ids.map { id in
            #"{"entityId":"\#(id)","willChange":true,"skipped":false,"revision":"\#(id)"}"#
        }
        return #"{"items":[\#(items.joined(separator: ","))]}"#
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testPreviewDeduplicatesChunksAndRejectsIncompleteSelections() async throws {
        let ids = (0..<201).map { _ in UUID() }
        let loader = MockHTTPDataLoader(responses: [
            .json(previewJSON(Array(ids.prefix(200).reversed()))),
            .json(previewJSON([ids[200]])),
            .json(previewJSON([ids[0], ids[0]])),
        ])
        let service = service(loader)
        let preview = try await service.preview(ids: ids + ids, changes: changes)
        XCTAssertEqual(preview.items.map(\.entityID), ids)
        XCTAssertEqual(loader.requests.count, 2)
        let first = try XCTUnwrap(loader.requests.first)
        let request = try body(first)
        XCTAssertEqual(request["entityIds"] as? [String], ids.prefix(200).map(\.uuidString))
        XCTAssertEqual(request["addTagIds"] as? [String], changes.addTagIDs.map(\.uuidString))
        XCTAssertEqual(first.url?.query, "hideNsfw=true")
        do {
            _ = try await service.preview(ids: Array(ids.prefix(2)), changes: changes)
            XCTFail("A duplicate response cannot substitute for a missing item.")
        } catch BulkEditError.invalidPreview {}
        let invalid = BulkEditChanges(addTagIDs: ids, removeTagIDs: [], markOrganized: false)
        XCTAssertFalse(invalid.isValid)
        XCTAssertFalse(BulkEditChanges(addTagIDs: [ids[0]], removeTagIDs: [ids[0]], markOrganized: true).isValid)
    }

    func testLostApplyAndUndoResponsesPreservePendingTargetsAndOperationIdentity() async throws {
        let ids = [UUID(), UUID(), UUID()]
        let success = MockHTTPDataLoader.Response.json(#"{"changed":true,"skipped":false}"#)
        let interrupted = MockHTTPDataLoader.Response.json("{}", statusCode: 503)
        let loader = MockHTTPDataLoader(responses: [
            .json(previewJSON(ids)), success, interrupted,
            success, .json(#"{"changed":false,"skipped":true}"#),
            success, interrupted, success,
        ])
        let service = service(loader)
        let preview = try await service.preview(ids: ids, changes: changes)
        var batch = BulkEditBatch(preview: preview, changes: changes)
        var checkpoints: [Int] = []
        batch = await service.run(batch) { checkpoints.append($0.pendingCount) }
        XCTAssertEqual(checkpoints, [3, 2, 2])
        XCTAssertNotNil(batch.errorMessage)
        XCTAssertFalse(batch.canUndo)
        batch = await service.run(batch) { _ in }
        XCTAssertNil(batch.errorMessage)
        XCTAssertEqual(batch.changedCount, 2)
        XCTAssertEqual(batch.skippedCount, 1)
        XCTAssertTrue(batch.canUndo)
        batch.startUndo()
        batch = await service.run(batch) { _ in }
        XCTAssertTrue(batch.canRetry && batch.isUndo)
        XCTAssertEqual(batch.pendingCount, 1)
        batch = await service.run(batch) { _ in }
        XCTAssertEqual(batch.undoneCount, 2)
        XCTAssertFalse(batch.hasHistory)
        let writes = try loader.requests.dropFirst().map { try body($0) }
        XCTAssertEqual(writes.compactMap { $0["entityId"] as? String },
            [ids[0], ids[1], ids[1], ids[2], ids[0], ids[1], ids[1]].map(\.uuidString))
        for (index, write) in writes.enumerated() {
            XCTAssertEqual(write["operationId"] as? String, batch.operationID.uuidString)
            if index < 4 {
                XCTAssertEqual(write["revision"] as? String, write["entityId"] as? String)
            } else {
                XCTAssertEqual(Set(write.keys), ["entityId", "operationId"])
            }
        }
    }
}
