import SwiftUI

struct EntityGridSortMenu: View {
    let catalog: EntityGridControlCatalog
    let controls: EntityGridControls
    let onSelect: (EntityGridSort) -> Void
    let onReshuffle: () -> Void
    let onReverseDirection: () -> Void
    var showsCurrentSort = false

    private var sortLabel: String { controls.sort?.label ?? "Default" }

    private var directionSymbol: String {
        if controls.sort == nil { return "arrow.up.arrow.down" }
        if controls.sort == .random { return "shuffle" }
        return controls.sortDescending ? "arrow.down" : "arrow.up"
    }

    var body: some View {
        Menu {
            ForEach(catalog.sortOptions) { option in
                Button {
                    onSelect(option)
                } label: {
                    if controls.sort == option {
                        Label(option.label, systemImage: "checkmark")
                    } else {
                        Text(option.label)
                    }
                }
            }

            Divider()

            if controls.sort == .random {
                Button(action: onReshuffle) {
                    Label("Reshuffle", systemImage: "shuffle")
                }
            } else if controls.sort != nil {
                Button(action: onReverseDirection) {
                    Label(
                        controls.sortDescending ? "Descending" : "Ascending",
                        systemImage: controls.sortDescending ? "arrow.down" : "arrow.up"
                    )
                }
            }
        } label: {
            if showsCurrentSort {
                HStack(spacing: PrismediaSpacing.extraSmall) {
                    Image(systemName: directionSymbol)
                    Text(sortLabel)
                    Image(systemName: "chevron.down").imageScale(.small)
                }
                .font(PrismediaTypography.metadata.weight(.medium))
                .foregroundStyle(PrismediaColor.textPrimary)
                .frame(minHeight: PrismediaLayout.minimumHitTarget)
                .contentShape(.rect)
            } else {
                Label("Sort", systemImage: "arrow.up.arrow.down")
                    .labelStyle(.iconOnly)
            }
        }
        .accessibilityLabel("Sort")
        .accessibilityValue(controls.sort == nil || controls.sort == .random ? sortLabel :
            "\(sortLabel), \(controls.sortDescending ? "descending" : "ascending")")
        .accessibilityIdentifier("entity.grid.sort")
    }
}

#if DEBUG
    #Preview("Entity Grid Sort · Standard") {
        EntityGridSortMenu(
            catalog: EntityGridControlCatalog(query: EntityListQuery(kind: .movie)),
            controls: EntityGridControls(baselineQuery: EntityListQuery(sort: PrismediaContractCodes.EntityListSort.title)),
            onSelect: { _ in },
            onReshuffle: {},
            onReverseDirection: {}
        )
        .padding(PrismediaSpacing.extraLarge)
        .background(PrismediaBackdrop())
    }

    #Preview("Entity Grid Sort · Random") {
        EntityGridSortMenu(
            catalog: EntityGridControlCatalog(query: EntityListQuery()),
            controls: EntityGridPreviewFactory.randomControls,
            onSelect: { _ in },
            onReshuffle: {},
            onReverseDirection: {}
        )
        .padding(PrismediaSpacing.extraLarge)
        .background(PrismediaBackdrop())
    }
#endif
