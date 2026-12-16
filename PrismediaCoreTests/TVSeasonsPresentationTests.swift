import XCTest

@testable import PrismediaCore

final class TVSeasonsPresentationTests: XCTestCase {
    func testEpisodeResolutionUsesTechnicalDimensionsWithThumbnailFallback() throws {
        let technical = try PrismediaJSON.decoder().decode(
            EntityTechnicalCapability.self, from: Data(#"{"width":960,"height":540}"#.utf8)
        )
        let episode = EntityDetail(
            id: UUID(), kind: .videoEpisode, title: "Episode", parentEntityID: nil, sortOrder: 1,
            hasSourceMedia: true, capabilities: [.technical(technical)], childrenByKind: [], relationships: []
        )
        let row = EntityThumbnail(
            id: episode.id, kind: episode.kind, title: episode.title,
            meta: [
                .init(icon: PrismediaContractCodes.ThumbnailMetaIcon.video, label: PrismediaContractCodes.MediaResolutionTier.standard480),
                .init(icon: PrismediaContractCodes.ThumbnailMetaIcon.video, label: "AV1"),
            ]
        )
        let loading = EntityDetailPresentation(detail: detail(kind: .videoSeries, children: []), mediaThumbnail: row)
        let loaded = EntityDetailPresentation(detail: episode, mediaThumbnail: row)
        XCTAssertEqual(loading.mediaBadges.map(\.label), ["480p", "AV1"])
        XCTAssertEqual(loaded.mediaBadges.map(\.label), ["540p", "AV1"])
    }

    func testPendingEpisodesCannotBeSelectedEvenByAnOldProgressTarget() {
        let pending = EntityThumbnail(id: UUID(), kind: .videoEpisode, title: "Pending", sortOrder: 1)
        let playable = thumbnail(kind: .videoEpisode, title: "Playable", order: 2)
        let season = detail(
            kind: .videoSeason,
            children: [
                EntityGroup(kind: .videoEpisode, label: "Episodes", entities: [pending, playable], code: nil)
            ])
        var snapshot = TVSeasonsSnapshot()
        snapshot.installSeason(season, preferredEpisodeID: pending.id)
        XCTAssertEqual(snapshot.episodes.map(\.id), [playable.id])
        XCTAssertEqual(snapshot.selectedEpisode?.id, playable.id)
        XCTAssertEqual(season.childrenByKind.first?.entities.count, 2, "The shared document stays unchanged")
    }

    func testLooseEpisodesRemainSelectableAlongsideSeasonsAndResumeFromAFirstSecondSave() throws {
        let season = thumbnail(id: UUID().uuidString, kind: .videoSeason, order: 1)
        let first = thumbnail(id: UUID().uuidString, kind: .videoEpisode, order: 1)
        let second = thumbnail(kind: .videoEpisode, order: 2, resumeSeconds: 0.75)
        let series = detail(
            kind: .videoSeries,
            children: [
                EntityGroup(kind: .videoSeason, label: "Seasons", entities: [season], code: nil),
                EntityGroup(kind: .videoEpisode, label: "Episodes", entities: [first, second], code: nil),
            ]
        )
        var snapshot = TVSeasonsSnapshot.initial(rootDetail: series)
        XCTAssertEqual(snapshot.seasons.map(\.id), [season.id, series.id])
        snapshot.beginSelectingSeason(id: series.id)
        snapshot.installSeason(series)
        XCTAssertEqual(snapshot.selectedEpisode?.id, second.id)
        let saved = try XCTUnwrap(snapshot.selectedEpisode?.resumeSeconds)
        XCTAssertEqual(TVPlaybackOptions(resumeSeconds: saved).automaticAction, .resume(seconds: 0.75))
    }

    func testEmptySeasonsAreExcludedFromSelectionAndAdjacentNavigation() {
        let pending = EntityThumbnail(id: UUID(), kind: .videoSeason, title: "Pending", sortOrder: 1)
        let playable = thumbnail(kind: .videoSeason, title: "Available", order: 2)
        let series = detail(
            kind: .videoSeries,
            children: [
                EntityGroup(kind: .videoSeason, label: "Seasons", entities: [pending, playable], code: nil)
            ])
        var snapshot = TVSeasonsSnapshot()
        snapshot.applySeries(series, preferredSeasonID: pending.id)
        XCTAssertEqual(snapshot.seasons.map(\.id), [playable.id])
        XCTAssertEqual(snapshot.selectedSeasonID, playable.id)
        XCTAssertNil(TVSeasonsPresentation.adjacentSeasons(selectedID: playable.id, seasons: snapshot.seasons).previous)
    }

    func testSeriesSeasonsUseStructuralOrderInsteadOfResponseOrder() throws {
        let first = thumbnail(
            id: "11111111-1111-1111-1111-111111111111",
            kind: .videoSeason,
            title: "Season 1",
            order: 1
        )
        let second = thumbnail(
            id: "22222222-2222-2222-2222-222222222222",
            kind: .videoSeason,
            title: "Season 2",
            order: 2
        )
        let special = thumbnail(
            id: "33333333-3333-3333-3333-333333333333",
            kind: .videoSeason,
            title: "Specials",
            order: nil
        )
        let series = detail(
            kind: .videoSeries,
            children: [
                EntityGroup(kind: .videoSeason, label: "Seasons", entities: [second, special, first], code: nil),
                EntityGroup(kind: .studio, label: "Studios", entities: [thumbnail(kind: .studio)], code: "studio"),
            ]
        )

        XCTAssertEqual(
            TVSeasonsPresentation.seasons(in: series).map(\.id),
            [first.id, second.id, special.id]
        )
    }

    func testSeasonEpisodesUseEpisodeOrderAndIgnoreRelationships() throws {
        let first = thumbnail(
            id: "11111111-1111-1111-1111-111111111111",
            kind: .videoEpisode,
            title: "Episode 1",
            order: 1
        )
        let second = thumbnail(
            id: "22222222-2222-2222-2222-222222222222",
            kind: .videoEpisode,
            title: "Episode 2",
            order: 2
        )
        let season = detail(
            kind: .videoSeason,
            children: [
                EntityGroup(kind: .videoEpisode, label: "Episodes", entities: [second, first], code: nil),
                EntityGroup(kind: .person, label: "Cast", entities: [thumbnail(kind: .person)], code: "cast"),
            ]
        )

        XCTAssertEqual(TVSeasonsPresentation.episodes(in: season).map(\.id), [first.id, second.id])
        XCTAssertEqual(EntityLink(thumbnail: first).parentKind, .videoSeason)
        XCTAssertEqual(EntityLink(thumbnail: first).parentEntityID, season.id)
    }

    func testSeasonEpisodesCoalesceProviderEpisodesThatShareOneSource() throws {
        let firstID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let secondID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let shared = [
            EntitySharedSourceEpisode(id: firstID, title: "Friends Like", seasonNumber: 7, episodeNumber: 2),
            EntitySharedSourceEpisode(id: secondID, title: "Space Restaurant", seasonNumber: 7, episodeNumber: 3),
        ]
        let first = thumbnail(
            id: firstID.uuidString,
            kind: .videoEpisode,
            title: "Friends Like",
            order: 2,
            sharedSourceEpisodes: shared
        )
        let second = thumbnail(
            id: secondID.uuidString,
            kind: .videoEpisode,
            title: "Space Restaurant",
            order: 3,
            sharedSourceEpisodes: shared
        )
        let fourth = thumbnail(kind: .videoEpisode, title: "Miss Out", order: 4)
        let season = detail(
            kind: .videoSeason,
            children: [
                EntityGroup(
                    kind: .videoEpisode,
                    label: "Episodes",
                    entities: [second, fourth, first],
                    code: nil
                )
            ]
        )

        let episodes = TVSeasonsPresentation.episodes(in: season)

        XCTAssertEqual(episodes.map(\.id), [firstID, fourth.id])
        XCTAssertEqual(episodes.first?.displayTitle, "Friends Like + Space Restaurant")
        XCTAssertEqual(
            TVSeasonsPresentation.routeEpisode(
                from: EntityLink(thumbnail: second, intent: .playback),
                episodes: episodes
            )?.id,
            firstID
        )
    }

    func testPlaybackRouteSelectsItsExactEpisodeWithinTheSeason() {
        let first = thumbnail(kind: .videoEpisode, order: 1)
        let requested = thumbnail(
            id: "22222222-2222-2222-2222-222222222222",
            kind: .videoEpisode,
            order: 2
        )
        let route = EntityLink(
            thumbnail: EntityThumbnail(
                id: requested.id,
                kind: .videoEpisode,
                title: requested.title,
                parentEntityID: UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!,
                parentKind: .videoSeason
            ),
            intent: .playback
        )

        XCTAssertEqual(
            TVSeasonsPresentation.routeEpisode(from: route, episodes: [first, requested])?.id,
            requested.id
        )
        XCTAssertNil(
            TVSeasonsPresentation.routeEpisode(
                from: EntityLink(thumbnail: requested, intent: .detail),
                episodes: [first, requested]
            )
        )
    }

    func testHierarchyProjectionRejectsTheWrongDetailLevel() {
        let season = thumbnail(kind: .videoSeason, order: 1)
        let episode = thumbnail(kind: .videoEpisode, order: 1)
        let movie = detail(
            kind: .movie,
            children: [
                EntityGroup(kind: .videoSeason, label: "Seasons", entities: [season], code: nil),
                EntityGroup(kind: .videoEpisode, label: "Episodes", entities: [episode], code: nil),
            ]
        )

        XCTAssertTrue(TVSeasonsPresentation.seasons(in: movie).isEmpty)
        XCTAssertTrue(TVSeasonsPresentation.episodes(in: movie).isEmpty)
    }

    func testPaletteArtworkPrefersTheSelectedSeasonThumbnailOverSeriesArtwork() throws {
        let selectedSeason = thumbnail(
            id: "11111111-1111-1111-1111-111111111111",
            kind: .videoSeason,
            order: 1,
            coverPath: "/season-thumbnail.jpg"
        )
        let series = detail(
            kind: .videoSeries,
            children: [
                EntityGroup(
                    kind: .videoSeason,
                    label: "Seasons",
                    entities: [selectedSeason],
                    code: nil
                )
            ],
            imagePath: "/series-poster.jpg"
        )

        XCTAssertEqual(
            TVSeasonsPresentation.paletteArtworkPath(
                series: series,
                season: nil,
                selectedSeasonID: selectedSeason.id
            ),
            "/season-thumbnail.jpg"
        )
    }

    func testPaletteArtworkPrefersLoadedSeasonArtworkOverItsThumbnail() throws {
        let selectedSeason = thumbnail(
            id: "11111111-1111-1111-1111-111111111111",
            kind: .videoSeason,
            order: 1,
            coverPath: "/season-thumbnail.jpg"
        )
        let series = detail(
            kind: .videoSeries,
            children: [
                EntityGroup(
                    kind: .videoSeason,
                    label: "Seasons",
                    entities: [selectedSeason],
                    code: nil
                )
            ],
            imagePath: "/series-poster.jpg"
        )
        let season = detail(
            id: selectedSeason.id,
            kind: .videoSeason,
            children: [],
            imagePath: "/season-poster.jpg"
        )

        XCTAssertEqual(
            TVSeasonsPresentation.paletteArtworkPath(
                series: series,
                season: season,
                selectedSeasonID: selectedSeason.id
            ),
            "/season-poster.jpg"
        )
    }

    func testPaletteArtworkFallsBackToSeriesArtwork() throws {
        let selectedSeason = thumbnail(
            id: "11111111-1111-1111-1111-111111111111",
            kind: .videoSeason,
            order: 1
        )
        let series = detail(
            kind: .videoSeries,
            children: [
                EntityGroup(
                    kind: .videoSeason,
                    label: "Seasons",
                    entities: [selectedSeason],
                    code: nil
                )
            ],
            imagePath: "/series-poster.jpg"
        )

        XCTAssertEqual(
            TVSeasonsPresentation.paletteArtworkPath(
                series: series,
                season: nil,
                selectedSeasonID: selectedSeason.id
            ),
            "/series-poster.jpg"
        )
    }

    func testPaletteArtworkFallsBackToTheEpisodeThumbnailWithoutParentArtwork() {
        let episode = thumbnail(
            kind: .videoEpisode,
            order: 1,
            coverPath: "/episode-thumbnail.jpg"
        )

        XCTAssertEqual(
            TVSeasonsPresentation.paletteArtworkPath(
                series: nil,
                season: nil,
                selectedSeasonID: nil,
                episode: episode
            ),
            "/episode-thumbnail.jpg"
        )
    }

    func testEpisodeSelectionCoordinatesCachingAndFullscreenPresentation() {
        let episodeID = UUID()
        let cases:
            [(
                intent: TVEpisodeSelectionIntent,
                isDetailCached: Bool,
                shouldPrewarm: Bool,
                shouldPresentFullscreen: Bool
            )] = [
                (.focus, false, true, false),
                (.focus, true, false, false),
                (.activate, false, true, true),
                (.activate, true, false, true),
            ]

        for testCase in cases {
            XCTAssertEqual(
                TVSeasonsPresentation.episodeSelection(
                    episodeID: episodeID,
                    intent: testCase.intent,
                    isDetailCached: testCase.isDetailCached
                ),
                TVEpisodeSelectionDecision(
                    episodeID: episodeID,
                    shouldPrewarmDetail: testCase.shouldPrewarm,
                    shouldPresentFullscreen: testCase.shouldPresentFullscreen
                )
            )
        }
    }

    func testInstallingASeasonSelectsThePreferredProgressEpisode() {
        let first = thumbnail(kind: .videoEpisode, order: 1)
        let progressEpisode = thumbnail(
            id: "22222222-2222-2222-2222-222222222222",
            kind: .videoEpisode,
            order: 2
        )
        let season = detail(
            kind: .videoSeason,
            children: [
                EntityGroup(
                    kind: .videoEpisode,
                    label: "Episodes",
                    entities: [first, progressEpisode],
                    code: nil
                )
            ]
        )
        var snapshot = TVSeasonsSnapshot()

        snapshot.installSeason(season, preferredEpisodeID: progressEpisode.id)

        XCTAssertEqual(snapshot.selectedEpisode?.id, progressEpisode.id)
    }

    func testEpisodeDescriptionPrefersLoadedEpisodeDetail() {
        let episode = thumbnail(kind: .videoEpisode, order: 1)
        let episodeDetail = detail(
            kind: .videoEpisode,
            children: [],
            description: "The episode-specific description."
        )

        XCTAssertEqual(
            TVEpisodeDescriptionPresentation.text(
                episode: episode,
                episodeDetail: episodeDetail,
                seriesDescription: "The series description."
            ),
            "The episode-specific description."
        )
    }

    func testEpisodeDescriptionFallsBackFromThumbnailToSeries() {
        let episode = thumbnail(kind: .videoEpisode, order: 1, summary: "Episode summary")

        XCTAssertEqual(
            TVEpisodeDescriptionPresentation.text(
                episode: episode,
                episodeDetail: nil,
                seriesDescription: "Series description"
            ),
            "Episode summary"
        )
        XCTAssertEqual(
            TVEpisodeDescriptionPresentation.text(
                episode: thumbnail(kind: .videoEpisode, order: 1),
                episodeDetail: nil,
                seriesDescription: "Series description"
            ),
            "Series description"
        )
    }

    func testRefreshingASeasonPreservesSelectionAndUpdatesEpisodeProgress() {
        let selectedID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let first = thumbnail(kind: .videoEpisode, order: 1)
        let selected = thumbnail(
            id: selectedID.uuidString,
            kind: .videoEpisode,
            order: 2
        )
        let refreshedSelected = thumbnail(
            id: selectedID.uuidString,
            kind: .videoEpisode,
            order: 2,
            progress: 0.64,
            resumeSeconds: 1_800
        )
        var snapshot = TVSeasonsSnapshot()
        snapshot.installSeason(
            detail(
                kind: .videoSeason,
                children: [.init(kind: .videoEpisode, label: "Episodes", entities: [first, selected], code: nil)]
            ),
            preferredEpisodeID: selectedID
        )

        snapshot.refreshSeason(
            detail(
                kind: .videoSeason,
                children: [
                    .init(kind: .videoEpisode, label: "Episodes", entities: [first, refreshedSelected], code: nil)
                ]
            )
        )

        XCTAssertEqual(snapshot.selectedEpisode?.id, selectedID)
        XCTAssertEqual(snapshot.selectedEpisode?.progress, 0.64)
        XCTAssertEqual(snapshot.selectedEpisode?.resumeSeconds, 1_800)
    }

    func testDelayedFullscreenDismissalCannotClearNewPlaybackRequest() {
        let first = TVEpisodePlaybackRequest(episodeID: UUID())
        let second = TVEpisodePlaybackRequest(episodeID: UUID())
        var snapshot = TVSeasonsSnapshot()

        snapshot.presentFullscreen(first)
        snapshot.presentFullscreen(second)
        snapshot.finishFullscreen(requestID: first.id)

        XCTAssertEqual(snapshot.fullscreenRequest, second)

        snapshot.finishFullscreen(requestID: second.id)

        XCTAssertNil(snapshot.fullscreenRequest)
    }

    private func detail(
        id: UUID = UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!,
        kind: EntityKind,
        children: [EntityGroup],
        description: String? = nil,
        imagePath: String? = nil
    ) -> EntityDetail {
        var capabilities =
            description.map {
                [EntityCapability.description(EntityDescriptionCapability(value: $0))]
            } ?? []
        if let imagePath {
            let images = try! PrismediaJSON.decoder().decode(
                EntityImagesCapability.self,
                from: Data(
                    """
                    {"supportedKinds":["poster"],"items":[{"kind":"poster","path":"\(imagePath)"}]}
                    """.utf8
                )
            )
            capabilities.append(.images(images))
        }
        return EntityDetail(
            id: id,
            kind: kind,
            title: "Reference",
            parentEntityID: nil,
            sortOrder: nil,
            hasSourceMedia: true,
            capabilities: capabilities,
            childrenByKind: children,
            relationships: []
        )
    }

    private func thumbnail(
        id: String = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
        kind: EntityKind,
        title: String = "Reference",
        order: Int? = nil,
        summary: String? = nil,
        progress: Double? = nil,
        resumeSeconds: Double? = nil,
        coverPath: String? = nil,
        sharedSourceEpisodes: [EntitySharedSourceEpisode] = []
    ) -> EntityThumbnail {
        let parentID =
            kind == .videoEpisode
            ? UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")
            : nil
        let parentKind: EntityKind? = kind == .videoEpisode ? .videoSeason : nil

        return EntityThumbnail(
            id: UUID(uuidString: id)!,
            kind: kind,
            title: title,
            summary: summary,
            parentEntityID: parentID,
            parentKind: parentKind,
            sortOrder: order,
            coverThumb2xURL: coverPath,
            hasSourceMedia: true,
            progress: progress,
            resumeSeconds: resumeSeconds,
            sharedSourceEpisodes: sharedSourceEpisodes
        )
    }
}

@MainActor
final class TVSeasonsUseCaseTests: XCTestCase {
    func testSeriesProgressTargetResolvesTheEpisodeSeason() async throws {
        let seriesID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        let seasonID = UUID(uuidString: "20000000-0000-0000-0000-000000000002")!
        let episodeID = UUID(uuidString: "30000000-0000-0000-0000-000000000003")!
        let seasonThumbnail = EntityThumbnail(
            id: seasonID,
            kind: .videoSeason,
            title: "Season 2",
            parentEntityID: seriesID,
            sortOrder: 2,
            hasSourceMedia: true
        )
        let series = EntityDetail(
            id: seriesID,
            kind: .videoSeries,
            title: "Series",
            parentEntityID: nil,
            sortOrder: nil,
            hasSourceMedia: false,
            capabilities: [
                .progress(
                    EntityProgressCapability(
                        currentEntityID: episodeID,
                        unit: .item,
                        index: 4,
                        total: 12,
                        mode: nil,
                        completedAt: nil,
                        updatedAt: nil,
                        workIndex: nil,
                        workTotal: nil,
                        location: nil
                    )
                )
            ],
            childrenByKind: [
                .init(kind: .videoSeason, label: "Seasons", entities: [seasonThumbnail], code: nil)
            ],
            relationships: []
        )
        let episode = EntityDetail(
            id: episodeID,
            kind: .videoEpisode,
            title: "Current Episode",
            parentEntityID: seasonID,
            sortOrder: 5,
            hasSourceMedia: true,
            capabilities: [],
            childrenByKind: [],
            relationships: []
        )
        let loader = TVSeasonsLoaderStub(values: [episodeID: episode])
        let useCase = TVSeasonsUseCase(rootDetail: series, loader: loader)

        let target = try await useCase.loadProgressTarget()
        let requestedIDs = await loader.requestedIDs()

        XCTAssertEqual(target?.episodeID, episodeID)
        XCTAssertEqual(target?.seasonID, seasonID)
        XCTAssertEqual(requestedIDs, [episodeID])
    }

    func testOpeningASeasonLoadsItsParentSeriesWithoutReplacingUsableSeasonContent() async throws {
        let seriesID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        let seasonID = UUID(uuidString: "20000000-0000-0000-0000-000000000001")!
        let episode = EntityThumbnail(
            id: UUID(uuidString: "30000000-0000-0000-0000-000000000001")!,
            kind: .videoEpisode,
            title: "Episode 1",
            parentEntityID: seasonID,
            parentKind: .videoSeason,
            sortOrder: 1,
            hasSourceMedia: true
        )
        let seasonThumbnail = EntityThumbnail(
            id: seasonID,
            kind: .videoSeason,
            title: "Season 1",
            parentEntityID: seriesID,
            sortOrder: 1,
            hasSourceMedia: true
        )
        let series = EntityDetail(
            id: seriesID,
            kind: .videoSeries,
            title: "Series",
            parentEntityID: nil,
            sortOrder: nil,
            hasSourceMedia: false,
            capabilities: [],
            childrenByKind: [.init(kind: .videoSeason, label: "Seasons", entities: [seasonThumbnail], code: nil)],
            relationships: []
        )
        let season = EntityDetail(
            id: seasonID,
            kind: .videoSeason,
            title: "Season 1",
            parentEntityID: seriesID,
            sortOrder: 1,
            hasSourceMedia: false,
            capabilities: [],
            childrenByKind: [.init(kind: .videoEpisode, label: "Episodes", entities: [episode], code: nil)],
            relationships: []
        )
        let loader = TVSeasonsLoaderStub(values: [seriesID: series])
        let useCase = TVSeasonsUseCase(rootDetail: season, loader: loader)

        let initial = useCase.initialSnapshot
        let parent = try await useCase.loadParentSeries()
        let requestedIDs = await loader.requestedIDs()

        XCTAssertEqual(initial.selectedSeasonID, seasonID)
        XCTAssertEqual(initial.episodes.map(\.id), [episode.id])
        XCTAssertEqual(parent?.id, seriesID)
        XCTAssertEqual(requestedIDs, [seriesID])
    }
}

private actor TVSeasonsLoaderStub: EntityDetailLoading {
    let values: [UUID: EntityDetail]
    private var requests: [UUID] = []

    init(values: [UUID: EntityDetail]) {
        self.values = values
    }

    func loadEntity(id: UUID) async throws -> EntityDetail {
        requests.append(id)
        guard let value = values[id] else { throw TVSeasonsLoaderStubError.missing }
        return value
    }

    func requestedIDs() -> [UUID] { requests }
}

private enum TVSeasonsLoaderStubError: Error { case missing }
