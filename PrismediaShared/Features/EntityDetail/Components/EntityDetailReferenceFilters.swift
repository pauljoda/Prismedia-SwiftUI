import SwiftUI

/// Media scopes for a person, studio or tag. Counts describe the whole profile,
/// while the grid below reports how many items match its additional filters.
struct EntityDetailReferenceFilters: View {
    let counts: [EntityKindCount]
    let selection: EntityKind?
    let select: (EntityKind?) -> Void

    var body: some View {
        GlassEffectContainer(spacing: PrismediaSpacing.small) {
            #if os(tvOS)
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack(spacing: PrismediaSpacing.small) {
                            filters
                        }
                    }
                    .scrollIndicators(.hidden)
                    .onAppear {
                        if let selection {
                            proxy.scrollTo(selection, anchor: .center)
                        }
                    }
                }
                .scrollClipDisabled()
                .prismediaFocusSection()
            #else
                // Flow within the available pane, including when the Duo has a trailing tab bar.
                EntityTagsFlowLayout(
                    horizontalSpacing: PrismediaSpacing.small,
                    verticalSpacing: PrismediaSpacing.small
                ) {
                    filters
                }
            #endif
        }
    }

    @ViewBuilder
    private var filters: some View {
        filter(nil)
        ForEach(counts, id: \.kind) { count in
            filter(count)
        }
    }

    private func filter(_ count: EntityKindCount?) -> some View {
        let kind = count?.kind
        let selected = selection == kind
        let symbol = kind?.thumbnailFallbackSystemImage ?? "square.grid.2x2"
        #if !os(tvOS)
            let accent = kind.map { PrismediaColor.entityAccent(for: $0) } ?? PrismediaColor.textSecondary
        #endif
        return Button {
            select(kind)
        } label: {
            HStack(spacing: PrismediaSpacing.small) {
                Image(systemName: selected ? "checkmark" : symbol)
                    .accessibilityHidden(true)
                    #if !os(tvOS)
                        .foregroundStyle(selected ? PrismediaColor.textPrimary : accent)
                    #endif
                Text(kind?.groupLabel ?? "All")
                #if !os(tvOS)
                    if let count {
                        Text(count.count, format: .number)
                            .monospacedDigit()
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                #endif
            }
            #if !os(tvOS)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            #endif
        }
        .buttonStyle(.glass)
        #if os(iOS)
            .controlSize(.large)
        #endif
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("entity-detail.references.\(kind?.rawValue ?? "all")")
    }
}

#if DEBUG
    #Preview("Related Media Filters") {
        @Previewable @State var selection: EntityKind?
        EntityDetailReferenceFilters(
            counts: [
                EntityKindCount(kind: .movie, count: 14),
                EntityKindCount(kind: .video, count: 9),
                EntityKindCount(kind: .videoSeries, count: 2),
            ],
            selection: selection,
            select: { selection = $0 }
        )
        .padding()
        .prismediaScreenBackground()
    }
#endif
