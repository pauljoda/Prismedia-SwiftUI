import SwiftUI

struct SearchHubKindSelector: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @Binding private var filters: SearchHubFilterState
    private let usesRegularLayout: Bool

    private let matchedKinds: Set<EntityKind>

    init(filters: Binding<SearchHubFilterState>, usesRegularLayout: Bool, matchedKinds: Set<EntityKind> = []) {
        self.matchedKinds = matchedKinds
        _filters = filters
        self.usesRegularLayout = usesRegularLayout
    }

    private var compact: Bool {
        #if os(iOS)
            !usesRegularLayout
        #else
            false
        #endif
    }

    var body: some View {
        if usesRegularLayout && !dynamicTypeSize.isAccessibilitySize {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 116), spacing: PrismediaSpacing.small)],
                alignment: .leading,
                spacing: PrismediaSpacing.small
            ) {
                kindButtons
            }
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: PrismediaSpacing.small) {
                    kindButtons
                }
                .padding(.vertical, PrismediaSpacing.extraExtraSmall)
            }
            .scrollIndicators(.hidden)
        }
    }

    /// Keep other filters reachable when the next page could still contain a match.
    private var orderedKinds: [EntityKind] {
        let kinds = SearchHubKindCatalog.kinds
        guard compact, !matchedKinds.isEmpty else { return kinds }
        return kinds.filter(matchedKinds.contains) + kinds.filter { !matchedKinds.contains($0) }
    }

    @ViewBuilder
    private var kindButtons: some View {
        ForEach(orderedKinds, id: \.rawValue) { kind in
            let isSelected = filters.selectedKinds.contains(kind)
            let highlight = isSelected && (!compact || filters.selectedKinds != SearchHubKindCatalog.allKinds)
            Button {
                filters.chooseKind(kind)
            } label: {
                Label {
                    Text(SearchHubKindCatalog.label(for: kind))
                        .foregroundStyle(isSelected ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                } icon: {
                    Image(systemName: SearchHubKindCatalog.systemImage(for: kind))
                        .foregroundStyle(PrismediaColor.entityAccent(for: kind))
                }
                .font(compact ? .subheadline.weight(.semibold) : .caption.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: usesRegularLayout ? .infinity : nil, alignment: .leading)
                .padding(.horizontal, PrismediaSpacing.medium)
                .padding(.vertical, PrismediaSpacing.small)
                .background(
                    highlight
                        ? PrismediaColor.accent.opacity(PrismediaOpacity.statusFill)
                        : (compact ? PrismediaColor.groupedContentBackground : PrismediaColor.controlFill)
                )
                .clipShape(.rect(cornerRadius: compact ? PrismediaRadius.compact : PrismediaRadius.panel))
                .frame(minHeight: compact ? PrismediaLayout.minimumHitTarget : nil)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isSelected ? "Included" : "Excluded")
            .accessibilityHint(
                filters.selectedKinds == SearchHubKindCatalog.allKinds
                    ? "Search only this type"
                    : "Change the types included in results"
            )
            .accessibilityIdentifier("shell.search.kind.\(kind.rawValue)")
        }
    }
}

#if DEBUG
    #Preview("Search Kinds · Compact") {
        @Previewable @State var filters = SearchHubFilterState()
        SearchHubKindSelector(filters: $filters, usesRegularLayout: false)
            .padding()
            .prismediaScreenBackground()
    }

    #Preview("Search Kinds · Regular") {
        @Previewable @State var filters = SearchHubFilterState()
        SearchHubKindSelector(filters: $filters, usesRegularLayout: true)
            .padding()
            .frame(width: 900)
            .prismediaScreenBackground()
    }
#endif
