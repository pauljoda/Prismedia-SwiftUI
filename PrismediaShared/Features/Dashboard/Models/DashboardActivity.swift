import Foundation

/// A shelf entry remains usable even if its optional artwork or parent lookup fails.
struct DashboardActivity: Identifiable, Sendable {
    let item: EntityThumbnail
    let title: String
    let subtitle: String
    let backdrop: String?
    let intent: EntityNavigationIntent
    let isListening: Bool

    var id: UUID { item.id }
    var fraction: Double {
        let progress = isListening ? item.listeningProgress ?? item.progress : item.progress
        return min(1, max(0, progress ?? 0))
    }

    var verb: String {
        switch intent {
        case .playback: "Continue watching"
        case .resumeBook: isListening ? "Continue listening" : "Continue reading"
        default: "Continue"
        }
    }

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

    @MainActor
    init(item: EntityThumbnail, detail: EntityDetail? = nil, seriesTitle: String? = nil) {
        self.item = item
        let progress = detail?.capability(EntityProgressCapability.self)
        isListening = item.kind == .book && (
            detail?.bookFormat == .audio || progress?.lastModality == .listening
                || (progress == nil && (item.listeningProgress ?? 0) > 0 && (item.progress ?? 0) == 0)
        )
        let showsParent = item.parentKind == .comicSeries
            || (item.kind == .bookChapter && item.parentKind == .book)
        let series = seriesTitle ?? (showsParent ? item.subtitle : nil)
        title = series ?? item.title
        switch item.kind {
        case .movie, .video, .videoEpisode:
            intent = .playback
            backdrop = detail.flatMap { EntityDetailPresentation(detail: $0).heroPath }
            subtitle = Self.videoSummary(item: item, detail: detail)
        case .comicSeries, .comicVolume, .comicInstallment, .book, .bookChapter:
            intent = .resumeBook
            backdrop = nil
            let position = isListening ? progress : progress?.readingPosition
            let label = ReadingProgressPresentation(singleFileProgress: position)?.positionLabel
            let context = [item.subtitle == series ? nil : item.subtitle, series == nil ? nil : item.title, label]
            subtitle = context.compactMap { $0 }.joined(separator: " · ")
        default:
            intent = .detail
            backdrop = nil
            subtitle = item.subtitle ?? item.kind.displayLabel
        }
    }

    private static func videoSummary(item: EntityThumbnail, detail: EntityDetail?) -> String {
        let duration = item.durationSeconds
            ?? AudiobookDurationParser.seconds(from: detail?.capability(EntityTechnicalCapability.self)?.duration)
        let position = item.resumeSeconds ?? detail?.capability(EntityConsumptionCapability.self)?.resumableSeconds
        var remaining: String?
        if let duration, duration.isFinite, duration > 0 {
            let left = duration - (position ?? duration * (item.progress ?? 0))
            if left > 0 { remaining = "\(DurationPresentation.activity(left.rounded(.up))) left" }
        }
        let dates = detail?.capability(EntityItemsCapability<EntityDate>.self)?.items ?? []
        let release = EntityDateMilestonePolicy.sorted(dates).first { date in
            date.type == .release || date.type == .premiere || date.type == .theatricalRelease || date.type == .air
        }
        let year = release.map { String($0.value.prefix(4)) }
        return [item.subtitle ?? year, remaining].compactMap { $0 }.joined(separator: " · ")
    }
}
