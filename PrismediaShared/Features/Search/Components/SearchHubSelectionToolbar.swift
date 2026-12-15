#if os(iOS) || os(macOS)
    import SwiftUI

    struct SearchHubSelectionToolbar: ToolbarContent {
        @Binding var selection: EntityGridSelectionState
        let items: [EntityThumbnail]
        let hasHistory: Bool
        let interrupted: Bool
        let onEdit: ([EntityThumbnail]) -> Void
        let onReopen: () -> Void

        @ToolbarContentBuilder
        var body: some ToolbarContent {
            if selection.isActive {
                EntityGridSelectionToolbar(
                    selectedCount: selection.selectedIDs.count,
                    collectionEligibleCount: 0,
                    availableBuiltInActions: [],
                    customActions: [],
                    markNsfwValue: false,
                    isProcessing: false,
                    onSelectAll: { selection.selectAllVisible(items.map(\.id)) },
                    onClear: { selection.clear() },
                    onAction: { _ in },
                    editEligibleCount: selection.selectedIDs.count,
                    interruptedEdit: interrupted,
                    onEditSelected: editSelected,
                    onReviewEdit: hasHistory || interrupted ? onReopen : nil
                )
            } else if hasHistory || interrupted {
                ToolbarItem {
                    Button(action: onReopen) {
                        Label(
                            interrupted ? "Review Interrupted Edit" : "Review Last Edit",
                            systemImage: interrupted ? "arrow.clockwise" : "clock.arrow.circlepath"
                        )
                    }
                    .accessibilityHint(interrupted ? "Review and retry unfinished changes" : "Review or undo changes")
                    .accessibilityIdentifier("entity.grid.selection.review-edit")
                }
            }

            if selection.isActive || (!items.isEmpty && !interrupted) {
                ToolbarItem {
                    EntityGridSelectionToggle(isActive: selection.isActive, isDisabled: false) {
                        if selection.isActive {
                            selection.exit()
                        } else if !interrupted {
                            selection.enter()
                        }
                    }
                }
            }
        }

        private func editSelected() {
            let selected = items.filter { selection.selectedIDs.contains($0.id) }
            guard !interrupted, !selected.isEmpty else { return }
            selection.exit()
            onEdit(selected)
        }
    }

    #if DEBUG
        #Preview("Search Selection Toolbar") {
            @Previewable @State var selection = EntityGridSelectionState(isActive: true)
            NavigationStack {
                PrismediaBackdrop()
                    .navigationTitle("\(selection.selectedIDs.count) Selected")
                    .toolbar {
                        SearchHubSelectionToolbar(
                            selection: $selection,
                            items: PrismediaPreviewData.allEntities,
                            hasHistory: true,
                            interrupted: false,
                            onEdit: { _ in },
                            onReopen: {}
                        )
                    }
            }
            .preferredColorScheme(.dark)
        }
    #endif
#endif
