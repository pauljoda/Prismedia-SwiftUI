import Foundation

/// Event snapshots are historical. Resume actions always use the latest thumbnail or detail.
@MainActor
struct PersonalActivityService {
    let loader: any PersonalActivityLoading

    func load(_ selection: ActivitySelection, after page: ActivityPage? = nil) async throws -> ActivityPage {
        let limit = 40
        if selection.section == .resume {
            var query = DashboardCatalog.continueQuery
            query.kind = selection.media
            query.dismissed = selection.dismissed
            query.cursor = page?.nextCursor
            let result = try await loader.unfinished(query, search: selection.term, limit: limit)
            return ActivityPage(
                entries: result.items.map { ActivityEntry(item: $0, event: nil) },
                nextCursor: result.nextCursor
            )
        }

        let offset = page?.nextOffset ?? 0
        let result = try await loader.history(ConsumptionHistoryQuery(
            search: selection.term, kind: selection.media, event: selection.event.kind,
            window: selection.day, offset: offset, limit: limit
        ))
        try Task.checkCancellation()
        let ids = Set(result.items.map(\.entityID))
        let thumbnails: [EntityThumbnail]
        do {
            thumbnails = try await loader.loadThumbnails(ids: Array(ids))
        } catch let error as PrismediaAPIError {
            switch error {
            case .httpStatus(401, _), .httpStatus(403, _), .redirectedToSignIn:
                throw error
            default:
                thumbnails = []
            }
        } catch {
            try Task.checkCancellation()
            thumbnails = []
        }
        try Task.checkCancellation()
        let byID = Dictionary(thumbnails.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return ActivityPage(
            entries: result.items.map { event in
                if let item = byID[event.entityID] { return ActivityEntry(item: item, event: event) }
                let fallback = EntityThumbnail(
                    id: event.entityID, kind: event.entityKind, title: event.entityTitle, coverURL: event.coverURL
                )
                return ActivityEntry(item: fallback, event: event, detailOnly: true)
            },
            nextOffset: result.hasMore && !result.items.isEmpty ? offset + result.items.count : nil
        )
    }
}
