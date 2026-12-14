import SwiftUI

/// One photo of a group with what sets it apart. Tapping the photo decides whether it is kept.
struct PhotoGroupMemberCard: View {
    let member: PhotoGroupMember
    let facts: [PhotoGroupFact]
    let isBest: Bool
    let isKept: Bool
    let toggle: () -> Void
    let open: () -> Void
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Button(action: toggle) {
                PhotoThumbnailImage(photo: member.photo, size: CGSize(width: width, height: width * 0.8))
                    .opacity(isKept ? 1 : 0.35)
                    .overlay(alignment: .topLeading) {
                        if isBest { badge("Best", systemImage: "sparkles") }
                    }
                    .overlay(alignment: .bottomLeading) {
                        if isKept {
                            badge("Keep", systemImage: "checkmark")
                        } else {
                            badge("Trash", systemImage: "trash").foregroundStyle(PrismediaColor.destructive)
                        }
                    }
                    .clipShape(.rect(cornerRadius: PrismediaRadius.control))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(member.photo.title)
            .accessibilityValue(isKept ? "Keep" : "Trash")
            .accessibilityHint("Switches between Keep and Trash")
            .overlay(alignment: .topTrailing) {
                Button("Open", systemImage: "arrow.up.left.and.arrow.down.right", action: open)
                    .labelStyle(.iconOnly)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(PrismediaColor.onMedia)
                    .frame(width: 30, height: 30)
                    .background(PrismediaColor.mediaOverlayGlassTint, in: .circle)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
            }
            Grid(alignment: .leading, horizontalSpacing: PrismediaSpacing.small, verticalSpacing: 3) {
                ForEach(facts) { fact in
                    GridRow {
                        Text(fact.title).foregroundStyle(PrismediaColor.textSecondary)
                        Text(fact.value)
                            .fontWeight(fact.isBest ? .semibold : .regular)
                            .foregroundStyle(fact.isBest ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            .font(.footnote.monospacedDigit())
        }
        .frame(width: width, alignment: .leading)
        .animation(.snappy(duration: 0.15), value: isKept)
    }

    private func badge(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, PrismediaSpacing.small)
            .padding(.vertical, PrismediaSpacing.extraSmall)
            .background(PrismediaColor.mediaOverlayGlassTint, in: .rect(cornerRadius: PrismediaRadius.badge))
            .padding(PrismediaSpacing.small)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Group Member") {
        PhotosPreview { _ in
            let members = PhotosPreviewLibrary.groups[0].members
            HStack(alignment: .top) {
                ForEach(members.prefix(2)) { member in
                    PhotoGroupMemberCard(
                        member: member, facts: PhotoGroupFacts.copy(member, among: members),
                        isBest: member == members[0],
                        isKept: member == members[0], toggle: {}, open: {}, width: 170)
                }
            }
        }
    }
#endif
