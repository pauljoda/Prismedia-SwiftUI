#if os(iOS)
    import SwiftUI

    /// What can be done with the picked photos.
    struct PhotoSelectionToolbar: ToolbarContent {
        let selection: PhotoSelection
        let photos: PhotosDependencies
        let allowsNsfwContent: Bool
        let perform: (PhotoAction) -> Void
        let setFavorite: (Bool) -> Void
        let setNsfw: (Bool) -> Void
        let selectAll: () -> Void
        /// Takes the photos out of the album that is shown, if they can be.
        let remove: (() -> Void)?

        var body: some ToolbarContent {
            ToolbarItem(placement: .principal) {
                Text(selection.isEmpty ? "Select Photos" : "\(selection.count) Selected")
                    .font(.headline.monospacedDigit())
                    .fixedSize()
                    .accessibilityIdentifier("photos.selection-count")
            }
            ToolbarItem(placement: .primaryAction) {
                PrismediaToolbarActionButton("Done", systemImage: "xmark") { selection.end() }
                    .accessibilityIdentifier("photos.selection-done")
            }
            ToolbarItem(placement: .bottomBar) {
                PhotoShareButton(photos: selection.photos, service: photos.service)
                    .disabled(selection.isEmpty)
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItemGroup(placement: .bottomBar) {
                Button(
                    isFavorite ? "Remove from Favorites" : "Add to Favorites",
                    systemImage: isFavorite ? "heart.fill" : "heart"
                ) { setFavorite(!isFavorite) }
                .disabled(selection.isEmpty)
                Button("Add to Album", systemImage: "rectangle.stack.badge.plus") {
                    perform(.addToAlbum(selection.photos))
                }
                .disabled(selection.isEmpty)
                Button("Edit", systemImage: "slider.horizontal.3") { perform(.edit(selection.photos)) }
                    .disabled(selection.isEmpty)
                    .accessibilityIdentifier("photos.selection-edit")
                Menu("More", systemImage: "ellipsis") {
                    Button("Select All", systemImage: "checkmark.circle", action: selectAll)
                    Button("Deselect All", systemImage: "circle") { selection.clear() }
                        .disabled(selection.isEmpty)
                    if let remove {
                        Button("Remove from Album", systemImage: "rectangle.stack.badge.minus", action: remove)
                            .disabled(selection.isEmpty)
                    }
                    if allowsNsfwContent, photos.isAdministrator {
                        Button(
                            isNsfw ? "Remove NSFW" : "Mark as NSFW", systemImage: isNsfw ? "eye" : "eye.slash"
                        ) { setNsfw(!isNsfw) }
                        .disabled(selection.isEmpty)
                    }
                }
            }
            if photos.isAdministrator {
                ToolbarSpacer(.flexible, placement: .bottomBar)
                ToolbarItem(placement: .bottomBar) {
                    Button("Delete", systemImage: "trash") { perform(.delete(selection.photos)) }
                        .disabled(selection.isEmpty)
                        .accessibilityIdentifier("photos.selection-delete")
                }
            }
        }

        private var isFavorite: Bool { !selection.isEmpty && selection.photos.allSatisfy(\.isFavorite) }
        private var isNsfw: Bool { !selection.isEmpty && selection.photos.allSatisfy(\.isNsfw) }
    }
#endif
