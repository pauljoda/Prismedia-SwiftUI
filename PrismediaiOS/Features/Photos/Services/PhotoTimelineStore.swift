import Foundation
import Observation

/// The timeline of one page, whose photos load as they come into view. Days and photo shapes arrive first, so
/// the whole page can be laid out; photos and covers fill in by position afterwards.
@Observable
@MainActor
final class PhotoTimelineStore {
    enum Phase: Equatable {
        case loading
        case ready
        case failed(String)
        /// The server has no photo pages yet.
        case unsupported
    }

    /// Photos that something on screen shows. They have to be read again for each timeline that arrives.
    struct Need<Photos: Hashable>: Hashable {
        let photos: Photos
        let revision: Int
    }

    static let pageSize = 100
    /// Pages kept in memory; the ones loaded longest ago are dropped first.
    private static let pageLimit = 40
    /// Days a single cover request may ask for.
    private static let coverLimit = 31
    /// Shortest time between reloads caused by the library changing while the page is open.
    private static let refreshInterval = Duration.seconds(5)

    private(set) var timeline = PhotoTimeline(PhotoTimelineResponse(days: []))
    private(set) var phase = Phase.loading
    /// Raised with each timeline that arrives.
    private(set) var revision = 0
    /// Why photos inside the timeline could not be loaded.
    private(set) var photoError: String?
    /// Position of the photo in the viewer, if it is open. Positions stay as they are meanwhile, even if the
    /// library changes.
    var viewedPosition: Int?
    /// Whether the library changed since the timeline was loaded.
    @ObservationIgnored private(set) var isOutdated = false

    private var pages: [Int: [EntityThumbnail]] = [:]
    private var covers: [LocalDay: EntityThumbnail] = [:]
    @ObservationIgnored private var pageOrder: [Int] = []
    /// Pages that are shown as they are until they have been read again.
    @ObservationIgnored private var stalePages: Set<Int> = []
    @ObservationIgnored private var pageLoads: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored private var requestedCovers: Set<LocalDay> = []
    @ObservationIgnored private var filters = PhotoFilters()
    /// Raised when a timeline is asked for, so that answers for an earlier one are ignored.
    @ObservationIgnored private var request = 0
    @ObservationIgnored private var loadedAt = ContinuousClock.now
    /// Replaced when the person signs in again or changes what they allow to be shown.
    @ObservationIgnored var service: any PhotoTimelineLoading

    init(service: any PhotoTimelineLoading) {
        self.service = service
    }

    /// Loads the timeline for some filters. The previous one stays visible until the new one arrives.
    func load(_ filters: PhotoFilters) async {
        self.filters = filters
        request += 1
        let current = request
        pageLoads.values.forEach { $0.cancel() }
        pageLoads = [:]
        requestedCovers = []
        loadedAt = .now
        isOutdated = false
        if phase != .ready { phase = .loading }
        do {
            let timeline = try await service.timeline(filters)
            guard current == request else { return }
            if timeline == self.timeline {
                // Only details such as ratings can differ, so photos stay visible until they are read again.
                stalePages = Set(pages.keys)
            } else {
                self.timeline = timeline
                pages = [:]
                pageOrder = []
                stalePages = []
            }
            covers = [:]
            photoError = nil
            phase = .ready
            revision += 1
        } catch {
            guard current == request, !Task.isCancelled else { return }
            phase =
                (error as? PrismediaAPIError)?.isMissingRoute == true
                ? .unsupported : .failed(error.localizedDescription)
        }
    }

    func reload() async {
        await load(filters)
    }

    /// Identifies the task that loads some photos.
    func need<Photos: Hashable>(_ photos: Photos) -> Need<Photos> { Need(photos: photos, revision: revision) }

    /// The photo at a position, once loaded.
    func photo(at position: Int) -> EntityThumbnail? {
        guard let page = pages[position / Self.pageSize] else { return nil }
        let index = position % Self.pageSize
        return page.indices.contains(index) ? page[index] : nil
    }

    /// The day that holds a position.
    func day(at position: Int) -> PhotoDay? {
        timeline.days.first { $0.positions.contains(position) }
    }

    /// The photo that represents a day, once loaded.
    func cover(for day: LocalDay) -> EntityThumbnail? {
        covers[day]
    }

    /// Where a loaded photo is.
    func position(of photoID: UUID) -> Int? {
        for (page, photos) in pages {
            if let index = photos.firstIndex(where: { $0.id == photoID }) { return page * Self.pageSize + index }
        }
        return nil
    }

    /// Loads the photos at some positions that are not here yet.
    func loadPhotos(at positions: Range<Int>) async {
        let positions = positions.clamped(to: 0..<timeline.total)
        guard !positions.isEmpty else { return }
        let needed = positions.lowerBound / Self.pageSize...(positions.upperBound - 1) / Self.pageSize
        let loads = needed.filter { pages[$0] == nil || stalePages.contains($0) }.map(loadPage)
        for load in loads { await load.value }
    }

    /// Reads loaded photos again, after a change made elsewhere.
    func refreshPhotos(_ photoIDs: some Sequence<UUID>) async {
        let changed = Set(photoIDs)
        let loads = pages.filter { $0.value.contains { changed.contains($0.id) } }.map { loadPage($0.key) }
        for load in loads { await load.value }
    }

    /// Reads every photo at some positions, without keeping them.
    func readPhotos(at positions: Range<Int>) async throws -> [EntityThumbnail] {
        var photos: [EntityThumbnail] = []
        for offset in stride(from: positions.lowerBound, to: positions.upperBound, by: Self.pageSize) {
            photos += try await service.photos(
                filters, offset: offset, limit: min(Self.pageSize, positions.upperBound - offset)
            ).items
        }
        return photos
    }

    /// The loaded photos at some positions, with their days.
    func photos(in positions: ClosedRange<Int>) -> [(photo: EntityThumbnail, day: LocalDay?)] {
        timeline.days.filter { $0.positions.overlaps(positions) }.flatMap { day in
            day.positions.clamped(to: Range(positions)).compactMap { position in
                photo(at: position).map { ($0, day.date) }
            }
        }
    }

    /// Loads the covers of days that do not have one yet.
    func loadCovers(for days: [LocalDay]) async {
        let current = request
        let missing = days.filter { covers[$0] == nil && !requestedCovers.contains($0) }
        requestedCovers.formUnion(missing)
        for batch in missing.batches(of: Self.coverLimit) {
            do {
                let loaded = try await service.covers(filters, days: batch)
                guard current == request else { return }
                covers.merge(loaded) { _, new in new }
            } catch {
                guard current == request else { return }
                requestedCovers.subtract(batch)
                if !Task.isCancelled { photoError = error.localizedDescription }
            }
        }
    }

    /// Applies a saved change to a photo wherever it is shown.
    func update(_ photoID: UUID, _ change: (inout EntityThumbnail) -> Void) {
        for (page, photos) in pages {
            if let index = photos.firstIndex(where: { $0.id == photoID }) { change(&pages[page]![index]) }
        }
        for (day, photo) in covers where photo.id == photoID { change(&covers[day]!) }
    }

    private func loadPage(_ page: Int) -> Task<Void, Never> {
        if let running = pageLoads[page] { return running }
        let current = request
        let load = Task {
            do {
                let loaded = try await service.photos(filters, offset: page * Self.pageSize, limit: Self.pageSize)
                guard current == request else { return }
                pageLoads[page] = nil
                accept(loaded, as: page)
            } catch {
                guard current == request else { return }
                pageLoads[page] = nil
                photoError = error.localizedDescription
            }
        }
        pageLoads[page] = load
        return load
    }

    private func accept(_ loaded: PhotoPage, as page: Int) {
        if loaded.totalCount != timeline.total {
            // Photos were added or removed, so positions no longer line up.
            isOutdated = true
            if viewedPosition != nil { return }
            if loadedAt.duration(to: .now) > Self.refreshInterval {
                Task { await reload() }
                return
            }
        }
        pages[page] = loaded.items
        stalePages.remove(page)
        pageOrder.removeAll { $0 == page }
        pageOrder.append(page)
        if pageOrder.count > Self.pageLimit { pages[pageOrder.removeFirst()] = nil }
        photoError = nil
    }
}
