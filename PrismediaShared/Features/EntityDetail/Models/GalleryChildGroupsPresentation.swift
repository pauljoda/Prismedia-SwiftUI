import Foundation

struct GalleryChildGroupsPresentation: Equatable, Sendable {
    let galleryID: UUID
    let subGalleries: [EntityThumbnail]
    let images: [EntityThumbnail]
    let remainingGroups: [EntityGroup]

    static func isAvailable(for parentKind: EntityKind) -> Bool {
        parentKind == .gallery
    }

    init(galleryID: UUID, groups: [EntityGroup]) {
        self.galleryID = galleryID
        subGalleries = Self.uniqueEntities(in: groups.filter { $0.kind == .gallery })
        // Preserve server order for ties and items without an explicit position.
        images = Self.uniqueEntities(in: groups.filter { $0.kind == .image })
            .sorted { ($0.sortOrder ?? .max) < ($1.sortOrder ?? .max) }
        remainingGroups = groups.filter { ![.gallery, .image].contains($0.kind) }
    }

    var minimumColumnWidth: CGFloat {
        #if os(tvOS)
            PrismediaLayout.televisionGridMinimumWidth
        #else
            150
        #endif
    }

    private var initialDisplayMode: EntityGridDisplayMode {
        #if os(tvOS)
            .grid
        #else
            .wall
        #endif
    }

    var imageGridConfiguration: EntityGridConfiguration {
        EntityGridConfiguration(
            title: "Images",
            query: EntityListQuery(kind: .image),
            minimumColumnWidth: minimumColumnWidth,
            defaultDisplayMode: initialDisplayMode,
            availableDisplayModes: [.wall, .grid, .feed],
            preferencesID: "gallery-\(galleryID.uuidString.lowercased())-images"
        )
    }

    func viewingSequence(allowsNsfwContent: Bool) -> EntityMediaSequence {
        let configuration = imageGridConfiguration
        return StaticEntityGridLoader(items: images, allowsNsfwContent: allowsNsfwContent).imageSequence(
            query: configuration.defaultControls().applying(to: configuration.query), search: nil
        )
    }

    var isEmpty: Bool {
        subGalleries.isEmpty && images.isEmpty && remainingGroups.isEmpty
    }

    private static func uniqueEntities(in groups: [EntityGroup]) -> [EntityThumbnail] {
        var seen = Set<UUID>()
        return groups.flatMap(\.entities).filter { seen.insert($0.id).inserted }
    }
}
