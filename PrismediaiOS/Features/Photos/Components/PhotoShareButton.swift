#if os(iOS)
    import SwiftUI

    /// Downloads the originals of photos and offers to share them.
    struct PhotoShareButton: View {
        private struct Files: Identifiable {
            let id = UUID()
            let urls: [URL]
        }

        @State private var files: Files?
        @State private var download: Task<Void, Never>?
        @State private var errorMessage: String?
        let photos: [EntityThumbnail]
        let service: any PhotoEditing

        var body: some View {
            Button(
                download == nil ? "Share" : "Cancel Download",
                systemImage: download == nil ? "square.and.arrow.up" : "xmark.circle"
            ) {
                if let download { download.cancel() } else { share() }
            }
            .symbolEffect(.pulse, isActive: download != nil)
            .contentTransition(.symbolEffect(.replace))
            .accessibilityIdentifier("photos.share")
            .sheet(item: $files) { files in
                ShareSheet(files: files.urls)
                    .presentationDetents([.medium, .large])
                    .ignoresSafeArea()
                    .onDisappear { remove(files) }
            }
            .alert(
                "Couldn’t Share",
                isPresented: Binding {
                    errorMessage != nil
                } set: {
                    if !$0 { errorMessage = nil }
                }
            ) {
            } message: {
                Text(errorMessage ?? "")
            }
        }

        private func share() {
            download = Task {
                defer { download = nil }
                do {
                    files = Files(urls: try await service.downloadOriginals(photos))
                } catch {
                    if !Task.isCancelled { errorMessage = error.localizedDescription }
                }
            }
        }

        private func remove(_ files: Files) {
            if let folder = files.urls.first?.deletingLastPathComponent() {
                try? FileManager.default.removeItem(at: folder)
            }
        }
    }

    #if DEBUG
        #Preview("Photo Share Button") {
            PhotosPreview { PhotoShareButton(photos: [PhotosPreviewLibrary.photos[0]], service: $0.service) }
        }
    #endif
#endif
