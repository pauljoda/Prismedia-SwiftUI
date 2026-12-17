import Foundation

@MainActor
enum EntityImageViewerRouteSessionFactory {
    static func make(
        for link: EntityLink,
        sequenceLoader: (any EntityMediaSequenceLoading)?
    ) -> EntityImageViewerSession? {
        guard link.kind == .image, link.intent != .metadata else { return nil }

        let sequence = link.mediaPosition?.sequence ?? link.mediaSequence
        let selectedID = link.mediaPosition?.selectedID ?? link.entityID
        let selected =
            sequence?.items.first { $0.id == selectedID }
            ?? link.sourceThumbnail.flatMap { $0.id == link.entityID ? $0 : nil }
            ?? EntityThumbnail(
                id: link.entityID,
                kind: .image,
                title: link.thumbnailPreview?.title ?? "Image",
                subtitle: link.thumbnailPreview?.subtitle,
                parentEntityID: link.parentEntityID,
                parentKind: link.parentKind,
                coverURL: link.thumbnailPreview?.artworkPath
            )
        let session = EntityImageViewerSession(
            selected: selected,
            sequence: sequence,
            sequenceLoader: sequenceLoader
        )
        session.routePosition = link.mediaPosition
        return session
    }
}
