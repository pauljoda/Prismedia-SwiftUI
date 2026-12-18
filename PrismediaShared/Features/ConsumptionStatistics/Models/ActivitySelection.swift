import Foundation

/// Retained by the adaptive router so the same section and filters survive a fold.
struct ActivitySelection: Equatable, Sendable {
    var section: ActivitySection = .stats
    var search = ""
    var media: EntityKind?
    var event: StatisticsEventFilter = .all
    var day: DateInterval?
    var dismissed = false

    var term: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }

    static let kinds: [EntityKind] = [
        .movie, .videoEpisode, .videoSeason, .videoSeries, .video,
        .audioTrack, .audioLibrary, .book, .bookChapter,
        .comicSeries, .comicVolume, .comicInstallment, .gallery, .image
    ]
}
