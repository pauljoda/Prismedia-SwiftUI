import SwiftUI

/// Copies or repeated shots side by side, to choose which ones to keep.
struct PhotoGroupCard: View {
    @State private var width: CGFloat = 0
    let group: PhotoReviewGroup
    /// Whether the photos are copies of one photo instead of shots of one scene.
    let areCopies: Bool
    let isBusy: Bool
    let toggle: (UUID) -> Void
    let open: (Int) -> Void
    let keepAll: () -> Void
    let keepBest: () -> Void
    let settle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            HStack(spacing: PrismediaSpacing.medium) {
                Text(PhotoGroupFacts.title(of: group.members, areCopies: areCopies))
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if isWide { buttons.frame(maxWidth: 340) }
            }
            .padding(.horizontal, PrismediaSpacing.large)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                    ForEach(Array(group.members.enumerated()), id: \.element.id) { index, member in
                        PhotoGroupMemberCard(
                            member: member,
                            facts: areCopies
                                ? PhotoGroupFacts.copy(member, among: group.members)
                                : PhotoGroupFacts.shot(member, among: group.members),
                            isBest: index == 0, isKept: !group.rejected.contains(member.id),
                            toggle: { toggle(member.id) }, open: { open(index) }, width: memberWidth)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
            .scrollIndicators(.hidden)
            if !isWide { buttons.padding(.horizontal, PrismediaSpacing.large) }
        }
        .padding(.vertical, PrismediaSpacing.large)
        .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.card))
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
        .accessibilityElement(children: .contain)
    }

    /// Across an open iPhone the buttons go beside the title, which keeps them on one side of the fold.
    private var isWide: Bool { width >= PhotoGrid.wideWidth }

    private var buttons: some View {
        HStack(spacing: PrismediaSpacing.medium) {
            button("Keep All", systemImage: "checkmark", action: keepAll)
            if group.rejected.isEmpty {
                button("Keep Best", systemImage: "sparkles", action: keepBest)
            } else {
                button("Trash \(group.rejected.count)", systemImage: "trash", action: settle)
                    .foregroundStyle(PrismediaColor.destructive)
            }
        }
        .disabled(isBusy)
    }

    /// All photos of a group share the width if that leaves them large enough to compare. Otherwise two of
    /// them fit next to each other on any screen.
    private var memberWidth: CGFloat {
        func share(_ count: Int) -> CGFloat {
            (width - PrismediaSpacing.large * 2 - PrismediaSpacing.medium * CGFloat(count - 1)) / CGFloat(count)
        }
        return min(max(share(group.members.count), min(share(2), 260), 140), 420)
    }

    private func button(
        _ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(PrismediaColor.controlFill, in: .rect(cornerRadius: PrismediaRadius.control))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Group Cards") {
        @Previewable @State var group = PhotosPreviewLibrary.groups[0]
        PhotosPreview { _ in
            ScrollView {
                PhotoGroupCard(
                    group: group, areCopies: true, isBusy: false,
                    toggle: { group.rejected.formSymmetricDifference([$0]) },
                    open: { _ in }, keepAll: {}, keepBest: { group.keepBest() }, settle: {})
            }
        }
    }
#endif
