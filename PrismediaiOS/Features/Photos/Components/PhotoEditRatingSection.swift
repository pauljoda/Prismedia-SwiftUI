#if os(iOS)
    import SwiftUI

    /// The rating of the photos that are being edited.
    struct PhotoEditRatingSection: View {
        let edit: PhotoEdit

        var body: some View {
            Section {
                EntityDetailStarRatingControl(value: edit.sharedRating ?? nil, isDisabled: edit.isSaving) {
                    edit.rating = .set($0)
                }
                .frame(maxWidth: .infinity)
                if edit.sharedRating == nil {
                    Button("Clear All", systemImage: "star.slash") { edit.rating = .set(nil) }
                }
            } header: {
                HStack {
                    Text("Rating")
                    Spacer()
                    if edit.sharedRating == nil { Text("Mixed") }
                }
            }
        }
    }

    #if DEBUG
        #Preview("Edit Photo Ratings") {
            @Previewable @State var edit = PhotoEdit(photos: Array(PhotosPreviewLibrary.photos.prefix(4)))
            PhotosPreview { _ in
                Form { PhotoEditRatingSection(edit: edit) }
                    .task { await edit.loadSummary(with: PhotosPreviewService()) }
            }
        }
    #endif
#endif
