import SwiftUI

/// Gives something that was found in photos, such as a trip, another name.
struct PhotoRenameButton: View {
    @State private var isNaming = false
    let title: LocalizedStringKey
    let name: String
    /// Whether it can go back to its original name.
    let isRenamed: Bool
    /// Saves a name, or nil for the original one.
    let save: (String?) async throws -> Void

    var body: some View {
        Button(title, systemImage: "pencil") { isNaming = true }
            .labelStyle(.iconOnly)
            .foregroundStyle(PrismediaColor.textSecondary)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .buttonStyle(.plain)
            .accessibilityIdentifier("photos.rename")
            .photoName(
                title, suggestion: name, isPresented: $isNaming,
                reset: isRenamed ? { try await save(nil) } : nil
            ) { try await save($0) }
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Rename Button") {
        PhotosPreview { _ in
            PhotoRenameButton(title: "Rename Trip", name: "Portugal", isRenamed: true) { _ in }
        }
    }
#endif
