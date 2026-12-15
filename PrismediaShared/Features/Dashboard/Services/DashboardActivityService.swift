import Foundation

/// Only the three visible shortcuts need full artwork, page positions or comic ancestry.
@MainActor
struct DashboardActivityService {
    let loader: any EntityDetailLoading

    func load(_ item: EntityThumbnail) async -> DashboardActivity {
        let detail = try? await loader.loadEntity(id: item.id)
        var seriesTitle: String?
        let needsWorkTitle = (item.kind == .comicInstallment && item.parentKind != .comicSeries)
            || (item.kind == .bookChapter && item.parentKind != .book)
        if needsWorkTitle,
            let parentID = item.parentEntityID ?? detail?.parentEntityID, !Task.isCancelled,
            let parent = try? await loader.loadEntity(id: parentID) {
            if parent.kind == .comicVolume || parent.kind == .bookVolume,
                let seriesID = parent.parentEntityID, !Task.isCancelled {
                seriesTitle = try? await loader.loadEntity(id: seriesID).title
            } else if parent.kind == .comicSeries || parent.kind == .book {
                seriesTitle = parent.title
            }
        }
        return DashboardActivity(item: item, detail: detail, seriesTitle: seriesTitle)
    }
}
