import XCTest

@testable import PrismediaCore

@MainActor
final class MusicPlayerControllerTests: XCTestCase {
    func testStartingQueueLoadsAuthenticatedStreamAndPlays() {
        let track = makeTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)

        controller.play(tracks: [track], startingAt: track.id)

        XCTAssertEqual(engine.loadedURLs, [service.audioStreamURL(for: track.id)!])
        XCTAssertEqual(engine.playCallCount, 1)
        XCTAssertTrue(controller.isPlaying)
        XCTAssertEqual(controller.currentTrack, track)
    }

    func testStartingMusicRecordsOneAccessForTheOpenedTrack() async {
        let track = makeTrack(idSuffix: 1)
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service
        )

        controller.play(tracks: [track])
        controller.pause()
        controller.resume()
        await controller.flushPendingPlaybackReports()

        XCTAssertEqual(service.accessedEntityIDs, [track.id])
        XCTAssertEqual(service.accessSessionIDs.count, 1)
        XCTAssertNotNil(service.accessSessionIDs.first ?? nil)
    }

    func testActiveMusicReportsWallClockListeningTime() async throws {
        let track = makeTrack(idSuffix: 1, duration: 180)
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(tracks: [track])

        controller.updatePlaybackProgress(elapsedTime: 0, duration: 180, isAdvancing: true)
        clock.advance(by: 12)
        controller.updatePlaybackProgress(elapsedTime: 12, duration: 180, isAdvancing: true)
        await controller.flushPendingPlaybackReports()

        let update = try XCTUnwrap(service.consumptionUpdates.last)
        XCTAssertEqual(update.id, track.id)
        XCTAssertEqual(update.positionSeconds, 12)
        XCTAssertEqual(update.activitySeconds, 12)
        XCTAssertNil(update.completed)
    }

    func testMusicDetailOwnsTransportUntilQueueIsReplaced() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let detailID = UUID()
        let controller = MusicPlayerController(engine: AudioPlaybackEngineSpy(), service: MusicPlaybackServiceStub())
        controller.playMusicDetail(detailID, tracks: tracks, queueMode: .ordered)
        controller.skipToNext()
        controller.pause()
        XCTAssertEqual(controller.musicDetailID, detailID)
        controller.resume()
        XCTAssertEqual(controller.currentTrack, tracks[1])

        controller.play(tracks: tracks, startingAt: tracks[1].id)
        XCTAssertNil(controller.musicDetailID)
        controller.playMusicDetail(detailID, tracks: tracks, queueMode: .shuffled)
        controller.clearPlayback()
        XCTAssertNil(controller.musicDetailID)
    }

    func testExplicitTrackShuffleKeepsSelectionAndAllPlayableSiblings() {
        let tracks = (1...4).map { makeTrack(idSuffix: $0) }
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)
        controller.play(tracks: tracks)
        let wanted = MusicTrack(id: UUID(), title: "Missing", isWanted: true)
        controller.play(tracks: tracks + [wanted], startingAt: tracks[2].id, queueMode: .shuffled)

        XCTAssertTrue(controller.queue.isShuffled)
        XCTAssertEqual(controller.currentTrack, tracks[2])
        XCTAssertEqual(engine.loadedURLs.last, service.audioStreamURL(for: tracks[2].id))
        XCTAssertEqual(controller.queue.upNextTracks.count, 3)
        XCTAssertEqual(Set(controller.queue.upNextTracks), Set(tracks).subtracting([tracks[2]]))
    }

    func testQueueEditsPreservePlaybackAndClearingRejectsLateExpansion() throws {
        let tracks = (1...4).map { makeTrack(idSuffix: $0) }
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(engine: engine, service: MusicPlaybackServiceStub())
        controller.play(tracks: tracks, queueMode: .shuffled)
        controller.updatePlaybackProgress(elapsedTime: 35, duration: 180, isAdvancing: true)
        let current = controller.currentTrack
        let queueID = controller.currentQueueID
        let original = controller.upNextEntries
        let song = try XCTUnwrap(original.first?.track)

        controller.playNext(song)
        controller.addToQueue(song)
        let first = try XCTUnwrap(controller.upNextEntries.first)
        let last = try XCTUnwrap(controller.upNextEntries.last)
        XCTAssertEqual(controller.upNextEntries.map(\.track), [song] + original.map(\.track) + [song])
        XCTAssertNotEqual(first.id, last.id)
        controller.moveUpcomingEntry(last, by: -2)
        XCTAssertEqual(controller.upNextEntries[2], last)
        controller.removeUpcomingEntry(first)
        controller.removeUpcomingEntry(first)
        XCTAssertEqual(controller.upNextEntries, [original[0], last, original[1], original[2]])
        controller.clearUpcomingTracks()

        XCTAssertFalse(controller.appendUpcomingTracks(tracks, to: queueID))
        XCTAssertTrue(controller.upNextEntries.isEmpty)
        XCTAssertTrue(controller.queue.isShuffled)
        XCTAssertEqual(controller.currentTrack, current)
        XCTAssertEqual(controller.elapsedTime, 35)
        XCTAssertTrue(controller.isPlaying)
        XCTAssertEqual(engine.loadedURLs.count, 1)
        XCTAssertEqual(engine.playCallCount, 1)
        XCTAssertEqual(engine.pauseCallCount, 0)
        XCTAssertTrue(engine.seekPositions.isEmpty)
    }

    func testBuildingQueueStartsPausedAndPlayNextKeepsTheAlbumAfterUnshuffle() {
        let tracks = (1...3).map { makeTrack(idSuffix: $0) }
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(engine: engine, service: MusicPlaybackServiceStub())
        controller.addToQueue(tracks[0])
        XCTAssertEqual(controller.currentTrack, tracks[0])
        XCTAssertFalse(controller.isPlaying)
        XCTAssertEqual(engine.playCallCount, 0)
        controller.addToQueue(tracks[1])
        controller.setShuffleEnabled(true)
        controller.playNext(tracks[2])
        controller.skipToNext()
        controller.setShuffleEnabled(false)
        XCTAssertEqual(controller.currentTrack, tracks[2])
        XCTAssertEqual(controller.queue.upNextTracks, [tracks[1]])
    }

    func testPlaylistInsertionAndSnapshotKeepLiveOrderAndIgnoreEarlierTracks() throws {
        let tracks = (1...5).map { makeTrack(idSuffix: $0) }
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(engine: engine, service: MusicPlaybackServiceStub())
        XCTAssertNil(MusicPlaylistSnapshot(queue: controller.queue))
        controller.addToQueue(Array(tracks.prefix(3)))
        XCTAssertEqual(controller.queue.orderedTracks, Array(tracks.prefix(3)))
        XCTAssertFalse(controller.isPlaying)
        controller.skipToNext()
        let starts = engine.playCallCount
        controller.playNext([tracks[3], tracks[4]])
        controller.addToQueue([tracks[3], tracks[1]])
        XCTAssertEqual(engine.playCallCount, starts)
        XCTAssertEqual(controller.currentTrack, tracks[1])
        XCTAssertEqual(controller.queue.upNextTracks, [tracks[3], tracks[4], tracks[2], tracks[3], tracks[1]])
        let snapshot = try XCTUnwrap(MusicPlaylistSnapshot(queue: controller.queue))
        controller.clearUpcomingTracks()
        XCTAssertTrue(snapshot.includesRepeats)
        XCTAssertEqual(snapshot.tracks, [tracks[1], tracks[3], tracks[4], tracks[2]])
        XCTAssertEqual(snapshot.items.map(\.entityID), snapshot.tracks.map(\.id))
        XCTAssertTrue(snapshot.items.allSatisfy { $0.entityType == .audioTrack })
    }

    func testSelectedDuplicateSurvivesRestorationAndUnshuffle() throws {
        let tracks = (1...3).map { makeTrack(idSuffix: $0) }
        let controller = MusicPlayerController(engine: AudioPlaybackEngineSpy(), service: MusicPlaybackServiceStub())
        controller.play(tracks: tracks)
        controller.setShuffleEnabled(true)
        controller.playNext(tracks[0])
        controller.addToQueue(tracks[0])
        controller.addToQueue(tracks[1])
        let selected = controller.upNextEntries[3]
        controller.skipToUpcomingEntry(selected)
        XCTAssertEqual(controller.queue.position, 4)
        XCTAssertEqual(controller.queue.upNextTracks, [tracks[1]])

        let snapshot = MusicPlaybackRestoration(queue: controller.queue, elapsedTime: 17)
        let data = try JSONEncoder().encode(snapshot)
        var restored = MusicQueue(restoration: try JSONDecoder().decode(MusicPlaybackRestoration.self, from: data))
        XCTAssertEqual(restored.position, 4)
        XCTAssertEqual(restored.orderedTracks, controller.queue.orderedTracks)
        restored.setShuffled(false)
        XCTAssertEqual(restored.currentTrack, tracks[0])
        XCTAssertEqual(restored.upNextTracks, [tracks[1]])
    }

    func testHistoryReplayPreservesUpcomingAndBookQueuesRejectMusicEdits() throws {
        let tracks = (1...3).map { makeTrack(idSuffix: $0) }
        let controller = MusicPlayerController(engine: AudioPlaybackEngineSpy(), service: MusicPlaybackServiceStub())
        controller.play(tracks: tracks)
        controller.skipToNext()
        let historyTrack = try XCTUnwrap(controller.queue.history.last?.track)
        controller.replay(historyTrack)
        XCTAssertEqual(controller.currentTrack, tracks[0])
        XCTAssertEqual(controller.queue.upNextTracks, [tracks[2]])
        XCTAssertEqual(controller.queue.history.map(\.track), [tracks[0], tracks[1]])

        controller.play(tracks: tracks, context: MusicPlaybackContext(preservesQueueOrder: true))
        let original = controller.queue
        let entry = try XCTUnwrap(controller.upNextEntries.first)
        XCTAssertFalse(controller.canEditMusicQueue)
        controller.addToQueue(historyTrack)
        controller.playNext(historyTrack)
        controller.replay(historyTrack)
        controller.removeUpcomingEntry(entry)
        controller.moveUpcomingEntry(entry, by: 1)
        controller.clearUpcomingTracks()
        XCTAssertEqual(controller.queue, original)
    }

    func testPreparingShuffledQueueDefersPlaybackUntilResume() {
        let tracks = (1...12).map { makeTrack(idSuffix: $0) }
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)

        controller.preparePlayback(tracks: tracks, queueMode: .shuffled)

        XCTAssertTrue(controller.queue.isShuffled)
        let preparedTrack = controller.currentTrack
        XCTAssertNotNil(preparedTrack)
        XCTAssertTrue(engine.loadedURLs.isEmpty)
        XCTAssertEqual(engine.playCallCount, 0)
        XCTAssertFalse(controller.isPlaying)

        controller.resume()

        XCTAssertEqual(engine.loadedURLs, [service.audioStreamURL(for: preparedTrack!.id)!])
        XCTAssertEqual(engine.playCallCount, 1)
        XCTAssertTrue(controller.isPlaying)
    }

    func testIncrementalQueueExpansionCannotAppendToAReplacementQueue() {
        let initialTracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let replacementTracks = [makeTrack(idSuffix: 3), makeTrack(idSuffix: 4)]
        let lateTrack = makeTrack(idSuffix: 5)
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub()
        )

        let initialQueueID = controller.preparePlayback(tracks: initialTracks, queueMode: .shuffled)
        let replacementQueueID = controller.preparePlayback(tracks: replacementTracks)

        XCTAssertFalse(controller.appendUpcomingTracks([lateTrack], to: initialQueueID))
        XCTAssertEqual(controller.queue.tracks, replacementTracks)

        XCTAssertTrue(controller.appendUpcomingTracks([lateTrack], to: replacementQueueID))
        XCTAssertEqual(controller.queue.tracks, replacementTracks + [lateTrack])
    }

    func testCapabilityPoliciesApplyWithoutBookOwnerKind() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(
            engine: engine,
            service: MusicPlaybackServiceStub()
        )

        controller.play(
            tracks: tracks,
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "Spoken Collection",
                playbackOwnerEntityKind: .audioLibrary,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )
        controller.setShuffleEnabled(true)
        controller.setPlaybackRate(1.5)
        controller.skipToNext()

        XCTAssertFalse(controller.queue.isShuffled)
        XCTAssertEqual(controller.playbackRate, 1.5)
        XCTAssertEqual(engine.playbackRates, [1, 1.5, 1.5])
    }

    func testPlaybackRateIsAvailableForAudiobooksOutsideReaderMode() {
        let track = makeTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(
            engine: engine,
            service: MusicPlaybackServiceStub()
        )
        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "Book",
                playbackOwnerEntityKind: .book,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )

        controller.setPlaybackRate(1.5)
        XCTAssertEqual(controller.playbackRate, 1.5)

        controller.setPlaybackRate(2)

        XCTAssertEqual(controller.playbackRate, 2)
        XCTAssertEqual(engine.playbackRates, [1, 1.5, 2])
    }

    func testStartingDifferentAudiobookResetsPlaybackRate() {
        let track = makeTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(
            engine: engine,
            service: MusicPlaybackServiceStub()
        )
        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "First Book",
                playbackOwnerEntityKind: .book,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )
        controller.setPlaybackRate(1.75)

        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "Second Book",
                playbackOwnerEntityKind: .book,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )

        XCTAssertEqual(controller.playbackRate, 1)
        XCTAssertEqual(engine.playbackRates.suffix(2), [1, 1])
    }

    func testStartingOrdinaryMusicResetsAudiobookPlaybackRate() {
        let track = makeTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(
            engine: engine,
            service: MusicPlaybackServiceStub()
        )

        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "Book",
                playbackOwnerEntityKind: .book,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )
        controller.setPlaybackRate(1.75)
        controller.play(tracks: [track])
        controller.setPlaybackRate(2)

        XCTAssertEqual(controller.playbackRate, 1)
        XCTAssertEqual(engine.playbackRates.suffix(2), [1, 1])
    }

    func testSelectingAndReorderingUpNextTracksUpdatesPlaybackAndQueueOrder() {
        let tracks = [
            makeTrack(idSuffix: 1),
            makeTrack(idSuffix: 2),
            makeTrack(idSuffix: 3),
            makeTrack(idSuffix: 4),
        ]
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)
        controller.play(tracks: tracks)

        controller.moveUpcomingTrack(id: tracks[3].id, before: tracks[1].id)
        XCTAssertEqual(
            controller.queue.upNextTracks.map(\.id),
            [tracks[3].id, tracks[1].id, tracks[2].id]
        )

        controller.skipToUpcomingTrack(id: tracks[2].id)

        XCTAssertEqual(controller.currentTrack?.id, tracks[2].id)
        XCTAssertEqual(controller.queue.history.map(\.track.id), [tracks[0].id])
        XCTAssertEqual(engine.loadedURLs.last, service.audioStreamURL(for: tracks[2].id))
    }

    func testNaturalCompletionRecordsPlayAndAdvances() async {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)
        controller.play(tracks: tracks)

        await controller.handlePlaybackEnded()

        XCTAssertEqual(service.recordedTrackIDs, [tracks[0].id])
        XCTAssertEqual(controller.currentTrack, tracks[1])
        XCTAssertTrue(controller.isPlaying)
    }

    func testQuickNextRecordsSkippedPlaybackEventForPreviousTrack() async {
        let tracks = [
            makeTrack(idSuffix: 1, duration: 180),
            makeTrack(idSuffix: 2, duration: 240),
        ]
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(tracks: tracks)
        controller.updateElapsedTime(4)

        controller.skipToNext()
        await controller.flushPendingPlaybackReports()

        XCTAssertEqual(service.skippedTrackIDs, [tracks[0].id])
        XCTAssertEqual(service.skippedPositions, [4])
        XCTAssertEqual(service.skippedDurations, [180])
    }

    func testQueueJumpUsesQuickSkipWindowAndAudiobooksStayExcluded() async {
        let tracks = [
            makeTrack(idSuffix: 1, duration: 180),
            makeTrack(idSuffix: 2, duration: 240),
            makeTrack(idSuffix: 3, duration: 300),
        ]
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(tracks: tracks)
        clock.advance(by: 11)

        controller.skipToUpcomingTrack(id: tracks[2].id)
        await controller.flushPendingPlaybackReports()

        XCTAssertTrue(service.skippedTrackIDs.isEmpty)

        controller.play(
            tracks: tracks,
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "Book",
                playbackOwnerEntityKind: .book,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )
        controller.skipToUpcomingTrack(id: tracks[2].id)
        await controller.flushPendingPlaybackReports()

        XCTAssertTrue(service.skippedTrackIDs.isEmpty)
    }

    func testCompletionAtQueueEndStopsWithoutReloading() async {
        let track = makeTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)
        controller.play(tracks: [track])

        await controller.handlePlaybackEnded()

        XCTAssertEqual(service.recordedTrackIDs, [track.id])
        XCTAssertFalse(controller.isPlaying)
        XCTAssertEqual(engine.loadedURLs.count, 1)
    }

    func testSlowCompletionReportCannotAdvanceAReplacementQueue() async {
        let completedTrack = makeTrack(idSuffix: 1)
        let replacementTracks = [makeTrack(idSuffix: 2), makeTrack(idSuffix: 3)]
        let engine = AudioPlaybackEngineSpy()
        let service = SuspendingMusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)
        controller.play(tracks: [completedTrack])

        let completion = Task { await controller.handlePlaybackEnded() }
        await service.waitUntilRecordingStarts()
        controller.play(tracks: replacementTracks)
        service.finishRecording()
        await completion.value

        XCTAssertEqual(controller.currentTrack, replacementTracks[0])
    }

    func testMissingStreamURLSurfacesFailureWithoutPlaying() {
        let track = makeTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub(missingStreamIDs: [track.id])
        let controller = MusicPlayerController(engine: engine, service: service)

        controller.play(tracks: [track])

        XCTAssertFalse(controller.isPlaying)
        XCTAssertEqual(controller.errorMessage, "This track does not have a playable stream.")
        XCTAssertTrue(engine.loadedURLs.isEmpty)
        XCTAssertEqual(engine.playCallCount, 0)
    }

    func testPlatformPlaybackFailureStopsFalseProgressAndKeepsTheTrackAvailable() async {
        let track = makeTrack(idSuffix: 1, duration: 180)
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)
        controller.play(tracks: [track])
        controller.updatePlaybackProgress(elapsedTime: 0, duration: 180, isAdvancing: true)

        controller.handlePlaybackFailed()
        await controller.flushPendingPlaybackReports()
        let reportCount = service.consumptionUpdates.count
        controller.persistProgressHeartbeat()
        await controller.flushPendingPlaybackReports()

        XCTAssertEqual(controller.currentTrack, track)
        XCTAssertFalse(controller.isPlaying)
        XCTAssertFalse(controller.isPlaybackAdvancing)
        XCTAssertEqual(controller.errorMessage, "This track could not be played.")
        XCTAssertEqual(engine.pauseCallCount, 1)
        XCTAssertEqual(service.consumptionUpdates.count, reportCount)
        XCTAssertEqual(service.consumptionUpdates.last?.positionSeconds, 0)
    }

    func testDirectWantedTrackPlayDoesNotCreateAQueueOrRequestAStream() {
        let wanted = makeTrack(idSuffix: 1, isWanted: true)
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)

        controller.play(tracks: [wanted], startingAt: wanted.id)

        XCTAssertTrue(controller.queue.tracks.isEmpty)
        XCTAssertNil(controller.currentTrack)
        XCTAssertFalse(controller.isPlaying)
        XCTAssertTrue(service.requestedStreamIDs.isEmpty)
        XCTAssertTrue(engine.loadedURLs.isEmpty)
        XCTAssertEqual(engine.playCallCount, 0)
    }

    func testDirectWantedTrackPlayDoesNotInterruptExistingPlayback() {
        let playable = makeTrack(idSuffix: 1)
        let wanted = makeTrack(idSuffix: 2, isWanted: true)
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: engine, service: service)
        controller.play(tracks: [playable])

        controller.play(tracks: [wanted], startingAt: wanted.id)

        XCTAssertEqual(controller.queue.tracks, [playable])
        XCTAssertEqual(controller.currentTrack, playable)
        XCTAssertTrue(controller.isPlaying)
        XCTAssertEqual(service.requestedStreamIDs, [playable.id])
        XCTAssertEqual(engine.playCallCount, 1)
        XCTAssertEqual(engine.pauseCallCount, 0)
    }

    func testClearPlaybackStopsEngineAndRemovesQueueAndRestoration() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let engine = AudioPlaybackEngineSpy()
        let store = MusicPlaybackStateStoreSpy()
        let controller = MusicPlayerController(
            engine: engine,
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )
        controller.play(tracks: tracks)
        var publicationCount = 0
        controller.onNowPlayingStateChanged = { publicationCount += 1 }

        controller.clearPlayback()

        XCTAssertEqual(engine.pauseCallCount, 1)
        XCTAssertFalse(controller.isPlaying)
        XCTAssertNil(controller.currentTrack)
        XCTAssertTrue(controller.queue.tracks.isEmpty)
        XCTAssertNil(controller.context)
        XCTAssertEqual(controller.elapsedTime, 0)
        XCTAssertNil(controller.errorMessage)
        XCTAssertEqual(store.clearCallCount, 1)
        XCTAssertEqual(publicationCount, 1)
    }

    func testDiscardingSessionPlaybackStopsAndRemovesRestorationWithoutReportingProgress() async {
        let track = makeTrack(idSuffix: 1)
        let service = MusicPlaybackServiceStub()
        let store = MusicPlaybackStateStoreSpy()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            stateStore: store
        )
        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "Private Audiobook",
                playbackOwnerEntityKind: .book,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )

        controller.discardPlaybackState()
        await controller.flushPendingPlaybackReports()

        XCTAssertNil(controller.currentTrack)
        XCTAssertTrue(controller.queue.tracks.isEmpty)
        XCTAssertEqual(store.clearCallCount, 1)
        XCTAssertTrue(service.consumptionUpdates.isEmpty)
    }

    func testRestoresQueueAndElapsedPositionWithoutAutoplaying() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let restoration = MusicPlaybackRestoration(
            tracks: tracks,
            orderedTrackIDs: [tracks[1].id, tracks[0].id],
            currentTrackID: tracks[1].id,
            repeatMode: .one,
            isShuffled: true,
            elapsedTime: 37.5
        )
        let engine = AudioPlaybackEngineSpy()
        let store = MusicPlaybackStateStoreSpy(restoration: restoration)
        let controller = MusicPlayerController(
            engine: engine,
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )

        controller.restoreIfNeeded()

        XCTAssertEqual(controller.currentTrack?.id, tracks[1].id)
        XCTAssertEqual(controller.queue.orderedTracks.map(\.id), [tracks[1].id, tracks[0].id])
        XCTAssertEqual(controller.queue.repeatMode, .one)
        XCTAssertTrue(controller.queue.isShuffled)
        XCTAssertEqual(engine.seekPositions, [37.5])
        XCTAssertEqual(engine.playCallCount, 0)
        XCTAssertFalse(controller.isPlaying)
    }

    func testRestorationFiltersWantedCurrentTrackAndResetsElapsedPosition() {
        let wanted = makeTrack(idSuffix: 1, isWanted: true)
        let playable = makeTrack(idSuffix: 2)
        let restoration = MusicPlaybackRestoration(
            tracks: [wanted, playable],
            orderedTrackIDs: [wanted.id, playable.id],
            currentTrackID: wanted.id,
            repeatMode: .off,
            isShuffled: false,
            elapsedTime: 37.5,
            history: [MusicQueueHistoryEntry(sequence: 0, track: wanted)]
        )
        let engine = AudioPlaybackEngineSpy()
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(
            engine: engine,
            service: service,
            stateStore: MusicPlaybackStateStoreSpy(restoration: restoration)
        )

        controller.restoreIfNeeded()

        XCTAssertEqual(controller.queue.tracks, [playable])
        XCTAssertEqual(controller.currentTrack, playable)
        XCTAssertTrue(controller.queue.history.isEmpty)
        XCTAssertEqual(controller.elapsedTime, 0)
        XCTAssertEqual(service.requestedStreamIDs, [playable.id])
        XCTAssertFalse(service.requestedStreamIDs.contains(wanted.id))
        XCTAssertTrue(engine.seekPositions.isEmpty)
        XCTAssertEqual(engine.playCallCount, 0)
    }

    func testRemoteResumeWaitsForPlaybackServiceAfterColdRestoration() {
        let track = makeTrack(idSuffix: 1)
        let restoration = MusicPlaybackRestoration(
            tracks: [track],
            orderedTrackIDs: [track.id],
            currentTrackID: track.id,
            repeatMode: .off,
            isShuffled: false,
            elapsedTime: 37.5
        )
        let engine = AudioPlaybackEngineSpy()
        let relay = MusicPlaybackServiceRelay()
        let controller = MusicPlayerController(
            engine: engine,
            service: relay,
            stateStore: MusicPlaybackStateStoreSpy(restoration: restoration)
        )

        controller.restoreIfNeeded()
        controller.resume()

        XCTAssertEqual(controller.currentTrack, track)
        XCTAssertTrue(engine.loadedURLs.isEmpty)
        XCTAssertEqual(engine.playCallCount, 0)

        let service = MusicPlaybackServiceStub()
        relay.connect(to: service)
        controller.playbackServiceDidConnect()

        XCTAssertEqual(engine.loadedURLs, [service.audioStreamURL(for: track.id)!])
        XCTAssertEqual(engine.seekPositions, [37.5])
        XCTAssertEqual(engine.playCallCount, 1)
        XCTAssertTrue(controller.isPlaying)
    }

    func testPlaybackServiceDisconnectPausesAndPreservesQueueRestoration() {
        let track = makeTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let store = MusicPlaybackStateStoreSpy()
        let controller = MusicPlayerController(
            engine: engine,
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )
        controller.play(tracks: [track])

        controller.playbackServiceDidDisconnect()

        XCTAssertEqual(controller.currentTrack, track)
        XCTAssertFalse(controller.isPlaying)
        XCTAssertEqual(engine.pauseCallCount, 1)
        XCTAssertEqual(store.clearCallCount, 0)

        controller.playbackServiceDidConnect()

        XCTAssertEqual(engine.loadedURLs.count, 2)
        XCTAssertEqual(engine.playCallCount, 1)
        XCTAssertFalse(controller.isPlaying)
    }

    func testPersistsQueueModesAndProgressInBoundedIntervals() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let store = MusicPlaybackStateStoreSpy()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )

        controller.play(tracks: tracks)
        controller.setRepeatMode(.all)
        controller.updateElapsedTime(2)
        controller.updateElapsedTime(6)
        controller.seek(to: 18)
        controller.pause()

        XCTAssertEqual(store.saved.last?.currentTrackID, tracks[0].id)
        XCTAssertEqual(store.saved.last?.repeatMode, .all)
        XCTAssertEqual(store.savedProgress.last?.currentTrackID, tracks[0].id)
        XCTAssertEqual(store.savedProgress.last?.elapsedTime, 18)
        XCTAssertLessThanOrEqual(store.saved.count, 6)
    }

    func testElapsedTimeCheckpointsDoNotRewriteTheQueueRestoration() {
        let tracks = (1...1_000).map { makeTrack(idSuffix: $0) }
        let store = MusicPlaybackStateStoreSpy()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )

        controller.play(tracks: tracks)
        XCTAssertEqual(store.saved.count, 1)

        controller.updateElapsedTime(6)
        controller.seek(to: 18)
        controller.pause()

        XCTAssertEqual(store.saved.count, 1)
        XCTAssertEqual(store.savedProgress.last?.currentTrackID, tracks[0].id)
        XCTAssertEqual(store.savedProgress.last?.elapsedTime, 18)
    }

    func testAppWideAudiobookPlaybackReportsListeningTimeAndReaderPosition() async throws {
        let bookID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        let track = makeTrack(idSuffix: 1, duration: 60)
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(
            tracks: [track],
            context: audiobookContext(bookID: bookID, track: track)
        )

        controller.updatePlaybackProgress(
            elapsedTime: 0,
            duration: 3_600,
            isAdvancing: true
        )
        clock.advance(by: 12)
        controller.updatePlaybackProgress(
            elapsedTime: 12,
            duration: 3_600,
            isAdvancing: true
        )
        await controller.flushPendingPlaybackReports()

        let update = try XCTUnwrap(service.entityProgressUpdates.last)
        XCTAssertEqual(update.id, bookID)
        XCTAssertEqual(update.request.index, 33)
        XCTAssertEqual(update.request.activitySeconds, 12)
        XCTAssertEqual(update.request.activityKind, .listening)
        XCTAssertEqual(
            update.request.location,
            "Text/chapter-1.xhtml#prismedia-progress=0.0033333333333333335"
        )
        XCTAssertEqual(controller.currentTrackDuration, 3_600)
    }

    func testListeningCheckpointsReportPositionsOutsidePairedChaptersAndCompletion() async throws {
        let bookID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        let track = makeTrack(idSuffix: 1, duration: 3_600)
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: bookID,
                playbackOwnerTitle: "Book",
                playbackOwnerEntityKind: .book,
                progressModality: .listening,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )

        controller.updatePlaybackProgress(elapsedTime: 1_800, duration: 3_600, isAdvancing: true)
        clock.advance(by: 12)
        controller.updatePlaybackProgress(elapsedTime: 1_812, duration: 3_600, isAdvancing: true)
        await controller.flushPendingPlaybackReports()

        let heartbeat = try XCTUnwrap(service.entityProgressUpdates.last)
        XCTAssertEqual(heartbeat.id, bookID)
        XCTAssertEqual(heartbeat.request.modality, .listening)
        XCTAssertEqual(heartbeat.request.listening?.trackEntityID, track.id)
        XCTAssertEqual(heartbeat.request.listening?.offsetSeconds, 1_812)
        XCTAssertNil(heartbeat.request.currentEntityID)
        XCTAssertNil(heartbeat.request.completed)
        XCTAssertEqual(heartbeat.request.activitySeconds, 12)

        await controller.handlePlaybackEnded()
        await controller.flushPendingPlaybackReports()

        let completion = try XCTUnwrap(service.entityProgressUpdates.last)
        XCTAssertEqual(completion.request.completed, true)
        XCTAssertEqual(completion.request.listening?.offsetSeconds, 3_600)
    }

    func testPausedAudiobookLifecycleFlushDoesNotOverwriteAnotherDevicesProgress() async throws {
        let track = makeTrack(idSuffix: 1, duration: 3_600)
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: AudioPlaybackEngineSpy(), service: service)
        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(), playbackOwnerTitle: "Book",
                playbackOwnerEntityKind: .book, progressModality: .listening
            )
        )
        controller.updatePlaybackProgress(elapsedTime: 417, duration: 3_600, isAdvancing: true)
        controller.pause()
        await controller.flushPendingPlaybackReports()
        let savedCount = service.entityProgressUpdates.count

        // Reading or another device can now move the shared cursor. Backgrounding twice must
        // only wait for existing reports, never republish this paused queue's position.
        await controller.flushMappedProgress()
        await controller.flushMappedProgress()

        XCTAssertEqual(service.entityProgressUpdates.count, savedCount)
        XCTAssertEqual(service.entityProgressUpdates.last?.request.listening?.offsetSeconds, 417)
    }

    func testLoadingAudiobookDoesNotReportZeroDuringHeartbeatOrLifecycleFlush() async {
        let track = makeTrack(idSuffix: 1, duration: 3_600)
        let service = MusicPlaybackServiceStub()
        let controller = MusicPlayerController(engine: AudioPlaybackEngineSpy(), service: service)
        controller.play(
            tracks: [track],
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(), playbackOwnerTitle: "Book",
                playbackOwnerEntityKind: .book, progressModality: .listening
            ),
            startSeconds: 417
        )
        controller.updatePlaybackProgress(elapsedTime: 0, duration: 3_600, isAdvancing: false)

        controller.persistProgressHeartbeat()
        await controller.flushMappedProgress()
        controller.pause()
        await controller.flushPendingPlaybackReports()

        XCTAssertTrue(service.entityProgressUpdates.isEmpty)
    }

    func testActiveAudiobookRestartsActivityAfterLifecycleFlush() async throws {
        let bookID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        let track = makeTrack(idSuffix: 1, duration: 3_600)
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(
            tracks: [track],
            context: audiobookContext(bookID: bookID, track: track)
        )
        controller.updatePlaybackProgress(
            elapsedTime: 0,
            duration: 3_600,
            isAdvancing: true
        )

        clock.advance(by: 5)
        await controller.flushMappedProgress()
        controller.updatePlaybackProgress(
            elapsedTime: 1,
            duration: 3_600,
            isAdvancing: true
        )
        clock.advance(by: 10)
        controller.updatePlaybackProgress(
            elapsedTime: 11,
            duration: 3_600,
            isAdvancing: true
        )
        await controller.flushPendingPlaybackReports()

        XCTAssertEqual(
            service.entityProgressUpdates.compactMap(\.request.activitySeconds),
            [5, 10]
        )
    }

    func testPausingAudiobookFlushesTheLatestSubHeartbeatPosition() async throws {
        let bookID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        let track = makeTrack(idSuffix: 1, duration: 3_600)
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(
            tracks: [track],
            context: audiobookContext(bookID: bookID, track: track)
        )
        controller.updatePlaybackProgress(
            elapsedTime: 4,
            duration: 3_600,
            isAdvancing: true
        )
        clock.advance(by: 7)

        controller.pause()
        await controller.flushPendingPlaybackReports()

        let update = try XCTUnwrap(service.entityProgressUpdates.last)
        XCTAssertEqual(update.request.index, 11)
        XCTAssertEqual(update.request.activitySeconds, 7)
        XCTAssertFalse(controller.isPlaying)
    }

    func testAudiobookBufferingTimeIsNotCountedAsListeningActivity() async {
        let bookID = UUID(uuidString: "10000000-0000-0000-0000-000000000001")!
        let track = makeTrack(idSuffix: 1, duration: 3_600)
        let service = MusicPlaybackServiceStub()
        let clock = TestMusicPlaybackClock()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: service,
            playbackClock: clock
        )
        controller.play(
            tracks: [track],
            context: audiobookContext(bookID: bookID, track: track)
        )
        controller.updatePlaybackProgress(
            elapsedTime: 0,
            duration: 3_600,
            isAdvancing: true
        )

        clock.advance(by: 5)
        controller.updatePlaybackProgress(
            elapsedTime: 5,
            duration: 3_600,
            isAdvancing: false
        )
        clock.advance(by: 20)
        controller.updatePlaybackProgress(
            elapsedTime: 5,
            duration: 3_600,
            isAdvancing: false
        )
        await controller.flushPendingPlaybackReports()

        XCTAssertEqual(
            service.entityProgressUpdates.compactMap(\.request.activitySeconds),
            [5]
        )
    }

    func testTrackTapUsesPersistedGlobalShuffleAndRepeatModes() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2), makeTrack(idSuffix: 3)]
        let store = MusicPlaybackStateStoreSpy(
            preferences: MusicPlaybackPreferences(repeatMode: .all, isShuffled: true)
        )
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )

        controller.play(tracks: tracks, startingAt: tracks[1].id)

        XCTAssertEqual(controller.currentTrack?.id, tracks[1].id)
        XCTAssertEqual(controller.queue.repeatMode, .all)
        XCTAssertTrue(controller.queue.isShuffled)
        XCTAssertEqual(controller.queue.orderedTracks.first?.id, tracks[1].id)
    }

    func testQueuingMusicAfterRepeatOnePersistsRepeatAll() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let store = MusicPlaybackStateStoreSpy(
            preferences: MusicPlaybackPreferences(repeatMode: .one, isShuffled: false)
        )
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )

        controller.play(tracks: tracks)

        XCTAssertEqual(controller.queue.repeatMode, .all)
        XCTAssertEqual(store.savedPreferences.last?.repeatMode, .all)
    }

    func testSkippingFromRepeatOnePersistsRepeatAll() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let store = MusicPlaybackStateStoreSpy()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )
        controller.play(tracks: tracks, startingAt: tracks[1].id)
        controller.setRepeatMode(.one)

        controller.skipToNext()

        XCTAssertEqual(controller.currentTrack?.id, tracks[0].id)
        XCTAssertEqual(controller.queue.repeatMode, .all)
        XCTAssertEqual(store.savedPreferences.last?.repeatMode, .all)
    }

    func testPlayAllTurnsOffShuffleAndMakesOrderedPlaybackTheGlobalPreference() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2), makeTrack(idSuffix: 3)]
        let store = MusicPlaybackStateStoreSpy(
            preferences: MusicPlaybackPreferences(repeatMode: .off, isShuffled: true)
        )
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )

        controller.play(tracks: tracks, queueMode: .ordered)

        XCTAssertFalse(controller.queue.isShuffled)
        XCTAssertEqual(controller.queue.orderedTracks.map(\.id), tracks.map(\.id))
        XCTAssertEqual(store.savedPreferences.last?.isShuffled, false)

        controller.play(tracks: tracks, startingAt: tracks[1].id)

        XCTAssertFalse(controller.queue.isShuffled)
        XCTAssertEqual(controller.currentTrack?.id, tracks[1].id)
    }

    func testModeChangesRemainAvailableAfterClearingTheQueue() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2), makeTrack(idSuffix: 3)]
        let store = MusicPlaybackStateStoreSpy()
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )
        controller.play(tracks: tracks)
        controller.setRepeatMode(.all)
        controller.setShuffleEnabled(true)

        controller.clearPlayback()
        controller.play(tracks: tracks, startingAt: tracks[2].id)

        XCTAssertEqual(controller.queue.repeatMode, .all)
        XCTAssertTrue(controller.queue.isShuffled)
        XCTAssertEqual(controller.currentTrack?.id, tracks[2].id)
    }

    func testReplacingAQueueCarriesThePreviousCurrentTrackIntoHistory() {
        let firstQueue = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2)]
        let secondQueue = [makeTrack(idSuffix: 3), makeTrack(idSuffix: 4)]
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub()
        )
        controller.play(tracks: firstQueue)

        controller.play(tracks: secondQueue)

        XCTAssertEqual(controller.queue.history.map(\.track.id), [firstQueue[0].id])
        XCTAssertEqual(controller.currentTrack?.id, secondQueue[0].id)

        controller.clearHistory()

        XCTAssertTrue(controller.queue.history.isEmpty)
        XCTAssertEqual(controller.currentTrack?.id, secondQueue[0].id)
    }

    func testOrderedAudiobookPlaybackDoesNotOverwriteTheGlobalShufflePreference() {
        let tracks = [makeTrack(idSuffix: 1), makeTrack(idSuffix: 2), makeTrack(idSuffix: 3)]
        let store = MusicPlaybackStateStoreSpy(
            preferences: MusicPlaybackPreferences(repeatMode: .off, isShuffled: true)
        )
        let controller = MusicPlayerController(
            engine: AudioPlaybackEngineSpy(),
            service: MusicPlaybackServiceStub(),
            stateStore: store
        )

        controller.play(
            tracks: tracks,
            context: MusicPlaybackContext(
                playbackOwnerEntityID: UUID(),
                playbackOwnerTitle: "Book",
                playbackOwnerEntityKind: .book,
                preservesQueueOrder: true,
                supportsPlaybackRate: true
            )
        )
        XCTAssertFalse(controller.queue.isShuffled)

        controller.play(tracks: tracks)

        XCTAssertTrue(controller.queue.isShuffled)
    }

    func testChapteredAudiobookStepsThroughEmbeddedChaptersLikeTracks() {
        let first = makeChapteredTrack(idSuffix: 1)
        let second = makeChapteredTrack(idSuffix: 2)
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(engine: engine, service: MusicPlaybackServiceStub())
        controller.play(
            tracks: [first, second],
            startingAt: first.id,
            queueMode: .ordered,
            context: orderedAudiobookContext(),
            startSeconds: 197
        )

        // The gap after a declared end belongs to the chapter before it; the first chapter starts the file.
        XCTAssertEqual(controller.entryTitle, "One")
        XCTAssertEqual(
            controller.entryPosition(atFileTime: 197),
            MusicEntryPosition(start: 0, duration: 200, position: 197)
        )
        XCTAssertEqual(
            controller.upNextEntries.map { "\($0.track.title):\($0.title)" },
            ["Book 1:Two", "Book 1:Three", "Book 2:One", "Book 2:Two", "Book 2:Three"]
        )

        controller.skipToNext()
        XCTAssertEqual(controller.entryTitle, "Two")
        XCTAssertEqual(engine.seekPositions.last, 200)
        XCTAssertEqual(engine.loadedURLs.count, 1)

        controller.skipToPrevious()
        XCTAssertEqual(controller.entryTitle, "One")
        XCTAssertEqual(controller.elapsedTime, 0)
        XCTAssertFalse(controller.canSkipToPrevious)

        controller.skipToUpcomingEntry(controller.upNextEntries[3])
        XCTAssertEqual(controller.currentTrack?.id, second.id)
        XCTAssertEqual(controller.entryTitle, "Two")
        XCTAssertEqual(engine.loadedURLs.count, 2)

        controller.updatePlaybackProgress(elapsedTime: 201, duration: 600, isAdvancing: true)
        controller.skipToPrevious()
        XCTAssertEqual(controller.entryTitle, "One")
        controller.skipToPrevious()
        XCTAssertEqual(controller.currentTrack?.id, first.id)
        XCTAssertEqual(controller.entryTitle, "Three")
        XCTAssertEqual(controller.elapsedTime, 450)
    }

    func testRepeatOneReplaysTheChapterOnlyWhenPlaybackRunsPastItsEnd() {
        let track = makeChapteredTrack(idSuffix: 1)
        let engine = AudioPlaybackEngineSpy()
        let controller = MusicPlayerController(engine: engine, service: MusicPlaybackServiceStub())
        controller.play(tracks: [track], context: orderedAudiobookContext(), startSeconds: 440)
        controller.setRepeatMode(.one)

        controller.updatePlaybackProgress(elapsedTime: 449, duration: 600, isAdvancing: true)
        controller.updatePlaybackProgress(elapsedTime: 450.4, duration: 600, isAdvancing: true)
        XCTAssertEqual(engine.seekPositions.last, 200)
        XCTAssertEqual(controller.entryTitle, "Two")

        controller.seek(to: 449)
        controller.updatePlaybackProgress(elapsedTime: 451, duration: 600, isAdvancing: true)
        XCTAssertEqual(engine.seekPositions.last, 449)
        XCTAssertEqual(controller.entryTitle, "Three")
    }

    func testMusicQueuesPlayChapteredFilesWhole() {
        let track = makeChapteredTrack(idSuffix: 1)
        let controller = MusicPlayerController(engine: AudioPlaybackEngineSpy(), service: MusicPlaybackServiceStub())
        controller.play(tracks: [track], startSeconds: 300)

        XCTAssertNil(controller.currentChapter)
        XCTAssertEqual(controller.entryTitle, "Book 1")
        XCTAssertEqual(controller.upNextEntries, [])
    }

    /// One 600-second file with chapters at 0, 200 and 450 seconds (declared ends leave small gaps).
    private func makeChapteredTrack(idSuffix: Int) -> MusicTrack {
        MusicTrack(
            id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", idSuffix))!,
            title: "Book \(idSuffix)",
            duration: 600,
            sortOrder: idSuffix - 1,
            chapters: [
                MusicTrackChapter(markerID: UUID(), title: "Three", startSeconds: 450),
                MusicTrackChapter(markerID: UUID(), title: "One", startSeconds: 2, endSeconds: 195),
                MusicTrackChapter(markerID: UUID(), title: "Two", startSeconds: 200, endSeconds: 440),
            ]
        )
    }

    private func orderedAudiobookContext() -> MusicPlaybackContext {
        MusicPlaybackContext(
            playbackOwnerEntityID: UUID(),
            playbackOwnerTitle: "Book",
            playbackOwnerEntityKind: .book,
            preservesQueueOrder: true,
            supportsPlaybackRate: true
        )
    }

    private func makeTrack(
        idSuffix: Int,
        duration: Double? = nil,
        isWanted: Bool = false
    ) -> MusicTrack {
        MusicTrack(
            id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", idSuffix))!,
            title: "Track \(idSuffix)",
            artist: "Artist",
            album: "Album",
            duration: duration,
            sortOrder: idSuffix - 1,
            isWanted: isWanted
        )
    }

    private func audiobookContext(
        bookID: UUID,
        track: MusicTrack
    ) -> MusicPlaybackContext {
        MusicPlaybackContext(
            playbackOwnerEntityID: bookID,
            playbackOwnerTitle: "Book",
            playbackOwnerEntityKind: .book,
            progressMappings: [
                PlaybackProgressMapping(
                    itemID: track.id,
                    currentEntityID: bookID,
                    unit: .cfi,
                    startIndex: 0,
                    endIndex: 10_000,
                    total: 10_000,
                    mode: .paged,
                    resourceLocation: "Text/chapter-1.xhtml"
                )
            ],
            preservesQueueOrder: true,
            supportsPlaybackRate: true
        )
    }
}

@MainActor
private final class MusicPlaybackStateStoreSpy: MusicPlaybackStatePersisting {
    private let restoration: MusicPlaybackRestoration?
    private var preferences: MusicPlaybackPreferences?
    private(set) var saved: [MusicPlaybackRestoration] = []
    private(set) var savedProgress: [MusicPlaybackProgressCheckpoint] = []
    private(set) var savedPreferences: [MusicPlaybackPreferences] = []
    private(set) var clearCallCount = 0

    init(
        restoration: MusicPlaybackRestoration? = nil,
        preferences: MusicPlaybackPreferences? = nil
    ) {
        self.restoration = restoration
        self.preferences = preferences
    }

    func load() -> MusicPlaybackRestoration? { restoration }
    func save(_ restoration: MusicPlaybackRestoration) { saved.append(restoration) }
    func saveProgress(_ checkpoint: MusicPlaybackProgressCheckpoint) {
        savedProgress.append(checkpoint)
    }
    func clear() { clearCallCount += 1 }
    func loadPreferences() -> MusicPlaybackPreferences? { preferences }
    func savePreferences(_ preferences: MusicPlaybackPreferences) {
        self.preferences = preferences
        savedPreferences.append(preferences)
    }
}

@MainActor
private final class AudioPlaybackEngineSpy: AudioPlaybackEngine {
    private(set) var loadedURLs: [URL] = []
    private(set) var playCallCount = 0
    private(set) var pauseCallCount = 0
    private(set) var seekPositions: [Double] = []
    private(set) var playbackRates: [Float] = []

    func load(url: URL) {
        loadedURLs.append(url)
    }

    func play() {
        playCallCount += 1
    }

    func pause() {
        pauseCallCount += 1
    }

    func seek(to seconds: Double) {
        seekPositions.append(seconds)
    }

    func setPlaybackRate(_ rate: Float) {
        playbackRates.append(rate)
    }
}

@MainActor
private final class MusicPlaybackServiceStub: MusicPlaybackServicing {
    private let missingStreamIDs: Set<UUID>
    private(set) var requestedStreamIDs: [UUID] = []
    private(set) var recordedTrackIDs: [UUID] = []
    private(set) var accessedEntityIDs: [UUID] = []
    private(set) var accessSessionIDs: [String?] = []
    private(set) var skippedTrackIDs: [UUID] = []
    private(set) var skippedPositions: [Double?] = []
    private(set) var skippedDurations: [Double?] = []
    private(set) var consumptionUpdates:
        [(
            id: UUID,
            positionSeconds: Double?,
            activitySeconds: Double?,
            completed: Bool?
        )] = []
    private(set) var entityProgressUpdates: [(id: UUID, request: EntityProgressUpdateRequest)] = []

    init(missingStreamIDs: Set<UUID> = []) {
        self.missingStreamIDs = missingStreamIDs
    }

    func audioStreamURL(for trackID: UUID) -> URL? {
        requestedStreamIDs.append(trackID)
        guard !missingStreamIDs.contains(trackID) else { return nil }
        return URL(string: "https://media.example.test/api/audio-stream/\(trackID)?access_token=token")
    }

    func recordEntityConsumptionEvent(
        id: UUID,
        kind: ConsumptionEventKind,
        positionSeconds: Double?,
        durationSeconds: Double?,
        sessionID: String?
    ) async throws {
        if kind == .accessed {
            accessedEntityIDs.append(id)
            accessSessionIDs.append(sessionID)
        } else if kind == .skipped {
            skippedTrackIDs.append(id)
            skippedPositions.append(positionSeconds)
            skippedDurations.append(durationSeconds)
        } else if kind == .completed {
            recordedTrackIDs.append(id)
        }
    }

    func updateEntityConsumption(
        id: UUID,
        positionSeconds: Double?,
        activitySeconds: Double?,
        completed: Bool?
    ) async throws {
        consumptionUpdates.append((id, positionSeconds, activitySeconds, completed))
    }

    func reportEntityProgress(id: UUID, request: EntityProgressUpdateRequest) async throws {
        entityProgressUpdates.append((id, request))
    }
}

private final class TestMusicPlaybackClock: MusicPlaybackClock, @unchecked Sendable {
    private let lock = NSLock()
    private var storedNow: TimeInterval = 0

    var now: TimeInterval { lock.withLock { storedNow } }

    func advance(by interval: TimeInterval) {
        lock.withLock { storedNow += interval }
    }
}

@MainActor
private final class SuspendingMusicPlaybackServiceStub: MusicPlaybackServicing {
    private var recordingContinuation: CheckedContinuation<Void, Never>?
    private var recordingStartedContinuation: CheckedContinuation<Void, Never>?

    func audioStreamURL(for trackID: UUID) -> URL? {
        URL(string: "https://media.example.test/api/audio-stream/\(trackID)?access_token=token")
    }

    func recordEntityConsumptionEvent(
        id: UUID,
        kind: ConsumptionEventKind,
        positionSeconds: Double?,
        durationSeconds: Double?,
        sessionID: String?
    ) async throws {
        guard kind == .completed else { return }
        recordingStartedContinuation?.resume()
        recordingStartedContinuation = nil
        await withCheckedContinuation { continuation in recordingContinuation = continuation }
    }

    func updateEntityConsumption(
        id: UUID,
        positionSeconds: Double?,
        activitySeconds: Double?,
        completed: Bool?
    ) async throws {}

    func reportEntityProgress(
        id: UUID,
        request: EntityProgressUpdateRequest
    ) async throws {}

    func waitUntilRecordingStarts() async {
        guard recordingContinuation == nil else { return }
        await withCheckedContinuation { continuation in
            recordingStartedContinuation = continuation
        }
    }

    func finishRecording() {
        recordingContinuation?.resume()
        recordingContinuation = nil
    }
}
