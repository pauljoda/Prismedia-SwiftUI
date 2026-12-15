import SwiftUI

/// Open a section as usual, or jump straight to an allowed destination from its menu.
struct SearchHubGroupButton: View {
    let card: SearchHubModeCard
    let onSelect: (AppMode) -> Void
    let onJump: ((AppMode, AppDestination) -> Void)?

    var body: some View {
        Button {
            onSelect(card.mode)
        } label: {
            HStack(spacing: PrismediaSpacing.medium) {
                Image(systemName: card.systemImage)
                    .font(.title3.weight(.semibold))
                    .symbolVariant(.fill)
                    .foregroundStyle(PrismediaSidebarPalette.accent(for: card.mode))
                    .frame(width: PrismediaSpacing.extraExtraLarge)
                    .accessibilityHidden(true)
                Text(card.title)
                    .font(.headline)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, PrismediaSpacing.large)
            .padding(.vertical, PrismediaSpacing.small)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.compact))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(card.title)
        .accessibilityHint(card.subtitle)
        .accessibilityIdentifier("shell.search.mode.\(card.id)")
        .contextMenu {
            if let onJump {
                ForEach(card.mode.destinations) { destination in
                    Button(destination.title, systemImage: destination.systemImage) {
                        onJump(card.mode, destination)
                    }
                }
            }
        }
    }
}

#if DEBUG
    #Preview("Browse section") {
        SearchHubGroupButton(
            card: SearchHubCatalog.card(for: ModeCatalog.books),
            onSelect: { _ in }, onJump: { _, _ in }
        )
        .padding()
        .preferredColorScheme(.dark)
    }
#endif
