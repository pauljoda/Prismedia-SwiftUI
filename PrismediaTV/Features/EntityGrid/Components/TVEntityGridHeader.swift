#if os(tvOS)
    import SwiftUI

    struct TVEntityGridHeader<SortMenu: View, FilterButton: View, DisplayMenu: View>: View {
        @Environment(\.prismediaPaper) private var paper
        let title: String
        let systemImage: String?
        @FocusState.Binding var focus: TVGridFocus?
        let onMove: (MoveCommandDirection) -> Void
        @ViewBuilder let sortMenu: () -> SortMenu
        @ViewBuilder let filterButton: () -> FilterButton
        @ViewBuilder let displayMenu: () -> DisplayMenu

        var body: some View {
            HStack(alignment: .center, spacing: PrismediaSpacing.extraExtraLarge) {
                HStack(spacing: PrismediaSpacing.large) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .foregroundStyle(paper.bright)
                            .accessibilityHidden(true)
                    }
                    Text(title)
                        .foregroundStyle(PrismediaColor.textPrimary)
                }
                .font(.largeTitle.bold())

                sortMenu()
                    .buttonStyle(.glass)
                    .focused($focus, equals: .sort)
                filterButton()
                    .buttonStyle(.glass)
                    .focused($focus, equals: .filter)
                displayMenu()
                    .buttonStyle(.glass)
                    .focused($focus, equals: .display)

                Spacer(minLength: 0)
            }
            .onMoveCommand(perform: onMove)
            .padding(.bottom, PrismediaSpacing.medium)
            .accessibilityIdentifier("entity.grid.header")
        }
    }

    #Preview("TV Entity Grid Header") {
        @Previewable @FocusState var focus: TVGridFocus?
        TVEntityGridHeader(
            title: "Movies",
            systemImage: "movieclapper",
            focus: $focus,
            onMove: { _ in },
            sortMenu: { Button("Sort") {} },
            filterButton: { Button("Filter") {} },
            displayMenu: { Button("Display") {} }
        )
        .padding(PrismediaLayout.televisionContentInset)
    }
#endif
