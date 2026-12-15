import SwiftUI

/// A shortcut stays usable even when the server is offline or its preview is empty.
struct SearchHubDiscovery: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var previews: [SearchHubPreset: [String]] = [:]
    let service: SearchHubService
    let revision: Int
    @Binding var filters: SearchHubFilterState

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            Text("Discover")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: columns, alignment: .leading, spacing: PrismediaSpacing.small) {
                ForEach(SearchHubPreset.allCases) { preset in
                    Button {
                        filters = preset.filters
                    } label: {
                        HStack(spacing: PrismediaSpacing.medium) {
                            if !typeSize.isAccessibilitySize {
                                artwork(for: preset)
                            }
                            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                                Text(preset.title)
                                    .font(.headline)
                                Text(preset.subtitle)
                                    .font(.footnote)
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
                        .padding(.horizontal, PrismediaSpacing.medium)
                        .padding(.vertical, PrismediaSpacing.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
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
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: -PrismediaSpacing.extraLarge) {
                    ForEach(Array(paths.prefix(3).enumerated()), id: \.offset) { index, path in
                        RemotePosterImage(path: path, systemImage: preset.symbol, maxPixelSize: 200)
                            .frame(width: 38, height: 56)
                            .clipShape(.rect(cornerRadius: PrismediaRadius.badge))
                            .overlay {
                                RoundedRectangle(cornerRadius: PrismediaRadius.badge)
                                    .strokeBorder(PrismediaColor.groupedContentBackground, lineWidth: 1)
                            }
                            .zIndex(-Double(index))
                    }
                }
            }
        }
        .frame(width: 74, height: 56)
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
