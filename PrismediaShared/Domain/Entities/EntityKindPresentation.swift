import Foundation

/// Platform-neutral presentation metadata generated from one backend Entity-kind definition.
public struct EntityKindPresentation: Hashable, Sendable {
    public let icon: EntityKindIcon
    public let referenceIcon: EntityKindIcon
    public let thumbnailWidth: Int
    public let thumbnailHeight: Int
    public let paper: EntityPaper
    public let artworkFit: EntityArtworkFit
    public let artworkSurface: EntityArtworkSurface

    public init(
        icon: EntityKindIcon,
        referenceIcon: EntityKindIcon,
        thumbnailWidth: Int,
        thumbnailHeight: Int,
        paper: EntityPaper,
        artworkFit: EntityArtworkFit,
        artworkSurface: EntityArtworkSurface
    ) {
        self.icon = icon
        self.referenceIcon = referenceIcon
        self.thumbnailWidth = thumbnailWidth
        self.thumbnailHeight = thumbnailHeight
        self.paper = paper
        self.artworkFit = artworkFit
        self.artworkSurface = artworkSurface
    }
}
