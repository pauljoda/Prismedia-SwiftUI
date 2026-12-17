import SwiftUI

#if os(iOS)
    /// The request entry step exposes media choices directly instead of hiding
    /// the only available action in a menu above an empty state.
    struct RequestKindList: View {
        @Binding var selection: RequestKindDefinition?

        var providers: (RequestKindDefinition) -> [String] = { _ in [] }
        @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 230

        var body: some View {
            let available = RequestKindDefinition.discoverable.filter { !providers($0).isEmpty }
            let unavailable = RequestKindDefinition.discoverable.filter { providers($0).isEmpty }
            ScrollView {
                VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                    Text("What would you like to add?")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    if available.isEmpty {
                        Label("No search providers are ready.", systemImage: "puzzlepiece.extension")
                            .foregroundStyle(PrismediaColor.textSecondary)
                    } else {
                        choices(available)
                    }
                    if !unavailable.isEmpty {
                        DisclosureGroup("Needs a provider (\(unavailable.count))") {
                            choices(unavailable).padding(.top, PrismediaSpacing.medium)
                        }
                        .font(.subheadline.weight(.medium))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(PrismediaSpacing.large)
            }
            .prismediaScreenBackground()
            .accessibilityIdentifier("request.kind-selection")
        }

        private func choices(_ kinds: [RequestKindDefinition]) -> some View {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: PrismediaSpacing.medium)],
                      spacing: PrismediaSpacing.medium) {
                ForEach(kinds) { kind in
                    Button {
                        selection = kind
                    } label: {
                        HStack(spacing: PrismediaSpacing.medium) {
                            Image(systemName: kind.entityKind.thumbnailFallbackSystemImage)
                                .font(.title2)
                                .foregroundStyle(PrismediaColor.entityAccent(for: kind.entityKind))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                                Text(kind.pluralLabel).font(.headline)
                                let names = providers(kind)
                                if !names.isEmpty {
                                    Text(names.joined(separator: " · "))
                                        .font(.subheadline)
                                        .foregroundStyle(PrismediaColor.textSecondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(PrismediaColor.textMuted)
                                .accessibilityHidden(true)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
                        .padding(PrismediaSpacing.large)
                        .prismediaPanel()
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Search for a title to request")
                    .accessibilityIdentifier("request.kind.\(kind.id)")
                }
            }
        }
    }

    #if DEBUG
        #Preview("Request · Choose Media") {
            @Previewable @State var selection: RequestKindDefinition?
            NavigationStack {
                RequestKindList(selection: $selection) { _ in ["Catalog"] }
                    .navigationTitle("Request")
            }
            .preferredColorScheme(.dark)
        }
    #endif
#endif
