import XCTest

@testable import PrismediaCore

final class VideoPlayerInteractionTests: XCTestCase {
    func testFullscreenFollowsDisplayedDimensionsBeforeEncodedDimensions() {
        let stream = VideoPlaybackDisplayMetadata(dynamicRange: .sdr, width: 1920, height: 1080)
        let policy = VideoFullscreenOrientationPolicy.self
        XCTAssertFalse(policy.prefersLandscape(picture: CGSize(width: 1080, height: 1920), metadata: stream))
        XCTAssertTrue(policy.prefersLandscape(picture: .zero, metadata: stream))
        XCTAssertFalse(policy.prefersLandscape(picture: .zero, metadata: nil))
        XCTAssertFalse(policy.prefersLandscape(picture: CGSize(width: 720, height: 720), metadata: stream))
        XCTAssertTrue(policy.prefersLandscape(picture: CGSize(width: 1280, height: 720), metadata: nil))
        XCTAssertFalse(policy.prefersLandscape(
            picture: .zero, metadata: .init(dynamicRange: .sdr, width: 720, height: 1280)))
    }

    func testQuarterTurnsRecomputeTheFittedVideoCanvasAfterAWindowChange() {
        let outer = CGSize(width: 390, height: 830)
        let inner = CGSize(width: 960, height: 680)
        var rotation = VideoPictureRotation()

        rotation.turnClockwise()
        XCTAssertEqual(rotation.canvas(in: outer), CGSize(width: outer.height, height: outer.width))
        XCTAssertEqual(rotation.canvas(in: inner), CGSize(width: inner.height, height: inner.width))
        rotation.turnClockwise()
        XCTAssertEqual(rotation.canvas(in: inner), inner)
        rotation.turnClockwise()
        XCTAssertEqual(rotation.canvas(in: outer), CGSize(width: outer.height, height: outer.width))
        rotation.turnClockwise()
        XCTAssertEqual(rotation, VideoPictureRotation())
    }

    func testTVPlaybackChromeUsesThreeSecondsAndSuspendsOutsideActivePlayback() {
        XCTAssertEqual(VideoPlayerChromePolicy.tvAutoHideDelay, .seconds(3))
        XCTAssertTrue(
            VideoPlayerChromePolicy.shouldAutoHide(
                isPlaying: true,
                optionsPresented: false
            )
        )
        XCTAssertFalse(
            VideoPlayerChromePolicy.shouldAutoHide(
                isPlaying: false,
                optionsPresented: false
            )
        )
        XCTAssertFalse(
            VideoPlayerChromePolicy.shouldAutoHide(
                isPlaying: true,
                optionsPresented: true
            )
        )
        XCTAssertFalse(
            VideoPlayerChromePolicy.shouldAutoHide(
                isPlaying: true,
                optionsPresented: false,
                isScrubbing: true
            )
        )
    }

    func testDetailMarkerOnlySeeksTheVideoOwnedByTheVisibleDetail() {
        let videoID = UUID()

        XCTAssertTrue(
            EntityMarkerSeekPolicy.canSeek(
                resolvedVideoID: videoID,
                activeVideoID: videoID
            )
        )
        XCTAssertFalse(
            EntityMarkerSeekPolicy.canSeek(
                resolvedVideoID: videoID,
                activeVideoID: UUID()
            )
        )
        XCTAssertFalse(
            EntityMarkerSeekPolicy.canSeek(
                resolvedVideoID: nil,
                activeVideoID: videoID
            )
        )
    }

    func testPlayerDoesNotUnlockBeforeCachedOptionsAreReady() {
        XCTAssertFalse(
            VideoPlaybackReadiness.isInteractive(
                playerReady: true,
                optionsReady: false
            ))
        XCTAssertTrue(
            VideoPlaybackReadiness.isInteractive(
                playerReady: true,
                optionsReady: true
            ))
    }

    func testFreshDetailResumeOverridesThumbnailFallbackIncludingResetToZero() {
        XCTAssertEqual(
            VideoInitialResumePosition.resolve(
                detailResumeSeconds: 0,
                detailCompletedAt: nil,
                thumbnailResumeSeconds: 120
            ),
            0
        )
        XCTAssertEqual(
            VideoInitialResumePosition.resolve(
                detailResumeSeconds: nil,
                detailCompletedAt: nil,
                thumbnailResumeSeconds: 120
            ),
            120
        )
    }

    func testCompletedDetailDoesNotResumeFromTerminalDetailOrThumbnailProgress() {
        XCTAssertEqual(
            VideoInitialResumePosition.resolve(
                detailResumeSeconds: 1_799,
                detailCompletedAt: "2026-08-30T12:00:00Z",
                thumbnailResumeSeconds: 1_799
            ),
            0
        )
    }

    func testPageExitTransfersPlaybackOwnershipOnlyToIntentionalPictureInPicture() {
        XCTAssertFalse(
            VideoPlaybackPageExitPolicy.shouldReleasePlayback(
                pictureInPictureIsActiveOrStarting: true
            ))
        XCTAssertTrue(
            VideoPlaybackPageExitPolicy.shouldReleasePlayback(
                pictureInPictureIsActiveOrStarting: false
            ))
    }

    func testPausedScanEscalatesThroughSupportedRatesPerDirection() {
        XCTAssertEqual(
            VideoPlaybackScanPolicy.nextRate(
                currentSide: nil,
                currentRate: 2,
                direction: .right
            ),
            2
        )
        XCTAssertEqual(
            VideoPlaybackScanPolicy.nextRate(
                currentSide: .right,
                currentRate: 2,
                direction: .right
            ),
            4
        )
        XCTAssertEqual(
            VideoPlaybackScanPolicy.nextRate(
                currentSide: .right,
                currentRate: 4,
                direction: .right
            ),
            8
        )
        XCTAssertEqual(
            VideoPlaybackScanPolicy.nextRate(
                currentSide: .right,
                currentRate: 8,
                direction: .right
            ),
            16
        )
        XCTAssertEqual(
            VideoPlaybackScanPolicy.nextRate(
                currentSide: .right,
                currentRate: 16,
                direction: .right
            ),
            32
        )
        XCTAssertEqual(
            VideoPlaybackScanPolicy.nextRate(
                currentSide: .right,
                currentRate: 32,
                direction: .right
            ),
            32
        )
        XCTAssertEqual(
            VideoPlaybackScanPolicy.nextRate(
                currentSide: .right,
                currentRate: 8,
                direction: .left
            ),
            2
        )
    }

    func testScrubTranslationMovesPendingTimeAndClampsToRuntime() {
        XCTAssertEqual(
            VideoPlaybackScrubPolicy.targetTime(
                origin: 45,
                translation: 1_000,
                duration: 90
            ),
            49.5,
            accuracy: 0.001
        )
        XCTAssertEqual(
            VideoPlaybackScrubPolicy.targetTime(
                origin: 5,
                translation: -10_000,
                duration: 90
            ),
            0
        )
        XCTAssertEqual(
            VideoPlaybackScrubPolicy.targetTime(
                origin: 85,
                translation: 10_000,
                duration: 90
            ),
            90
        )
    }

    func testOnlyPlayingOrWaitingVideoNeedsVisiblePictureInPictureHandoff() {
        XCTAssertTrue(
            VideoPlaybackVisibilityPolicy.shouldEnterPictureInPicture(
                isPlaying: true,
                isWaiting: false,
                playerRate: 0
            ))
        XCTAssertTrue(
            VideoPlaybackVisibilityPolicy.shouldEnterPictureInPicture(
                isPlaying: false,
                isWaiting: true,
                playerRate: 0
            ))
        XCTAssertTrue(
            VideoPlaybackVisibilityPolicy.shouldEnterPictureInPicture(
                isPlaying: false,
                isWaiting: false,
                playerRate: 1
            ))
        XCTAssertFalse(
            VideoPlaybackVisibilityPolicy.shouldEnterPictureInPicture(
                isPlaying: false,
                isWaiting: false,
                playerRate: 0
            ))
    }

}
