#if os(tvOS)
    import SwiftUI

    /// Read-only photo browsing. The remote moves between the library selector and the visible shelves.
    struct TVPhotosView: View {
        let service: any PhotoTimelineLoading & PhotoAlbumLoading
        let dependencies: EntityDetailDependencies
        @State private var section = PhotosDestination.timeline

        var body: some View {
            VStack(spacing: PrismediaSpacing.large) {
                Picker("Photos", selection: $section) {
                    Text("Timeline").tag(PhotosDestination.timeline)
                    Text("Albums").tag(PhotosDestination.albums)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, PrismediaLayout.televisionContentInset)

                if section == .albums {
                    TVPhotoAlbumsView(service: service)
                } else {
                    TVPhotoTimelineView(service: service, dependencies: dependencies)
                }
            }
            .navigationDestination(for: PhotoAlbum.self) { album in
                TVPhotoTimelineView(service: service, dependencies: dependencies, album: album)
                    .ignoresSafeArea(.container, edges: .horizontal)
            }
        }
    }

    #if DEBUG
        #Preview {
            NavigationStack {
                TVPhotosView(service: TVPhotoPreviewLibrary(), dependencies: TVPhotoPreviewLibrary.dependencies)
            }
            .environment(PrismediaPreviewData.model(signedIn: true))
        }
    #endif
#endif
