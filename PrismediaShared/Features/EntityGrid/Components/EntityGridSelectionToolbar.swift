#if os(iOS) || os(macOS)
    import SwiftUI

    struct EntityGridSelectionToolbar: ToolbarContent {
        let selectedCount: Int
        let collectionEligibleCount: Int
        let availableBuiltInActions: Set<EntityGridBuiltInAction>
        let customActions: [EntityGridCustomAction]
        let markNsfwValue: Bool
        let isProcessing: Bool
        let onSelectAll: () -> Void
        let onClear: () -> Void
        let onAction: (EntityGridSelectionAction) -> Void
        let editEligibleCount: Int
        let interruptedEdit: Bool
        let onEditSelected: () -> Void
        let onReviewEdit: (() -> Void)?

        @ToolbarContentBuilder
        var body: some ToolbarContent {
            #if os(iOS)
                ToolbarItem(placement: .topBarLeading) {
                    selectAllButton
                }

                ToolbarItem(placement: .topBarTrailing) {
                    actionsMenu
                }
            #else
                ToolbarItemGroup(placement: .primaryAction) {
                    selectAllButton
                    clearButton
                    if selectedCount > 0 || onReviewEdit != nil {
                        actionsMenu
                    }
                }
            #endif
        }

        private var selectAllButton: some View {
            Button(action: onSelectAll) {
                Label("Select All", systemImage: "checkmark.circle.fill")
                    .labelStyle(.iconOnly)
            }
            .accessibilityLabel("Select All")
            .disabled(isProcessing)
            .keyboardShortcut("a", modifiers: .command)
            .accessibilityIdentifier("entity.grid.selection.select-all")
        }

        private var clearButton: some View {
            Button("Clear Selection", systemImage: "xmark.circle", action: onClear)
            .disabled(selectedCount == 0 || isProcessing)
            .accessibilityIdentifier("entity.grid.selection.clear")
        }

        private var actionsMenu: some View {
            Menu {
                #if os(iOS)
                    clearButton

                    if selectedCount > 0 || onReviewEdit != nil {
                        Divider()
                    }
                #endif

                if editEligibleCount > 0 && !interruptedEdit {
                    Button(editSelectedLabel, systemImage: "pencil", action: onEditSelected)
                        .accessibilityIdentifier("entity.grid.selection.bulk-edit")
                }
                if let onReviewEdit {
                    Button(
                        interruptedEdit ? "Review Interrupted Edit" : "Review Last Edit",
                        systemImage: interruptedEdit ? "arrow.clockwise" : "arrow.uturn.backward",
                        action: onReviewEdit
                    )
                    .accessibilityHint(interruptedEdit ? "Review and retry unfinished changes" : "Review or undo changes")
                    .accessibilityIdentifier("entity.grid.selection.review-edit")
                }

                if selectedCount > 0 {
                    if availableBuiltInActions.contains(.addToCollection) {
                        Button(addToCollectionLabel, systemImage: "folder.badge.plus") {
                            onAction(.addToCollection)
                        }
                    }

                    if availableBuiltInActions.contains(.toggleNsfw) {
                        Button(markNsfwValue ? "Mark NSFW" : "Mark SFW", systemImage: "flame") {
                            onAction(.markNsfw(markNsfwValue))
                        }
                    }

                    if availableBuiltInActions.contains(.removeWanted) {
                        Button("Remove Wanted", systemImage: "bell.slash", role: .destructive) {
                            onAction(.removeWanted)
                        }
                    }

                    if !customActions.isEmpty {
                        Divider()
                        ForEach(customActions) { action in
                            Button(
                                action.label,
                                systemImage: action.systemImage,
                                role: action.isDestructive ? .destructive : nil
                            ) {
                                onAction(.custom(action.id))
                            }
                        }
                    }
                }
            } label: {
                Label("Selection Actions", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
            }
            .accessibilityLabel("Selection Actions")
            .disabled(isProcessing)
            .accessibilityIdentifier("entity.grid.selection.actions")
        }

        private var editSelectedLabel: String {
            guard editEligibleCount < selectedCount else { return "Edit Selected" }
            return editEligibleCount == 1 ? "Edit 1 Eligible Item" : "Edit \(editEligibleCount) Eligible Items"
        }

        private var addToCollectionLabel: String {
            guard collectionEligibleCount < selectedCount else { return "Add to Collection" }
            return "Add \(collectionEligibleCount) Eligible to Collection"
        }
    }

    #if DEBUG
        #Preview("Selection Toolbar · Mixed Eligibility") {
            NavigationStack {
                Color.clear
                    .navigationTitle("Movies")
                    .toolbar {
                        EntityGridSelectionToolbar(
                            selectedCount: 3,
                            collectionEligibleCount: 2,
                            availableBuiltInActions: [.addToCollection, .toggleNsfw],
                            customActions: [],
                            markNsfwValue: true,
                            isProcessing: false,
                            onSelectAll: {},
                            onClear: {},
                            onAction: { _ in },
                            editEligibleCount: 2,
                            interruptedEdit: false,
                            onEditSelected: {},
                            onReviewEdit: {}
                        )
                    }
            }
            .preferredColorScheme(.dark)
        }

        #Preview("Selection Toolbar · Destructive · Accessibility") {
            let removal = EntityGridCustomAction(
                id: "remove-from-collection",
                label: "Remove from Collection",
                systemImage: "trash",
                isDestructive: true,
                perform: { _ in EntityGridMutationResult() }
            )
            NavigationStack {
                Color.clear
                    .navigationTitle("Collection")
                    .toolbar {
                        EntityGridSelectionToolbar(
                            selectedCount: 4,
                            collectionEligibleCount: 4,
                            availableBuiltInActions: [.addToCollection, .removeWanted],
                            customActions: [removal],
                            markNsfwValue: false,
                            isProcessing: false,
                            onSelectAll: {},
                            onClear: {},
                            onAction: { _ in },
                            editEligibleCount: 0,
                            interruptedEdit: true,
                            onEditSelected: {},
                            onReviewEdit: {}
                        )
                    }
            }
            .environment(\.dynamicTypeSize, .accessibility2)
        }
    #endif
#endif
