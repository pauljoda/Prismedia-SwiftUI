#if os(iOS)
    import SwiftUI

    /// Asks for the name of an album and saves it.
    struct PhotoAlbumNameModifier: ViewModifier {
        @State private var name = ""
        @State private var errorMessage: String?
        let title: LocalizedStringKey
        let suggestion: String
        @Binding var isPresented: Bool
        let save: (String) async throws -> Void

        func body(content: Content) -> some View {
            content
                .alert(title, isPresented: $isPresented) {
                    TextField("Name", text: $name)
                        .accessibilityIdentifier("photos.album-name")
                    Button("Cancel", role: .cancel) {}
                    Button("Save", action: submit)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .onChange(of: isPresented) { if isPresented { name = suggestion } }
                .alert(
                    "Couldn’t Save",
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

        private func submit() {
            let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            Task {
                do {
                    try await save(name)
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    extension View {
        /// Asks for the name of an album, starting from a suggestion, and saves it.
        func photoAlbumName(
            _ title: LocalizedStringKey, suggestion: String = "", isPresented: Binding<Bool>,
            save: @escaping (String) async throws -> Void
        ) -> some View {
            modifier(
                PhotoAlbumNameModifier(title: title, suggestion: suggestion, isPresented: isPresented, save: save))
        }
    }
#endif
