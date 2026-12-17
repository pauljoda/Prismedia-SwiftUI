import SwiftUI

/// Jump within the live viewer sequence, keeping the active thumbnail visible as pages arrive.
struct EntityImageFilmstrip: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fold: CGRect?
    let session: EntityImageViewerSession
    let onInteraction: (Bool) -> Void

    private var side: CGFloat {
        max(PrismediaLayout.minimumHitTarget, 44)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: PrismediaSpacing.extraSmall) {
                    ForEach(session.sequence.items) { image in
                        thumbnail(image)
                    }
                }
                .padding(.horizontal, PrismediaSpacing.large)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.center, for: .alignment)
            .frame(height: side)
            // Keep the scrolling thumbnails within the safe width beside a vertical system toolbar.
            .clipped()
            .contentShape(Rectangle())
            .onScrollPhaseChange { _, phase in
                onInteraction(phase != .idle)
            }
            .onChange(of: session.currentEntityID, initial: true) { previous, current in
                guard let current else { return }
                withAnimation(previous == nil || reduceMotion ? nil : .snappy) {
                    proxy.scrollTo(current, anchor: .center)
                }
            }
            .onChange(of: fold) {
                if let current = session.currentEntityID { proxy.scrollTo(current, anchor: .center) }
            }
        }
        .padding(.vertical, PrismediaSpacing.small)
        .padding(.leading, max(0, fold?.maxX ?? 0))
        .onBookFoldChange { fold = $0 }
        .accessibilityIdentifier("image-viewer.filmstrip")
    }

    private func thumbnail(_ image: EntityThumbnail) -> some View {
        let selected = image.id == session.currentEntityID
        let mask = RoundedRectangle(cornerRadius: PrismediaRadius.compact, style: .continuous)
        return Button {
            session.select(image.id)
            onInteraction(false)
        } label: {
            RemotePosterImage(
                path: image.coverThumbURL ?? image.bestCoverPath,
                fallbackSeed: image.title,
                maxPixelSize: Int(side * 3)
            )
            .frame(width: side, height: side)
            .clipShape(mask)
            .opacity(selected ? 1 : 0.78)
            .overlay {
                if selected {
                    mask.strokeBorder(PrismediaColor.onMedia, lineWidth: PrismediaLayout.focusRing)
                        .shadow(color: PrismediaColor.background, radius: 2)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(image.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("image-viewer.thumbnail.\(image.id.uuidString)")
    }
}

#if DEBUG
    #Preview("Image sequence") {
        let items = EntityImageViewerPreviewData.items
        PreviewShell(signedIn: true) {
            EntityImageFilmstrip(
                session: EntityImageViewerSession(selected: items[0], sequence: EntityMediaSequence(items: items)),
                onInteraction: { _ in }
            )
        }
    }
#endif
