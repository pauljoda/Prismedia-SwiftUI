import SwiftUI

/// A shortcut stays usable even when the server is offline or its preview is empty.
struct SearchHubDiscovery: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    #if os(iOS)
        @Environment(\.dismissSearch) private var dismissSearch
    #endif
    @State private var previews: [SearchHubPreset: [String]] = [:]
    let service: SearchHubService
    let revision: Int
    @Binding var filters: SearchHubFilterState

    private var compact: Bool {
        #if os(iOS)
            sizeClass == .compact
        #else
            false
        #endif
    }

    private var posterHeight: CGFloat { compact ? 68 : 56 }
    private var posterWidth: CGFloat { compact ? 46 : 38 }
    private var artworkWidth: CGFloat { compact ? 88 : 74 }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? PrismediaSpacing.large : PrismediaSpacing.medium) {
            Text("Discover")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, alignment: .leading, spacing: compact ? PrismediaSpacing.large : PrismediaSpacing.small) {
                ForEach(SearchHubPreset.allCases) { preset in
                    Button {
                        #if os(iOS)
                            dismissSearch()
                        #endif
                        filters = preset.filters
                    } label: {
                        HStack(spacing: compact ? PrismediaSpacing.large : PrismediaSpacing.medium) {
                            if !typeSize.isAccessibilitySize {
                                artwork(for: preset)
                            }
                            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                                Text(preset.title)
                                    .font(compact ? .title3.bold() : .headline)
                                Text(preset.subtitle)
                                    .font(compact ? .subheadline : .footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.forward")
                                .font(.footnote.bold())
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, compact ? 0 : PrismediaSpacing.medium)
                        .padding(.vertical, compact ? 0 : PrismediaSpacing.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(compact ? Color.clear : PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
                        .contentShape(Rectangle())
                    }
                    #if !os(tvOS)
                        .buttonStyle(.plain)
                    #endif
                    .accessibilityLabel(preset.title)
                    .accessibilityHint(preset.subtitle)
                    .task(id: revision) {
                        let page = try? await service.search(query: "", filters: preset.filters, debounce: .zero)
                        guard !Task.isCancelled else { return }
                        previews[preset] = page?.items.compactMap(\.bestCoverPath) ?? []
                    }
                }
            }
        }
    }

    private var columns: [GridItem] {
        if sizeClass == .compact || typeSize.isAccessibilitySize { return [GridItem(.flexible())] }
        return [GridItem(.adaptive(minimum: 310), spacing: PrismediaSpacing.medium)]
    }

    private func artwork(for preset: SearchHubPreset) -> some View {
        let paths = previews[preset] ?? []
        return ZStack {
            if paths.isEmpty {
                Image(systemName: preset.symbol)
                    .font(.title2)
                    .symbolVariant(compact ? .fill : .none)
                    .foregroundStyle(compact ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
                    .frame(width: artworkWidth, height: posterHeight)
                    .background(compact ? PrismediaColor.groupedContentBackground : Color.clear, in: .rect(cornerRadius: PrismediaRadius.compact))
            } else {
                HStack(spacing: (artworkWidth - 3 * posterWidth) / 2) {
                    ForEach(Array(paths.prefix(3).enumerated()), id: \.offset) { index, path in
                        RemotePosterImage(path: path, systemImage: preset.symbol, maxPixelSize: 200)
                            .frame(width: posterWidth, height: posterHeight)
                            .clipShape(.rect(cornerRadius: PrismediaRadius.badge))
                            .overlay {
                                RoundedRectangle(cornerRadius: PrismediaRadius.badge)
                                    .strokeBorder(compact ? PrismediaColor.background : PrismediaColor.groupedContentBackground, lineWidth: 1)
                            }
                            .zIndex(-Double(index))
                    }
                }
            }
        }
        .frame(width: artworkWidth, height: posterHeight)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview("Discover") {
        PreviewShell(signedIn: true) {
            SearchHubDiscovery(
                service: SearchHubService(loader: SearchHubPreviewLoader(), searchLimit: 3),
                revision: 0,
                filters: .constant(SearchHubFilterState())
            )
            .padding()
        }
    }
#endif
