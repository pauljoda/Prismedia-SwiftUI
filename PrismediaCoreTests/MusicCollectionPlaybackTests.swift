import XCTest

@testable import PrismediaCore

final class MusicCollectionQueueLoaderTests: XCTestCase {
    @MainActor
    func testPlaylistRetryAfterLostAddResponseReusesCollectionAndChecksOrder() async throws {
        let first = MusicTrack(id: UUID(), title: "First")
        let second = MusicTrack(id: UUID(), title: "Second")
        let snapshot = MusicCollectionPlaybackSnapshot(sections: [
            MusicTrackSection(title: "Album", tracks: [first, second]),
            MusicTrackSection(title: "Song", tracks: [first])
        ])
        XCTAssertEqual(snapshot.playlistTracks, [first, second])
        let playlist = MusicPlaylistSnapshot(tracks: snapshot.playlistTracks)
        let save = MusicPlaylistSave()
        let writer = PlaylistRetryWriter()
        do {
            try await save.save(playlist, title: "Evening", using: writer)
            XCTFail("A transport failure must leave the save available for retry.")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .timedOut)
        }
        let firstID = try XCTUnwrap(save.collection?.id)
        try await save.save(playlist, title: "Evening", using: writer)
        let created = await writer.created
        let writes = await writer.writes
        let verified = await writer.verified
        XCTAssertEqual(created, [firstID])
        XCTAssertEqual(writes, [firstID, firstID])
        XCTAssertEqual(verified, [firstID])
    }

    func testPlaylistEditingRequiresEditableManualCollectionAndCompleteDirectOrder() async throws {
        let first = thumbnail(UUID().uuidString, .audioTrack, "One")
        let second = thumbnail(UUID().uuidString, .audioTrack, "Two")
        let collectionID = UUID()
        let loader = MusicCollectionQueueLoader(
            collectionItemsLoader: MusicCollectionItemsLoaderStub(itemsByCollection: [collectionID: [first, second]]),
            detailLoader: MusicCollectionDetailLoaderStub(detailsByID: [:])
        )
        let snapshot = try await loader.load(collectionID: collectionID)
        func editable(_ mode: CollectionMode, canEdit: Bool = true) -> Bool {
            MusicPlaylistMutation.canEdit(
                EntityCollectionConfigurationCapability(
                    isShared: false, canEdit: canEdit, mode: mode.rawValue, ruleTreeJSON: nil,
                    coverMode: PrismediaContractCodes.CollectionCoverMode.mosaic, lastRefreshedAt: nil
                ),
                snapshot: snapshot
            )
        }
        XCTAssertTrue(editable(.manual))
        XCTAssertFalse(editable(.manual, canEdit: false))
        XCTAssertFalse(editable(.dynamic))
        XCTAssertFalse(editable(.hybrid))
        XCTAssertFalse(MusicPlaylistMutation.canEdit(nil, snapshot: snapshot))

        let firstRow = UUID()
        let secondRow = UUID()
        let editor = PlaylistEditorSpy(rows: [
            CollectionItemResponse(id: firstRow, entityID: first.id, entity: first),
            CollectionItemResponse(id: secondRow, entityID: second.id, entity: second)
        ])
        let tracks = snapshot.playlistTracks
        let reversed = Array(tracks.reversed())
        let stale = try await editor.apply(.remove(first.id), collectionID: collectionID, displayed: reversed)
        XCTAssertNil(stale)
        let incomplete = try await editor.apply(.reorder([tracks[0]]), collectionID: collectionID, displayed: tracks)
        XCTAssertNil(incomplete)
        let updated = try await editor.apply(.reorder(reversed), collectionID: collectionID, displayed: tracks)
        XCTAssertEqual(updated, reversed)
        let remaining = try await editor.apply(.remove(first.id), collectionID: collectionID, displayed: reversed)
        XCTAssertEqual(remaining?.map(\.id), [second.id])
        let reorders = await editor.reorders
        let removed = await editor.removed
        XCTAssertEqual(reorders, [[secondRow, firstRow]])
        XCTAssertEqual(removed, [firstRow])
    }

    func testPlaylistGridPlaysVisibleOrderAndSkipsOverlappingTracks() async throws {
        let first = thumbnail("10000000-0000-0000-0000-000000000001", .audioTrack, "First")
        let second = thumbnail("10000000-0000-0000-0000-000000000002", .audioTrack, "Second")
        let third = thumbnail("10000000-0000-0000-0000-000000000003", .audioTrack, "Third")
        let a = UUID(), b = UUID()
        let items = MusicCollectionItemsLoaderStub(itemsByCollection: [
            a: [first, second], b: [third, second], UUID(): [first]
        ])
        let loader = MusicCollectionQueueLoader(
            collectionItemsLoader: items,
            detailLoader: MusicCollectionDetailLoaderStub(detailsByID: [:])
        )
        let snapshot = try await loader.load(collectionIDs: [b, a])
        XCTAssertEqual(snapshot.playlistTracks.map(\.id), [third.id, second.id, first.id])
    }

    func testPreservesArtistsAcrossLooseTrackAlbumAndArtistCollectionMembers() async throws {
        let looseArtist = thumbnail("01000000-0000-0000-0000-000000000001", .musicArtist, "Loose Artist")
        let looseAlbum = thumbnail(
            "01000000-0000-0000-0000-000000000002",
            .audioLibrary,
            "Loose Album",
            parent: looseArtist
        )
        let looseTrack = thumbnail(
            "01000000-0000-0000-0000-000000000003",
            .audioTrack,
            "Loose Track",
            parent: looseAlbum
        )
        let albumArtist = thumbnail("02000000-0000-0000-0000-000000000001", .musicArtist, "Album Artist")
        let album = thumbnail(
            "02000000-0000-0000-0000-000000000002",
            .audioLibrary,
            "Collection Album",
            parent: albumArtist
        )
        let albumTrack = thumbnail(
            "02000000-0000-0000-0000-000000000003",
            .audioTrack,
            "Album Track",
            parent: album
        )
        let artist = thumbnail("03000000-0000-0000-0000-000000000001", .musicArtist, "Collection Artist")
        let artistAlbum = thumbnail(
            "03000000-0000-0000-0000-000000000002",
            .audioLibrary,
            "Artist Album",
            parent: artist
        )
        let artistTrack = thumbnail(
            "03000000-0000-0000-0000-000000000003",
            .audioTrack,
            "Artist Track",
            parent: artistAlbum
        )
        let collectionID = UUID(uuidString: "04000000-0000-0000-0000-000000000001")!
        let items = MusicCollectionItemsLoaderStub(itemsByCollection: [
            collectionID: [looseTrack, album, artist]
        ])
        let details = MusicCollectionDetailLoaderStub(detailsByID: [
            looseArtist.id: detail(looseArtist),
            looseAlbum.id: detail(
                looseAlbum,
                children: [
                    EntityGroup(kind: .audioTrack, label: "Tracks", entities: [looseTrack], code: nil)
                ]),
            albumArtist.id: detail(albumArtist),
            album.id: detail(
                album,
                children: [
                    EntityGroup(kind: .audioTrack, label: "Tracks", entities: [albumTrack], code: nil)
                ]),
            artist.id: detail(
                artist,
                children: [
                    EntityGroup(kind: .audioLibrary, label: "Albums", entities: [artistAlbum], code: nil)
                ]),
            artistAlbum.id: detail(
                artistAlbum,
                children: [
                    EntityGroup(kind: .audioTrack, label: "Tracks", entities: [artistTrack], code: nil)
                ]),
        ])

        let snapshot = try await MusicCollectionQueueLoader(
            collectionItemsLoader: items,
            detailLoader: details
        ).load(collectionID: collectionID)

        XCTAssertEqual(snapshot.tracks.map(\.artist), ["Loose Artist", "Album Artist", "Collection Artist"])
        XCTAssertEqual(snapshot.tracks.map(\.album), ["Loose Album", "Collection Album", "Artist Album"])
    }

    func testExpandsEveryAudioMemberInCollectionOrderAndGroupsBySourceMember() async throws {
        let looseTrack = thumbnail("10000000-0000-0000-0000-000000000001", .audioTrack, "Loose Track")
        let album = thumbnail("20000000-0000-0000-0000-000000000001", .audioLibrary, "Album Source")
        let artist = thumbnail("30000000-0000-0000-0000-000000000001", .musicArtist, "Artist Source")
        let albumTrackOne = thumbnail("40000000-0000-0000-0000-000000000001", .audioTrack, "Album One", order: 1)
        let albumTrackTwo = thumbnail("40000000-0000-0000-0000-000000000002", .audioTrack, "Album Two", order: 2)
        let nestedAlbum = thumbnail("50000000-0000-0000-0000-000000000001", .audioLibrary, "Nested Album", order: 3)
        let nestedTrack = thumbnail("60000000-0000-0000-0000-000000000001", .audioTrack, "Nested Track", order: 1)
        let artistAlbum = thumbnail("70000000-0000-0000-0000-000000000001", .audioLibrary, "Artist Album", order: 1)
        let directArtistTrack = thumbnail(
            "70000000-0000-0000-0000-000000000002", .audioTrack, "Artist Single", order: 1)
        let artistTrack = thumbnail("80000000-0000-0000-0000-000000000001", .audioTrack, "Artist Track", order: 1)
        let collectionID = UUID(uuidString: "90000000-0000-0000-0000-000000000001")!

        let items = MusicCollectionItemsLoaderStub(itemsByCollection: [
            collectionID: [looseTrack, album, artist]
        ])
        let details = MusicCollectionDetailLoaderStub(detailsByID: [
            album.id: detail(
                album,
                children: [
                    EntityGroup(
                        kind: .audioTrack, label: "Tracks", entities: [albumTrackOne, albumTrackTwo], code: nil),
                    EntityGroup(kind: .audioLibrary, label: "Albums", entities: [nestedAlbum], code: nil),
                ]),
            nestedAlbum.id: detail(
                nestedAlbum,
                children: [
                    EntityGroup(kind: .audioTrack, label: "Tracks", entities: [nestedTrack], code: nil)
                ]),
            artist.id: detail(
                artist,
                children: [
                    EntityGroup(kind: .audioTrack, label: "Tracks", entities: [directArtistTrack], code: nil),
                    EntityGroup(kind: .audioLibrary, label: "Albums", entities: [artistAlbum], code: nil),
                ]),
            artistAlbum.id: detail(
                artistAlbum,
                children: [
                    EntityGroup(kind: .audioTrack, label: "Tracks", entities: [artistTrack], code: nil)
                ]),
        ])

        let snapshot = try await MusicCollectionQueueLoader(
            collectionItemsLoader: items,
            detailLoader: details
        ).load(collectionID: collectionID)

        XCTAssertEqual(
            snapshot.tracks.map(\.id),
            [
                looseTrack.id, albumTrackOne.id, albumTrackTwo.id, nestedTrack.id,
                directArtistTrack.id, artistTrack.id,
            ]
        )
        XCTAssertEqual(snapshot.sections.map(\.title), ["Loose Track", "Album Source", "Artist Source"])
        XCTAssertEqual(
            snapshot.sections.map { $0.tracks.map(\.id) },
            [
                [looseTrack.id],
                [albumTrackOne.id, albumTrackTwo.id, nestedTrack.id],
                [directArtistTrack.id, artistTrack.id],
            ])
    }

    func testSkipsNonAudioMembersWithoutChangingAudioOrder() async throws {
        let collectionID = UUID()
        let movie = thumbnail(UUID().uuidString, .movie, "Movie")
        let first = thumbnail(UUID().uuidString, .audioTrack, "First")
        let book = thumbnail(UUID().uuidString, .book, "Book")
        let second = thumbnail(UUID().uuidString, .audioTrack, "Second")
        let items = MusicCollectionItemsLoaderStub(itemsByCollection: [
            collectionID: [movie, first, book, second]
        ])

        let snapshot = try await MusicCollectionQueueLoader(
            collectionItemsLoader: items,
            detailLoader: MusicCollectionDetailLoaderStub(detailsByID: [:])
        ).load(collectionID: collectionID)

        XCTAssertEqual(snapshot.tracks.map(\.id), [first.id, second.id])
        XCTAssertEqual(snapshot.sections.map(\.title), ["First", "Second"])
        XCTAssertFalse(snapshot.hasDirectTrackOrder)
    }

    func testFiltersWantedTracksFromLooseAlbumAndArtistCollectionMembers() async throws {
        let collectionID = UUID()
        let loosePlayable = thumbnail(UUID().uuidString, .audioTrack, "Loose Playable")
        let looseWanted = thumbnail(UUID().uuidString, .audioTrack, "Loose Wanted", isWanted: true)
        let album = thumbnail(UUID().uuidString, .audioLibrary, "Album")
        let albumPlayable = thumbnail(UUID().uuidString, .audioTrack, "Album Playable", order: 1)
        let albumWanted = thumbnail(UUID().uuidString, .audioTrack, "Album Wanted", order: 2, isWanted: true)
        let artist = thumbnail(UUID().uuidString, .musicArtist, "Artist")
        let artistPlayable = thumbnail(UUID().uuidString, .audioTrack, "Artist Playable", order: 1)
        let artistWanted = thumbnail(UUID().uuidString, .audioTrack, "Artist Wanted", order: 2, isWanted: true)
        let items = MusicCollectionItemsLoaderStub(itemsByCollection: [
            collectionID: [loosePlayable, looseWanted, album, artist]
        ])
        let details = MusicCollectionDetailLoaderStub(detailsByID: [
            album.id: detail(
                album,
                children: [
                    EntityGroup(
                        kind: .audioTrack,
                        label: "Tracks",
                        entities: [albumPlayable, albumWanted],
                        code: nil
                    )
                ]
            ),
            artist.id: detail(
                artist,
                children: [
                    EntityGroup(
                        kind: .audioTrack,
                        label: "Tracks",
                        entities: [artistPlayable, artistWanted],
                        code: nil
                    )
                ]
            ),
        ])

        let snapshot = try await MusicCollectionQueueLoader(
            collectionItemsLoader: items,
            detailLoader: details
        ).load(collectionID: collectionID)

        XCTAssertEqual(
            snapshot.tracks.map(\.id),
            [loosePlayable.id, albumPlayable.id, artistPlayable.id]
        )
        XCTAssertFalse(snapshot.tracks.contains { $0.isWanted })
    }

    private func thumbnail(
        _ id: String,
        _ kind: EntityKind,
        _ title: String,
        order: Int? = nil,
        parent: EntityThumbnail? = nil,
        isWanted: Bool = false
    ) -> EntityThumbnail {
        EntityThumbnail(
            id: UUID(uuidString: id)!,
            kind: kind,
            title: title,
            parentEntityID: parent?.id,
            parentKind: parent?.kind,
            sortOrder: order,
            isWanted: isWanted
        )
    }

    private func detail(_ thumbnail: EntityThumbnail, children: [EntityGroup] = []) -> EntityDetail {
        EntityDetail(
            id: thumbnail.id,
            kind: thumbnail.kind,
            title: thumbnail.title,
            parentEntityID: thumbnail.parentEntityID,
            sortOrder: thumbnail.sortOrder,
            hasSourceMedia: false,
            capabilities: [],
            childrenByKind: children,
            relationships: []
        )
    }
}

final class MusicCollectionCatalogLoaderTests: XCTestCase {
    func testReturnsOnlyCollectionsWithAudioCapableMembersInCatalogOrder() async throws {
        let videoCollection = EntityThumbnail(id: UUID(), kind: .collection, title: "Video")
        let albumCollection = EntityThumbnail(id: UUID(), kind: .collection, title: "Albums")
        let artistCollection = EntityThumbnail(id: UUID(), kind: .collection, title: "Artists")
        let catalog = MusicCollectionCatalogPageLoaderStub(items: [
            videoCollection, albumCollection, artistCollection,
        ])
        let items = MusicCollectionItemsLoaderStub(itemsByCollection: [
            videoCollection.id: [EntityThumbnail(id: UUID(), kind: .movie, title: "Movie")],
            albumCollection.id: [EntityThumbnail(id: UUID(), kind: .audioLibrary, title: "Album")],
            artistCollection.id: [EntityThumbnail(id: UUID(), kind: .musicArtist, title: "Artist")],
        ])
        let loader = MusicCollectionCatalogLoader(
            catalogLoader: catalog,
            collectionItemsLoader: items,
            membershipConcurrency: 2
        )

        let response = try await loader.load(
            query: EntityListQuery(kind: .collection, sort: PrismediaContractCodes.EntityListSort.dateAdded),
            limit: 48,
            search: nil,
            cursor: nil
        )

        XCTAssertEqual(response.items.map(\.id), [albumCollection.id, artistCollection.id])
        XCTAssertEqual(response.totalCount, 2)
        XCTAssertNil(response.nextCursor)
        let requestedIDs = await items.requestedCollectionIDs()
        XCTAssertEqual(Set(requestedIDs), Set([videoCollection.id, albumCollection.id, artistCollection.id]))
    }
}

private actor MusicCollectionItemsLoaderStub: CollectionItemsLoading {
    private let itemsByCollection: [UUID: [EntityThumbnail]]
    private var requestedIDs: [UUID] = []

    init(itemsByCollection: [UUID: [EntityThumbnail]]) {
        self.itemsByCollection = itemsByCollection
    }

    func loadCollectionItems(collectionID: UUID) async throws -> [EntityThumbnail] {
        requestedIDs.append(collectionID)
        return itemsByCollection[collectionID, default: []]
    }

    func requestedCollectionIDs() -> [UUID] { requestedIDs }
}

private actor MusicCollectionDetailLoaderStub: EntityDetailLoading {
    private let detailsByID: [UUID: EntityDetail]

    init(detailsByID: [UUID: EntityDetail]) {
        self.detailsByID = detailsByID
    }

    func loadEntity(id: UUID) async throws -> EntityDetail {
        guard let detail = detailsByID[id] else { throw MusicCollectionTestError.missingDetail }
        return detail
    }
}

private struct MusicCollectionCatalogPageLoaderStub: EntityGridLoading {
    let items: [EntityThumbnail]
    let allowsNsfwContent = false

    func load(
        query: EntityListQuery,
        limit: Int,
        search: String?,
        cursor: String?
    ) async throws -> EntityListResponse {
        EntityListResponse(items: items, totalCount: items.count)
    }
}

private enum MusicCollectionTestError: Error {
    case missingDetail
}

private actor PlaylistRetryWriter: MusicPlaylistWriting {
    var created: [UUID] = []
    var writes: [UUID] = []
    var verified: [UUID] = []
    private var items: [CollectionEntityReference] = []

    func createCollection(from draft: CollectionDraft) async throws -> EntityThumbnail {
        let id = UUID()
        created.append(id)
        return EntityThumbnail(id: id, kind: .collection, title: draft.trimmedTitle)
    }

    func addToCollection(collectionID: UUID, items: [CollectionEntityReference]) async throws -> Int {
        writes.append(collectionID)
        if writes.count == 1 {
            self.items = items
            throw URLError(.timedOut)
        }
        return 0
    }

    func fetchCollectionItems(collectionID: UUID) async throws -> [EntityThumbnail] {
        verified.append(collectionID)
        return items.map { EntityThumbnail(id: $0.entityID, kind: $0.entityType, title: "Saved") }
    }
}

private actor PlaylistEditorSpy: MusicPlaylistEditing {
    var rows: [CollectionItemResponse]
    var reorders: [[UUID]] = []
    var removed: [UUID] = []

    init(rows: [CollectionItemResponse]) { self.rows = rows }

    func collectionMembership(collectionID: UUID) async throws -> CollectionItemsResponse {
        CollectionItemsResponse(items: rows)
    }

    func reorderPlaylist(collectionID: UUID, memberIDs: [UUID]) async throws -> Bool {
        reorders.append(memberIDs)
        rows = memberIDs.compactMap { id in rows.first { $0.id == id } }
        return true
    }

    func removeCollectionItem(collectionID: UUID, itemID: UUID) async throws -> Bool {
        removed.append(itemID)
        return true
    }
}
