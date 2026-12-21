import Foundation

/// Playback and reading destinations shared by Continue, History and Favorites.
struct DashboardActivity: Sendable {
    let item: EntityThumbnail
    let intent: EntityNavigationIntent
    let isListening: Bool

    var buttonTitle: String {
        switch intent {
        case .playback: "Resume"
        case .resumeBook: isListening ? "Resume listening" : "Resume reading"
        default: "Details"
        }
    }

    var symbol: String {
        switch intent {
        case .playback: "play.fill"
        case .resumeBook: isListening ? "headphones" : "book"
        default: "chevron.forward"
        }
    }

    var resumeLink: EntityLink { EntityLink(thumbnail: item, intent: intent) }
    var detailLink: EntityLink { EntityLink(thumbnail: item) }

    init(item: EntityThumbnail) {
        self.item = item
        isListening = item.kind == .book && (item.listeningProgress ?? 0) > 0 && (item.progress ?? 0) == 0
        intent = switch item.kind {
        case .movie, .video, .videoEpisode: .playback
        case .comicSeries, .comicVolume, .comicInstallment, .book, .bookChapter: .resumeBook
        default: .detail
        }
    }
}
