#if os(iOS)
    import SwiftUI

    /// Adds photos to an album, or to a new one.
    struct PhotoAlbumPicker: View {
        @Environment(\.dismiss) private var dismiss
        @State private var albums: [PhotoAlbum]?
        @State private var isNaming = false
        @State private var isSaving = false
        @State private var errorMessage: String?
        let selected: [EntityThumbnail]
        let service: any PhotoAlbumServicing
        let onAdd: () -> Void

        var body: some View {
            NavigationStack {
                List {
                    Button("New Album", systemImage: "plus") { isNaming = true }
                        .accessibilityIdentifier("photos.album-picker.new")
                    ForEach(albums ?? []) { album in
                        Button {
                            add(to: album)
                        } label: {
                            HStack(spacing: PrismediaSpacing.medium) {
                                PhotoThumbnailImage(photo: album.covers.first, size: CGSize(width: 52, height: 52))
                                    .clipShape(.rect(cornerRadius: PrismediaRadius.badge))
                                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                                    Text(album.title).foregroundStyle(PrismediaColor.textPrimary)
                                    Text(album.photoCount, format: .number)
                                        .font(.footnote.monospacedDigit())
                                        .foregroundStyle(PrismediaColor.textSecondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .disabled(isSaving)
                .overlay { status }
                .navigationTitle("Add to Album")
                .prismediaInlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(PrismediaColor.groupedContentBackground)
            .task { await load() }
            .photoAlbumName("New Album", isPresented: $isNaming) { name in
                let album = try await service.createAlbum(named: name)
                try await service.addPhotos(selected.map(\.id), to: album)
                onAdd()
                dismiss()
            }
        }

        @ViewBuilder
        private var status: some View {
            if let errorMessage {
                PrismediaRetryView(title: String(localized: "Couldn’t Add to Album"), message: errorMessage) {
                    Task { await load() }
                }
                .padding(PrismediaSpacing.extraLarge)
            } else if albums == nil || isSaving {
                ProgressView()
            }
        }

        private func load() async {
            errorMessage = nil
            do {
                // The rules of smart albums, and the devices that fill theirs, decide what is in them.
                albums = try await service.albums().filter { $0.kind == .album && $0.canEdit }
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }

        private func add(to album: PhotoAlbum) {
            isSaving = true
            Task {
                defer { isSaving = false }
                do {
                    try await service.addPhotos(selected.map(\.id), to: album.id)
                    onAdd()
                    dismiss()
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Album Picker") {
            PhotosPreview { photos in
                PhotoAlbumPicker(selected: Array(PhotosPreviewLibrary.photos.prefix(3)), service: photos.service) {}
            }
        }
    #endif
#endif
