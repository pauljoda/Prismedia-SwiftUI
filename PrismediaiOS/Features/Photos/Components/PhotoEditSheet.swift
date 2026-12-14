#if os(iOS)
    import SwiftUI

    /// Changes the tags, dates, place, and rating of photos together.
    struct PhotoEditSheet: View {
        @Environment(\.dismiss) private var dismiss
        @State private var edit: PhotoEdit
        @State private var savedDay: LocalDay?
        let photos: PhotosDependencies
        /// Called when the sheet closes after something was saved.
        let onSave: (LocalDay?) -> Void

        init(
            _ selected: [EntityThumbnail], photos: PhotosDependencies, onSave: @escaping (LocalDay?) -> Void
        ) {
            _edit = State(initialValue: PhotoEdit(photos: selected))
            self.photos = photos
            self.onSave = onSave
        }

        var body: some View {
            NavigationStack {
                Form {
                    if let message = edit.errorMessage {
                        Section { Text(message).foregroundStyle(PrismediaColor.destructive) }
                    }
                    // Everyone may rate photos. What else is recorded about them is up to administrators.
                    if photos.isAdministrator {
                        PhotoEditTagsSection(edit: edit, service: photos.service)
                        PhotoEditDatesSection(edit: edit)
                        PhotoEditPlaceSection(edit: edit, service: photos.service)
                    }
                    PhotoEditRatingSection(edit: edit)
                }
                .disabled(edit.isSaving)
                .navigationTitle(edit.photos.count == 1 ? "Edit Photo" : "Edit \(edit.photos.count) Photos")
                .prismediaInlineNavigationTitle()
                .toolbar { toolbar }
            }
            .presentationBackground(PrismediaColor.groupedContentBackground)
            .interactiveDismissDisabled(edit.hasChanges)
            .task { if photos.isAdministrator { await edit.loadTags(with: photos.service) } }
            .task(id: edit.summaryRequest) {
                guard photos.isAdministrator else { return }
                // Tapping through hours asks only once.
                if edit.summary != nil { try? await Task.sleep(for: .milliseconds(250)) }
                if !Task.isCancelled { await edit.loadSummary(with: photos.service) }
            }
            .onDisappear { if edit.hasSaved { onSave(savedDay) } }
            .accessibilityIdentifier("photos.edit")
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            ToolbarItem(placement: .cancellationAction) {
                PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                    .disabled(edit.isSaving)
            }
            ToolbarItem(placement: .confirmationAction) {
                if edit.isSaving {
                    ProgressView()
                } else {
                    PrismediaToolbarActionButton("Save", systemImage: "checkmark") { save() }
                        .disabled(!edit.hasChanges || (photos.isAdministrator && !edit.isReady))
                        .accessibilityIdentifier("photos.edit.save")
                }
            }
        }

        private func save() {
            let day = edit.newDay
            Task {
                guard await edit.save(with: photos.service) else { return }
                savedDay = day
                dismiss()
            }
        }
    }

    #if DEBUG
        #Preview("Edit Photos") {
            PhotosPreview { PhotoEditSheet(Array(PhotosPreviewLibrary.photos.prefix(4)), photos: $0) { _ in } }
        }
    #endif
#endif
