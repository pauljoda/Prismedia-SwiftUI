#if os(iOS)
    import SwiftUI

    /// The photos marked for deletion. Their files stay until they are deleted here.
    struct PhotoTrashView: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PhotosPresenter.self) private var presenter
        @State private var loaded: [EntityThumbnail]?
        @State private var errorMessage: String?
        @State private var action: PhotoAction?
        let photos: PhotosDependencies

        private static let tileSize: CGFloat = 110

        var body: some View {
            ScrollView {
                if let errorMessage {
                    PrismediaRetryView(title: String(localized: "Couldn’t Load Trash"), message: errorMessage) {
                        Task { await load() }
                    }
                    .padding(PrismediaSpacing.large)
                }
                if hiddenCount > 0 {
                    Text("\(hiddenCount) hidden")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .padding(.top, PrismediaSpacing.small)
                }
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: Self.tileSize), spacing: PrismediaSpacing.extraSmall)],
                    spacing: PrismediaSpacing.extraSmall
                ) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, photo in tile(photo, at: index) }
                }
                .padding(PrismediaSpacing.medium)
            }
            .overlay {
                if loaded == nil, errorMessage == nil {
                    PrismediaLoadingView("Loading Trash")
                } else if trash.photoIDs.isEmpty {
                    ContentUnavailableView("Trash Is Empty", systemImage: "trash")
                }
            }
            .safeAreaBar(edge: .bottom) {
                if !shown.isEmpty {
                    PhotoBottomButton(title: "Delete \(shown.count)", systemImage: "trash", isDestructive: true) {
                        action = .delete(shown)
                    }
                    .accessibilityIdentifier("photos.trash.delete")
                }
            }
            .prismediaScreenBackground()
            .navigationTitle("Trash")
            .prismediaInlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    PrismediaToolbarActionButton("Restore All", systemImage: "arrow.uturn.backward") {
                        withAnimation { trash.remove(shown.map(\.id)) }
                    }
                    .disabled(shown.isEmpty)
                }
            }
            .toolbarVisibility(.hidden, for: .tabBar)
            .task(id: environment.allowsNsfwContent) { await load() }
            .photoActions($action, photos: photos) { result in
                guard case .deleted(let ids) = result else { return }
                trash.remove(ids)
                photos.detail.onEntityMutated()
            }
        }

        private var trash: PhotoTrash { PhotoTrash.of(photos.userID) }

        private var shown: [EntityThumbnail] {
            let marked = Set(trash.photoIDs)
            return (loaded ?? []).filter { marked.contains($0.id) }
        }

        /// Marked photos that may not be shown at the moment, which nothing here touches.
        private var hiddenCount: Int { loaded == nil ? 0 : trash.photoIDs.count - shown.count }

        private func tile(_ photo: EntityThumbnail, at index: Int) -> some View {
            Button {
                presenter.showCover(PhotoPreviewView(shown, opening: index, photos: photos))
            } label: {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { GeometryReader { PhotoTile(photo: photo, size: $0.size) } }
                    .clipShape(.rect(cornerRadius: PrismediaRadius.compact))
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottomTrailing) {
                Button("Restore", systemImage: "arrow.uturn.backward") {
                    withAnimation { trash.remove([photo.id]) }
                }
                .labelStyle(.iconOnly)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(PrismediaColor.onMedia)
                .frame(width: 30, height: 30)
                .background(PrismediaColor.mediaOverlayGlassTint, in: .circle)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
                .buttonStyle(.plain)
                .accessibilityLabel("Restore \(photo.title)")
            }
        }

        private func load() async {
            do {
                let ids = trash.photoIDs
                let found = try await photos.service.photos(ids)
                guard !Task.isCancelled else { return }
                // With nothing hidden, a photo the server does not know was deleted elsewhere.
                if environment.allowsNsfwContent { trash.remove(Set(ids).subtracting(found.map(\.id))) }
                loaded = found
                errorMessage = nil
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Trash") {
            PhotosPreview { PhotoTrashView(photos: $0) }
        }
    #endif
#endif
