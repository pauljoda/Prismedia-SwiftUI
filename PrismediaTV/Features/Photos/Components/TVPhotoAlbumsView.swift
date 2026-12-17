#if os(tvOS)
    import SwiftUI

    struct TVPhotoAlbumsView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var albums: [PhotoAlbum]?
        @State private var failure: String?
        let service: any PhotoAlbumLoading

        var body: some View {
            Group {
                if let failure {
                    ContentUnavailableView {
                        Label("Couldn’t Load Albums", systemImage: "rectangle.stack")
                    } description: {
                        Text(failure)
                    } actions: {
                        PrismediaButton("Try Again") { Task { await load() } }
                    }
                } else if let albums {
                    if albums.isEmpty {
                        ContentUnavailableView("No Albums", systemImage: "rectangle.stack")
                    } else {
                        grid(albums)
                    }
                } else {
                    ProgressView("Loading Albums")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task(id: environment.contentRevision) { await load() }
        }

        private func grid(_ albums: [PhotoAlbum]) -> some View {
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: PrismediaLayout.televisionAlbumMinimumWidth),
                        spacing: PrismediaSpacing.section, alignment: .top)],
                    spacing: PrismediaSpacing.section
                ) {
                    ForEach(albums) { album in
                        NavigationLink(value: album) {
                            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                                PhotoAlbumMosaic(album: album)
                                Text(album.title)
                                    .font(.headline)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(album.photoCount == 1 ? "1 photo" : "\(album.photoCount.formatted()) photos")
                                    .font(.caption)
                                    .foregroundStyle(PrismediaColor.textSecondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("tv.photos.album.\(album.id.uuidString)")
                    }
                }
                .padding(.horizontal, PrismediaLayout.televisionContentInset)
                .padding(.vertical, PrismediaSpacing.section)
            }
        }

        private func load() async {
            failure = nil
            do {
                let response = try await service.albums()
                if !Task.isCancelled { albums = response }
            } catch {
                if !Task.isCancelled { failure = error.localizedDescription }
            }
        }
    }

    #if DEBUG
        #Preview {
            NavigationStack {
                TVPhotoAlbumsView(service: TVPhotoPreviewLibrary())
            }
            .environment(PrismediaPreviewData.model(signedIn: true))
        }
    #endif
#endif
