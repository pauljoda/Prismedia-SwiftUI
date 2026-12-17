import XCTest

@testable import PrismediaCore

@MainActor
final class VisualFilterSessionTests: XCTestCase {
    func testEditingAnInheritedFilterOnlyWritesTheChildAndRestoresItsParent() async throws {
        let id = UUID()
        let service = FilterStore()
        let session = VisualFilterSession()
        await session.load(service, for: id)
        let inherited = try XCTUnwrap(session.state?.inherited)
        XCTAssertEqual(session.applied, inherited.adjustments)

        session.enabled = false
        session.edit()
        XCTAssertEqual(session.draft, inherited.adjustments)
        session.draft.shadows = 75
        XCTAssertEqual(session.applied.shadows, 75)
        session.showingOriginal = true
        XCTAssertEqual(session.applied, .neutral)
        session.cancel()
        XCTAssertEqual(session.applied, .neutral)
        XCTAssertFalse(session.enabled)
        XCTAssertNil(session.state?.own)

        session.edit()
        session.draft.shadows = 60
        await session.save()
        XCTAssertTrue(session.enabled)
        XCTAssertEqual(session.applied.shadows, 60)
        XCTAssertEqual(session.state?.own?.entityId, id)
        XCTAssertEqual(session.state?.inherited, inherited)

        session.edit()
        session.restore()
        XCTAssertEqual(session.applied, inherited.adjustments)
        XCTAssertNotNil(session.state?.own)
        await session.save()
        XCTAssertEqual(session.applied, inherited.adjustments)
        XCTAssertNil(session.state?.own)
        let writes = await service.writes
        XCTAssertEqual(writes, [id, id])
    }

    func testFailedSaveKeepsDraftButDoesNotLeakItWhenViewerChangesSource() async {
        let service = FilterStore(offline: true)
        let session = VisualFilterSession()
        await session.load(service, for: UUID())
        session.edit()
        session.draft.warmth = 40
        await session.save()
        XCTAssertNotNil(session.failure)
        XCTAssertTrue(session.isEditing)
        XCTAssertEqual(session.applied.warmth, 40)
        await session.load(service, for: UUID())
        XCTAssertFalse(session.isEditing)
        XCTAssertNil(session.failure)
        XCTAssertEqual(session.applied.warmth, 0)
    }
}

private actor FilterStore: VisualFilterServicing {
    let offline: Bool
    private(set) var writes = [UUID]()
    private var overrides = [UUID: VisualFilterProfile]()
    private let inherited = VisualFilterProfile(
        entityId: UUID(), title: "Series", kind: .videoSeries, adjustments: .init(shadows: 20)
    )

    init(offline: Bool = false) {
        self.offline = offline
    }

    func state(for entityID: UUID) -> VisualFilterState {
        let own = overrides[entityID]
        return VisualFilterState(
            entityId: entityID, canEdit: true, own: own, inherited: inherited, effective: own ?? inherited
        )
    }

    func save(_ adjustments: VisualAdjustments, for entityID: UUID) throws -> VisualFilterState {
        if offline { throw URLError(.notConnectedToInternet) }
        writes.append(entityID)
        overrides[entityID] = VisualFilterProfile(
            entityId: entityID, title: "Episode", kind: .videoEpisode, adjustments: adjustments
        )
        return state(for: entityID)
    }

    func remove(for entityID: UUID) -> VisualFilterState {
        writes.append(entityID)
        overrides[entityID] = nil
        return state(for: entityID)
    }

    func sources(for entityID: UUID, search: String, offset: Int) -> VisualFilterSourcePage {
        .init(total: 0, items: [])
    }
}
