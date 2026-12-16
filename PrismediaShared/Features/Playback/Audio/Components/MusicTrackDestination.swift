import SwiftUI

/// A direct song URL and a song opened via its album share a queue. Never
/// replace a missing song with the first track of another release.
struct MusicTrackDestination<Content: View>: View {
    let detail: EntityDetail
    let loader: any EntityDetailLoading
    @ViewBuilder let content: (EntityDetail, UUID) -> Content
    @State private var album: EntityDetail?
    @State private var resolvedID: UUID?

    var body: some View {
        Group {
            if resolvedID == detail.id || detail.parentEntityID == nil {
                content(detail.parentEntityID == nil ? detail : album ?? detail, detail.id)
            } else {
                PrismediaLoadingView("Loading track…")
            }
        }
        .task(id: detail.id) {
            guard let parentID = detail.parentEntityID else { return }
            guard detail.hasSourceMedia, detail.capability(EntityFlagsCapability.self)?.isWanted != true else {
                album = nil
                resolvedID = detail.id
                return
            }
            let parent = try? await loader.loadEntity(id: parentID)
            guard !Task.isCancelled else { return }
            if let parent, parent.kind == .audioLibrary,
                MusicEntityProjection.tracks(in: parent).contains(where: { $0.id == detail.id })
            {
                album = parent
            } else {
                album = nil
            }
            resolvedID = detail.id
        }
    }
}
