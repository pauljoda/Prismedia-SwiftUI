#if os(iOS)
    import SwiftUI

    /// Makes a smart album or changes its rules.
    struct PhotoAlbumRulesSheet: View {
        @Environment(\.dismiss) private var dismiss
        @State private var draft: PhotoAlbumDraft?
        /// The album as the server has it.
        @State private var saved: PhotoAlbumDraft?
        @State private var libraries: [PhotoLibrary] = []
        @State private var matches: PhotoRuleMatches?
        @State private var matchesErrorMessage: String?
        @State private var isSaving = false
        @State private var errorMessage: String?
        /// The album to change, or nil to make one.
        let albumID: UUID?
        let service: any PhotosServicing
        let onSave: (UUID) -> Void

        var body: some View {
            NavigationStack {
                Group {
                    if let draft = Binding($draft) {
                        form(draft)
                    } else if let errorMessage {
                        PrismediaRetryView(title: String(localized: "Couldn’t Load Album"), message: errorMessage) {
                            Task { await load() }
                        }
                        .padding(PrismediaSpacing.extraLarge)
                    } else {
                        ProgressView()
                    }
                }
                .navigationTitle(albumID == nil ? "New Smart Album" : "Edit Smart Album")
                .prismediaInlineNavigationTitle()
                .toolbar { toolbar }
            }
            .presentationBackground(PrismediaColor.groupedContentBackground)
            .interactiveDismissDisabled(draft != saved)
            .task { await load() }
            .task { libraries = (try? await service.libraries()) ?? [] }
            // Here rather than at the section that shows them, which has no row to run it while it is empty.
            .task(id: draft?.rules) { await findMatches() }
            .accessibilityIdentifier("photos.rules")
        }

        private func form(_ draft: Binding<PhotoAlbumDraft>) -> some View {
            PhotoRuleGroupForm(group: draft.rules, libraries: libraries, service: service) {
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(PrismediaColor.destructive) }
                }
                Section {
                    TextField("Name", text: draft.title)
                        .accessibilityIdentifier("photos.rules.name")
                    Toggle("Share With Household", isOn: draft.isShared)
                }
            } trailing: {
                PhotoRuleMatchesSection(matches: matches, errorMessage: matchesErrorMessage)
            }
            .disabled(isSaving)
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            ToolbarItem(placement: .cancellationAction) {
                PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }.disabled(isSaving)
            }
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView()
                } else {
                    PrismediaToolbarActionButton("Save", systemImage: "checkmark") { save() }
                        .disabled(draft?.isReady != true || draft == saved)
                        .accessibilityIdentifier("photos.rules.save")
                }
            }
        }

        private func load() async {
            guard draft == nil else { return }
            errorMessage = nil
            do {
                let loaded = if let albumID { try await service.draft(of: albumID) } else { PhotoAlbumDraft() }
                guard !Task.isCancelled else { return }
                saved = loaded
                draft = loaded
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }

        private func findMatches() async {
            matchesErrorMessage = nil
            guard let rules = draft?.rules, rules.isReady else {
                matches = nil
                return
            }
            // Typing asks only once.
            if matches != nil { try? await Task.sleep(for: .milliseconds(350)) }
            guard !Task.isCancelled else { return }
            do {
                let found = try await service.matches(of: rules)
                if !Task.isCancelled { matches = found }
            } catch {
                if !Task.isCancelled { matchesErrorMessage = error.localizedDescription }
            }
        }

        private func save() {
            guard let draft else { return }
            isSaving = true
            errorMessage = nil
            Task {
                do {
                    let id = try await service.save(draft)
                    onSave(id)
                    dismiss()
                } catch {
                    errorMessage = error.localizedDescription
                }
                isSaving = false
            }
        }
    }

    #if DEBUG
        #Preview("New Smart Album") {
            PhotosPreview { PhotoAlbumRulesSheet(albumID: nil, service: $0.service) { _ in } }
        }

        #Preview("Edit Smart Album") {
            PhotosPreview {
                PhotoAlbumRulesSheet(albumID: PhotosPreviewLibrary.albums[1].id, service: $0.service) { _ in }
            }
        }
    #endif
#endif
