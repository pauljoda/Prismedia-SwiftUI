import SwiftUI

/// Asks for a name and saves it.
struct PhotoNameModifier: ViewModifier {
    @State private var name = ""
    @State private var errorMessage: String?
    let title: LocalizedStringKey
    let suggestion: String
    @Binding var isPresented: Bool
    /// Goes back to the original name, or nil if it has that already.
    let reset: (() async throws -> Void)?
    let save: (String) async throws -> Void

    func body(content: Content) -> some View {
        content
            .alert(title, isPresented: $isPresented) {
                TextField("Name", text: $name)
                    .accessibilityIdentifier("photos.name")
                Button("Cancel", role: .cancel) {}
                if let reset { Button("Original Name") { run(reset) } }
                Button("Save") { run { [trimmedName] in try await save(trimmedName) } }
                    .disabled(trimmedName.isEmpty)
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

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func run(_ change: @escaping () async throws -> Void) {
        Task {
            do {
                try await change()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

extension View {
    /// Asks for a name, starting from a suggestion, and saves it. With `reset` it can also go back to the original.
    func photoName(
        _ title: LocalizedStringKey, suggestion: String = "", isPresented: Binding<Bool>,
        reset: (() async throws -> Void)? = nil, save: @escaping (String) async throws -> Void
    ) -> some View {
        modifier(
            PhotoNameModifier(
                title: title, suggestion: suggestion, isPresented: isPresented, reset: reset, save: save))
    }
}
