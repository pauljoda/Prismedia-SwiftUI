import Foundation

/// Search scope shared by discovery presets, typed searches and subsequent result pages.
public struct SearchHubFilterState: Equatable, Hashable, Sendable {
    public var selectedKinds: Set<EntityKind>
    public var minimumRating: Int?
    public var dateFrom: Date?
    public var dateTo: Date?
    public var status: String?
    public var favorite: Bool
    public var hasFile: Bool?
    public var organized: Bool?
    public var durationMaxSeconds: Int?
    public var libraryRoot: RequestLibraryRoot?
    /// Preserve the labels for selected people and tags even when the picker is dismissed.
    public var relations: [EntityThumbnail]

    public init(
        selectedKinds: Set<EntityKind> = SearchHubKindCatalog.allKinds,
        minimumRating: Int? = nil,
        dateFrom: Date? = nil,
        dateTo: Date? = nil,
        status: String? = nil,
        favorite: Bool = false,
        hasFile: Bool? = nil,
        organized: Bool? = nil,
        durationMaxSeconds: Int? = nil,
        libraryRoot: RequestLibraryRoot? = nil,
        relations: [EntityThumbnail] = []
    ) {
        self.selectedKinds = selectedKinds.isEmpty ? SearchHubKindCatalog.allKinds : selectedKinds
        self.minimumRating = minimumRating
        self.dateFrom = dateFrom
        self.dateTo = dateTo
        self.status = status
        self.favorite = favorite
        self.hasFile = hasFile
        self.organized = organized
        self.durationMaxSeconds = durationMaxSeconds
        self.libraryRoot = libraryRoot
        self.relations = relations
    }

    public var isDefault: Bool {
        activeFilterCount == 0
    }

    public var activeFilterCount: Int {
        let criteria = [
            selectedKinds != SearchHubKindCatalog.allKinds, minimumRating != nil,
            dateFrom != nil, dateTo != nil, status != nil, favorite,
            hasFile != nil, organized != nil, durationMaxSeconds != nil, libraryRoot != nil,
        ]
        return criteria.count(where: { $0 }) + relations.count
    }

    /// An unstarted item has a progress model. A person or a tag cannot be unstarted.
    var matchingKinds: [EntityKind] {
        SearchHubKindCatalog.kinds.filter { kind in
            selectedKinds.contains(kind) && (status == nil || kind.definition?.engagementMode != EntityEngagementMode.none)
        }
    }

    /// The first choice narrows all types to one. Removing the last restores the full scope.
    mutating func chooseKind(_ kind: EntityKind) {
        if selectedKinds == SearchHubKindCatalog.allKinds {
            selectedKinds = [kind]
        } else if selectedKinds == [kind] {
            selectedKinds = SearchHubKindCatalog.allKinds
        } else {
            toggle(kind)
        }
    }

    public mutating func toggle(_ kind: EntityKind) {
        if selectedKinds.contains(kind) {
            guard selectedKinds.count > 1 else { return }
            selectedKinds.remove(kind)
        } else {
            selectedKinds.insert(kind)
        }
    }

    public mutating func setDateFrom(_ date: Date?) {
        dateFrom = date.map { Calendar.autoupdatingCurrent.startOfDay(for: $0) }
        if let dateFrom, let dateTo, dateFrom > dateTo {
            self.dateTo = dateFrom
        }
    }

    public mutating func setDateTo(_ date: Date?) {
        dateTo = date.map { Calendar.autoupdatingCurrent.startOfDay(for: $0) }
        if let dateFrom, let dateTo, dateTo < dateFrom {
            self.dateFrom = dateTo
        }
    }

    public mutating func reset() {
        self = SearchHubFilterState()
    }

    public func includes(_ item: EntityThumbnail, calendar: Calendar = .autoupdatingCurrent) -> Bool {
        guard selectedKinds.contains(item.kind) else { return false }
        if let minimumRating, (item.rating ?? Int.min) < minimumRating { return false }

        if let dateFrom {
            guard let createdAt = item.createdAt, createdAt >= calendar.startOfDay(for: dateFrom) else {
                return false
            }
        }

        if let dateTo {
            guard let createdAt = item.createdAt else { return false }
            let start = calendar.startOfDay(for: dateTo)
            guard let exclusiveEnd = calendar.date(byAdding: .day, value: 1, to: start) else {
                return false
            }
            if createdAt >= exclusiveEnd { return false }
        }

        return true
    }
}
