import SwiftUI

/// Starts with the first visible image in the gallery's own order. Child galleries open separately.
struct GalleryViewingAction: View {
    @Environment(PrismediaAppRouter.self) private var router
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(\.artworkPrimaryAccent) private var accent
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    let detail: EntityDetail

    var body: some View {
        let sequence = GalleryChildGroupsPresentation(galleryID: detail.id, groups: detail.childrenByKind)
            .viewingSequence(allowsNsfwContent: environment.allowsNsfwContent)
        if let first = sequence.items.first {
            PrismediaButton(
                sequence.items.count == 1 ? "View Image" : "View Images",
                systemImage: "photo.on.rectangle.angled",
                variant: .prominent,
                form: form,
                primaryTint: accent
            ) {
                router.open(entity: first, within: sequence)
            }
            .accessibilityHint("Starts with the first image in this gallery")
            .accessibilityIdentifier("gallery.view-images")
        }
    }

    private var form: PrismediaButtonForm {
        #if os(iOS)
            horizontalSizeClass == .compact ? .fill : .automatic
        #else
            .automatic
        #endif
    }
}

#if DEBUG
    #Preview("Gallery action") {
        let detail = EntityDetail(
            id: UUID(), kind: .gallery, title: "Night skies",
            parentEntityID: nil, sortOrder: nil, hasSourceMedia: true, capabilities: [],
            childrenByKind: [
                EntityGroup(kind: .image, label: "Images", entities: EntityImageViewerPreviewData.items, code: nil)
            ],
            relationships: []
        )
        PreviewShell(signedIn: true) {
            GalleryViewingAction(detail: detail)
        }
    }
#endif
