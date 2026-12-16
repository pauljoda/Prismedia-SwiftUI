import XCTest

@testable import PrismediaCore

final class EntityDomainModelsTests: XCTestCase {
    func testProposalTargetKindsUseCanonicalEntityKinds() {
        XCTAssertEqual(EntityKind.videoEpisode.rawValue, "video-episode")
        XCTAssertEqual(EntityKind.movie.rawValue, "movie")
    }

    func testThumbnailArtworkUsesCanonicalAspectRatios() {
        let cases: [(EntityKind, Double)] = [
            (.audioLibrary, 1),
            (.movie, 2.0 / 3.0),
            (.person, 4.0 / 5.0),
            (.collection, 1),
            (.video, 16.0 / 9.0),
            (.studio, 16.0 / 9.0),
        ]

        for (kind, expectedAspectRatio) in cases {
            let thumbnail = EntityThumbnail(
                id: UUID(),
                kind: kind,
                title: kind.rawValue
            )

            XCTAssertEqual(
                thumbnail.thumbnailArtworkPresentation.aspectRatio,
                expectedAspectRatio,
                accuracy: 0.000_001,
                "Unexpected compact artwork aspect ratio for \(kind.rawValue)"
            )
        }
    }

    func testMovieUsesItsOwnPosterArtworkGeometry() {
        let thumbnail = EntityThumbnail(
            id: UUID(),
            kind: .movie,
            title: "Movie"
        )

        XCTAssertEqual(
            thumbnail.thumbnailArtworkPresentation.aspectRatio,
            EntityKind.movie.thumbnailAspectRatio,
            accuracy: 0.000_001
        )
    }

    func testStudioArtworkUsesOriginalBrandPlateContract() {
        let thumbnail = EntityThumbnail(
            id: UUID(),
            kind: .studio,
            title: "Studio",
            coverURL: "/assets/studios/logo.svg",
            coverThumbURL: "/assets/grid-thumbs/studio.jpg",
            coverThumb2xURL: "/assets/grid-thumbs/studio@2x.jpg"
        )

        XCTAssertEqual(thumbnail.thumbnailArtworkPresentation.surface, .brandPlate)
        XCTAssertEqual(thumbnail.thumbnailArtworkPresentation.contentMode, .fit)
        XCTAssertEqual(thumbnail.bestCoverPath, "/assets/studios/logo.svg")
    }

    func testPlainArtworkStillPrefersDensitySpecificGridVariant() {
        let thumbnail = EntityThumbnail(
            id: UUID(),
            kind: .video,
            title: "Video",
            coverURL: "/assets/videos/cover.png",
            coverThumbURL: "/assets/grid-thumbs/video.jpg",
            coverThumb2xURL: "/assets/grid-thumbs/video@2x.jpg"
        )

        XCTAssertEqual(thumbnail.thumbnailArtworkPresentation.surface, .plain)
        XCTAssertEqual(thumbnail.bestCoverPath, "/assets/grid-thumbs/video@2x.jpg")
    }

    func testBookReaderMetadataIsCapabilityBacked() throws {
        let json = """
            {
              "id": "11111111-1111-1111-1111-111111111111",
              "kind": "book",
              "title": "Native Book",
              "capabilities": [
                { "kind": "book-metadata", "bookType": "novel", "format": "epub" },
                { "kind": "cover-selection", "entityId": "22222222-2222-2222-2222-222222222222" }
              ],
              "childrenByKind": [],
              "relationships": []
            }
            """

        let detail = try PrismediaJSON.decoder().decode(EntityDetail.self, from: Data(json.utf8))

        XCTAssertEqual(detail.bookType, "novel")
        XCTAssertEqual(detail.bookFormat, .epub)
        XCTAssertEqual(detail.selectedCoverEntityID, UUID(uuidString: "22222222-2222-2222-2222-222222222222"))
    }

    func testKindSpecificCapabilityWireShapesDecode() throws {
        let cases: [(json: String, matches: (EntityCapability) -> Bool)] = [
            (#"{"kind":"acquisition-attribution","items":[{"operationId":"11111111-1111-1111-1111-111111111111","acceptedAt":"2026-09-23T19:43:26Z","attribution":{"sourceUrl":"https://archive.org/details/book","creator":"Library","credit":"Courtesy of Library","licenseName":"Public Domain","licenseUrl":null,"usageTerms":null,"attributionRequired":false}}],"unavailable":false}"#, {
                if case .acquisitionAttribution(let value) = $0 {
                    return value.items.first?.attribution.sourceURL == "https://archive.org/details/book"
                        && value.items.first?.attribution.attributionRequired == false
                }
                return false
            }),
            (#"{"kind":"book-metadata","bookType":"novel","format":"epub"}"#, {
                if case .bookMetadata(let value) = $0 { return value.format == .epub }
                return false
            }),
            (#"{"kind":"collection-configuration","isShared":true,"canEdit":false,"mode":"manual","ruleTreeJson":null,"coverMode":"auto","lastRefreshedAt":null}"#, {
                if case .collectionConfiguration(let value) = $0 { return value.isShared && !value.canEdit }
                return false
            }),
            (#"{"kind":"cover-selection","entityId":"22222222-2222-2222-2222-222222222222"}"#, {
                if case .coverSelection(let value) = $0 { return value.entityID != nil }
                return false
            }),
            (#"{"kind":"credits","items":[{"personId":"22222222-2222-2222-2222-222222222222","role":"actor","character":"Lead","roles":["actor"],"characters":["Lead"]}]}"#, {
                if case .credits(let value) = $0 { return value.items.first?.character == "Lead" }
                return false
            }),
            (#"{"kind":"embedded-audio-metadata","artist":"Artist","album":"Album"}"#, {
                if case .embeddedAudioMetadata(let value) = $0 { return value.album == "Album" }
                return false
            }),
            (#"{"kind":"external-library-provenance","connectionId":"11111111-1111-1111-1111-111111111111","connectionName":"Books","pluginId":"lazylibrarian","libraryRootId":"22222222-2222-2222-2222-222222222222","libraryLabel":"Audiobooks","bookRenditions":[{"rendition":"audiobook","connectionId":"11111111-1111-1111-1111-111111111111","connectionName":"Books","pluginId":"lazylibrarian","libraryRootId":"22222222-2222-2222-2222-222222222222","libraryLabel":"Audiobooks","holding":{"holdingId":"33333333-3333-3333-3333-333333333333","item":{"entityKind":"book","remoteId":"work-id","expectedExternalIds":{"openlibrary":"OL1W"},"bookRendition":"audiobook"},"status":"tracking"},"request":{"requestId":"44444444-4444-4444-4444-444444444444","phase":"awaiting-files","updatedAt":"2026-09-23T19:43:26Z","problem":null}}]}"#, {
                if case .externalLibraryProvenance(let value) = $0 {
                    return value.bookRenditions?.first?.rendition == .audiobook
                        && value.bookRenditions?.first?.holding.item.entityKind == .book
                        && value.bookRenditions?.first?.request.phase == .awaitingFiles
                }
                return false
            }),
            (#"{"kind":"gallery-metadata","galleryType":"images"}"#, {
                if case .galleryMetadata(let value) = $0 { return value.galleryType == "images" }
                return false
            }),
            (#"{"kind":"playable-video"}"#, {
                if case .playableVideo = $0 { return true }
                return false
            }),
            (#"{"kind":"person-profile","disambiguation":"Writer","gender":null,"country":null,"ethnicity":null,"eyeColor":null,"hairColor":null,"height":null,"weight":null,"measurements":null,"tattoos":null,"piercings":null}"#, {
                if case .personProfile(let value) = $0 { return value.disambiguation == "Writer" }
                return false
            }),
            (#"{"kind":"series-metadata","status":"continuing"}"#, {
                if case .seriesMetadata(let value) = $0 { return value.status == "continuing" }
                return false
            }),
            (#"{"kind":"subtitles","items":[],"extractedAt":"2026-07-30T12:00:00Z"}"#, {
                if case .subtitles(let value) = $0 { return value.extractedAt == "2026-07-30T12:00:00Z" }
                return false
            }),
            (#"{"kind":"tag-policy","ignoreAutoTag":true}"#, {
                if case .tagPolicy(let value) = $0 { return value.ignoreAutoTag }
                return false
            }),
        ]

        for testCase in cases {
            let capability = try PrismediaJSON.decoder().decode(
                EntityCapability.self,
                from: Data(testCase.json.utf8)
            )
            XCTAssertTrue(testCase.matches(capability), "Did not decode \(testCase.json)")
        }
    }

    func testThumbnailDecodesNativeStateAndPrefersDoubleDensityArtwork() throws {
        let entityID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let parentID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let data = Data(
            """
            {
              "id": "\(entityID.uuidString)",
              "kind": "book-volume",
              "title": "Volume Two",
              "parentEntityId": "\(parentID.uuidString)",
              "parentKind": "book",
              "coverUrl": "/assets/original.jpg",
              "coverThumbUrl": "/assets/480.jpg",
              "coverThumb2xUrl": "/assets/960.jpg",
              "isWanted": true,
              "hasSourceMedia": false,
              "latestAcquisitionStatus": "downloading",
              "acquisitionStatuses": ["searching", "downloading"],
              "wantedStatus": "downloading",
              "createdAt": "2025-01-02T03:04:05.123Z",
              "rating": "4",
              "progress": "0.5",
              "resumeSeconds": "125.5",
              "accessCount": "2"
            }
            """.utf8)

        let thumbnail = try PrismediaJSON.decoder().decode(EntityThumbnail.self, from: data)

        XCTAssertEqual(thumbnail.bestCoverPath, "/assets/960.jpg")
        XCTAssertTrue(thumbnail.isWanted)
        XCTAssertFalse(thumbnail.hasSourceMedia)
        XCTAssertEqual(thumbnail.latestAcquisitionStatus?.rawValue, "downloading")
        XCTAssertEqual(thumbnail.acquisitionStatuses.map(\.rawValue), ["searching", "downloading"])
        XCTAssertEqual(thumbnail.wantedStatus?.rawValue, "downloading")
        let expectedCreatedAt = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2025-01-02T03:04:05Z")
        )
        XCTAssertEqual(
            try XCTUnwrap(thumbnail.createdAt).timeIntervalSince(expectedCreatedAt),
            0.123,
            accuracy: 0.001
        )
        XCTAssertEqual(thumbnail.rating, 4)
        XCTAssertEqual(thumbnail.progress, 0.5)
        XCTAssertEqual(thumbnail.resumeSeconds, 125.5)
        XCTAssertEqual(thumbnail.accessCount, 2)

        let link = EntityLink(thumbnail: thumbnail)
        XCTAssertEqual(link.entityID, entityID)
        XCTAssertEqual(link.kind, .bookVolume)
        XCTAssertEqual(link.parentEntityID, parentID)
        XCTAssertEqual(link.parentKind, .book)
    }

    func testDetailDecodesKnownGroupsAndCapabilities() throws {
        let data = Data(
            """
            {
              "id": "11111111-1111-1111-1111-111111111111",
              "kind": "video",
              "title": "Pilot",
              "parentEntityId": null,
              "sortOrder": "1",
              "hasSourceMedia": true,
              "capabilities": [
                { "kind": "description", "value": "The beginning." },
                {
                  "kind": "images",
                  "supportedKinds": ["poster", "backdrop"],
                  "items": [{ "kind": "poster", "path": "/assets/poster.jpg", "mimeType": "image/jpeg" }],
                  "thumbnailUrl": "/assets/480.jpg",
                  "thumbnail2xUrl": "/assets/960.jpg",
                  "coverUrl": "/assets/poster.jpg"
                },
                { "kind": "rating", "value": "4" }
              ],
              "childrenByKind": [
                {
                  "kind": "video",
                  "label": "Episodes",
                  "entities": [{
                    "id": "22222222-2222-2222-2222-222222222222",
                    "kind": "video",
                    "title": "Episode Two"
                  }]
                }
              ],
              "relationships": []
            }
            """.utf8)

        let detail = try PrismediaJSON.decoder().decode(EntityDetail.self, from: data)

        XCTAssertEqual(detail.sortOrder, 1)
        XCTAssertTrue(detail.hasSourceMedia)
        XCTAssertEqual(detail.childrenByKind.first?.entities.first?.title, "Episode Two")

        guard case .description(let description) = detail.capabilities[0] else {
            return XCTFail("Expected a description capability")
        }
        XCTAssertEqual(description.value, "The beginning.")

        guard case .images(let images) = detail.capabilities[1] else {
            return XCTFail("Expected an images capability")
        }
        XCTAssertEqual(images.thumbnail2xURL, "/assets/960.jpg")
        XCTAssertEqual(images.items.first?.kind, "poster")

        guard case .rating(let rating) = detail.capabilities[2] else {
            return XCTFail("Expected a rating capability")
        }
        XCTAssertEqual(rating.value, 4)
    }

    func testDetailRetainsUnknownCapabilityPayloads() throws {
        let data = Data(
            """
            {
              "id": "11111111-1111-1111-1111-111111111111",
              "kind": "video",
              "title": "Future Video",
              "parentEntityId": null,
              "sortOrder": null,
              "capabilities": [{
                "kind": "future-vision",
                "enabled": true,
                "profile": { "name": "cinema", "level": 3 }
              }],
              "childrenByKind": [],
              "relationships": []
            }
            """.utf8)

        let detail = try PrismediaJSON.decoder().decode(EntityDetail.self, from: data)

        guard case .unknown(let capability) = detail.capabilities.first else {
            return XCTFail("Expected an unknown capability")
        }
        XCTAssertEqual(capability.kind, "future-vision")
        XCTAssertEqual(capability.fields["enabled"], .bool(true))
        XCTAssertEqual(
            capability.fields["profile"],
            .object(["name": .string("cinema"), "level": .integer(3)])
        )
    }

    func testDetailProvidesTypedCapabilityAccessWithoutDiscardingUnknownCapabilities() throws {
        let data = Data(
            """
            {
              "id": "11111111-1111-1111-1111-111111111111",
              "kind": "book",
              "title": "Future Book",
              "capabilities": [
                {
                  "kind": "images",
                  "supportedKinds": ["cover"],
                  "items": [{ "kind": "cover", "path": "/assets/cover.jpg" }]
                },
                { "kind": "future-reading-mode", "mode": "spatial" },
                { "kind": "progress", "unit": "page", "index": 3, "total": 10 }
              ],
              "childrenByKind": [],
              "relationships": []
            }
            """.utf8)

        let detail = try PrismediaJSON.decoder().decode(EntityDetail.self, from: data)

        XCTAssertEqual(detail.capability(EntityImagesCapability.self)?.items.first?.path, "/assets/cover.jpg")
        XCTAssertEqual(detail.capability(EntityProgressCapability.self)?.index, 3)
        XCTAssertNil(detail.capability(EntityItemsCapability<EntityFile>.self))
        XCTAssertEqual(detail.capabilities.count, 3)
        guard case .unknown(let unknown) = detail.capabilities[1] else {
            return XCTFail("Expected the unknown capability to remain in its original position")
        }
        XCTAssertEqual(unknown.kind, "future-reading-mode")
    }

    func testMovieLinksDirectlyToItsOwnDetail() {
        let movieID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let thumbnail = EntityThumbnail(
            id: movieID,
            kind: .movie,
            title: "Movie",
            progress: 0.25,
            resumeSeconds: 50
        )

        let link = EntityLink(thumbnail: thumbnail)

        XCTAssertEqual(link.entityID, movieID)
        XCTAssertEqual(link.kind, .movie)
        XCTAssertNil(link.parentEntityID)
        XCTAssertNil(link.parentKind)
        XCTAssertEqual(link.thumbnailPreview?.progress, 0.25)
        XCTAssertEqual(link.thumbnailPreview?.resumeSeconds, 50)
    }

    func testEpisodePlaybackLinksDirectlyAndPreservesItsParentContext() {
        let seasonID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let episodeID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let thumbnail = EntityThumbnail(
            id: episodeID,
            kind: .videoEpisode,
            title: "Episode Seven",
            parentEntityID: seasonID,
            parentKind: .videoSeason,
            coverThumb2xURL: "/episodes/seven@2x.jpg",
            resumeSeconds: 420
        )

        let link = EntityLink(thumbnail: thumbnail, intent: .playback)

        XCTAssertEqual(link.entityID, episodeID)
        XCTAssertEqual(link.kind, .videoEpisode)
        XCTAssertEqual(link.parentEntityID, seasonID)
        XCTAssertEqual(link.parentKind, .videoSeason)
        XCTAssertEqual(link.intent, .playback)
        XCTAssertEqual(link.sourceThumbnail, thumbnail)
        XCTAssertEqual(link.thumbnailPreview?.artworkPath, "/episodes/seven@2x.jpg")
        XCTAssertEqual(link.thumbnailPreview?.resumeSeconds, 420)
    }

    func testEpisodeDetailLinkRemainsOnTheEpisode() {
        let seasonID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let episodeID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let thumbnail = EntityThumbnail(
            id: episodeID,
            kind: .videoEpisode,
            title: "Episode Seven",
            parentEntityID: seasonID,
            parentKind: .videoSeason
        )

        let link = EntityLink(thumbnail: thumbnail, intent: .detail)

        XCTAssertEqual(link.entityID, episodeID)
        XCTAssertEqual(link.kind, .videoEpisode)
        XCTAssertEqual(link.parentEntityID, seasonID)
        XCTAssertEqual(link.parentKind, .videoSeason)
    }

    func testEpisodePlaybackIdentityDistinguishesEpisodesWithinOneSeason() {
        let seasonID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let firstID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let secondID = UUID(uuidString: "cccccccc-cccc-cccc-cccc-cccccccccccc")!
        let first = EntityThumbnail(
            id: firstID,
            kind: .videoEpisode,
            title: "Episode One",
            parentEntityID: seasonID,
            parentKind: .videoSeason
        )
        let refreshedFirst = EntityThumbnail(
            id: firstID,
            kind: .videoEpisode,
            title: "Episode One (Refreshed)",
            parentEntityID: seasonID,
            parentKind: .videoSeason,
            resumeSeconds: 120
        )
        let second = EntityThumbnail(
            id: secondID,
            kind: .videoEpisode,
            title: "Episode Two",
            parentEntityID: seasonID,
            parentKind: .videoSeason
        )

        let firstLink = EntityLink(thumbnail: first, intent: .playback)
        let refreshedFirstLink = EntityLink(thumbnail: refreshedFirst, intent: .playback)
        let secondLink = EntityLink(thumbnail: second, intent: .playback)

        XCTAssertEqual(firstLink, refreshedFirstLink)
        XCTAssertNotEqual(firstLink, secondLink)
        XCTAssertEqual(Set([firstLink, secondLink]).count, 2)
    }

    func testAudiobookPartOpensItsOwningBookAndRetainsThePart() {
        let bookID = UUID()
        let track = EntityThumbnail(
            id: UUID(), kind: .audioTrack, title: "Part Two", parentEntityID: bookID, parentKind: .book
        )
        let link = EntityLink(thumbnail: track)
        XCTAssertEqual(link.entityID, bookID)
        XCTAssertEqual(link.kind, .book)
        XCTAssertEqual(link.sourceThumbnail?.id, track.id)
    }

    func testAlbumOwnedTrackLinksToTheNativeAlbumDetail() {
        let albumID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!
        let trackID = UUID(uuidString: "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb")!
        let thumbnail = EntityThumbnail(
            id: trackID,
            kind: .audioTrack,
            title: "Signals",
            parentEntityID: albumID,
            coverThumb2xURL: "/assets/grid-thumbs/signals@2x.jpg"
        )

        let link = EntityLink(thumbnail: thumbnail)

        XCTAssertEqual(link.entityID, albumID)
        XCTAssertEqual(link.kind, .audioLibrary)
        XCTAssertNil(link.parentEntityID)
        XCTAssertNil(link.parentKind)
        XCTAssertEqual(link.thumbnailPreview?.artworkPath, "/assets/grid-thumbs/signals@2x.jpg")
    }

    func testEntityLinkCarriesThumbnailPreviewWithoutChangingNavigationIdentity() {
        let id = UUID()
        let first = EntityThumbnail(
            id: id,
            kind: .audioLibrary,
            title: "Smoke + Mirrors",
            coverThumb2xURL: "/assets/grid-thumbs/smoke@2x.jpg"
        )
        let updated = EntityThumbnail(
            id: id,
            kind: .audioLibrary,
            title: "Smoke + Mirrors",
            coverThumb2xURL: "/assets/grid-thumbs/smoke-new@2x.jpg",
            rating: 5
        )

        let firstLink = EntityLink(thumbnail: first, previewSubtitle: "Imagine Dragons")
        let updatedLink = EntityLink(thumbnail: updated, previewSubtitle: "Imagine Dragons")

        XCTAssertEqual(firstLink.thumbnailPreview?.artworkPath, "/assets/grid-thumbs/smoke@2x.jpg")
        XCTAssertEqual(firstLink.previewSubtitle, "Imagine Dragons")
        XCTAssertEqual(firstLink, updatedLink)
        XCTAssertEqual(Set([firstLink, updatedLink]).count, 1)
    }

    func testEntityLinkIntentParticipatesInStableDestinationIdentity() {
        let id = UUID()

        let detail = EntityLink(entityID: id, kind: .video, intent: .detail)
        let playback = EntityLink(entityID: id, kind: .video, intent: .playback)

        XCTAssertNotEqual(detail, playback)
    }

    func testImageMediaSequencePreservesOrderAndUsesFiniteBoundaries() {
        let first = EntityThumbnail(id: UUID(), kind: .image, title: "First")
        let second = EntityThumbnail(id: UUID(), kind: .image, title: "Second")
        let ignored = EntityThumbnail(id: UUID(), kind: .gallery, title: "Gallery")
        let sequence = EntityMediaSequence(items: [first, ignored, second, first])

        XCTAssertEqual(sequence.items, [first, second])
        XCTAssertNil(sequence.previous(to: first.id))
        XCTAssertEqual(sequence.next(to: first.id), second)
        XCTAssertEqual(sequence.previous(to: second.id), first)
        XCTAssertNil(sequence.next(to: second.id))
    }

    func testImageMediaSequenceDoesNotChangeEntityLinkNavigationIdentity() {
        let image = EntityThumbnail(id: UUID(), kind: .image, title: "Photo")
        let neighbor = EntityThumbnail(id: UUID(), kind: .image, title: "Neighbor")
        let first = EntityLink(thumbnail: image)
        let sequenced = EntityLink(
            thumbnail: image,
            mediaSequence: EntityMediaSequence(items: [image, neighbor])
        )

        XCTAssertEqual(first, sequenced)
        XCTAssertEqual(sequenced.mediaSequence?.items, [image, neighbor])
    }

}
