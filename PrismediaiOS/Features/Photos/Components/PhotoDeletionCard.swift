import SwiftUI

/// How far deleting photos has come, with a way to keep the rest.
struct PhotoDeletionCard: View {
    let deletion: PhotoDeletion

    var body: some View {
        VStack(spacing: PrismediaSpacing.small) {
            HStack {
                Text("Deleting").font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(deletion.finished) of \(deletion.total)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
                Button("Stop", systemImage: "stop.fill") { deletion.stop() }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
            }
            ProgressView(value: Double(deletion.finished), total: Double(max(1, deletion.total)))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, PrismediaSpacing.large)
        .padding(.bottom, PrismediaSpacing.medium)
        .padding(.top, PrismediaSpacing.extraSmall)
        .frame(maxWidth: 420)
        .glassEffect(.regular, in: .rect(cornerRadius: PrismediaRadius.card))
        .padding(PrismediaSpacing.large)
        .accessibilityElement(children: .contain)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Deletion") {
        @Previewable @State var deletion = PhotoDeletion()
        PhotosPreview { _ in
            PhotoDeletionCard(deletion: deletion)
                .task {
                    await deletion.delete(PhotosPreviewLibrary.photos, with: PhotosPreviewService(scenario: .loading))
                }
        }
    }
#endif
