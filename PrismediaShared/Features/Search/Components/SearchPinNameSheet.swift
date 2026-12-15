import SwiftUI

/// Names a private live search on creation or rename. Keep the draft in place if a save fails.
struct SearchPinNameSheet: View {

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var name: String
    @State private var saving = false
    @State private var errorMessage: String?

    private let title: String
    private let save: @MainActor (String) async throws -> Void

    init(title: String, initialName: String, save: @escaping @MainActor (String) async throws -> Void) {
        self.title = title
        _name = State(initialValue: initialName)
        self.save = save
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Shelf name", text: $name)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(submit)
                        .disabled(saving)
                        .accessibilityIdentifier("search.pin.name")
                } header: {
                    Text("Shelf Name")
                } footer: {
                    if let message = validationMessage ?? errorMessage {
                        Text(message)
                            .foregroundStyle(PrismediaColor.destructive)
                    } else {
                        Text("Only you can see this shelf. Results update as your library changes.")
                    }
                }
                if saving {
                    ProgressView("Saving…")
                }
            }
            .formStyle(.grouped)
            .prismediaScreenBackground()
            .navigationTitle(title)
            .prismediaInlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                        .disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    PrismediaToolbarActionButton("Save", systemImage: "checkmark", action: submit)
                        .disabled(!canSave)
                        .accessibilityIdentifier("search.pin.save")
                }
            }
        }
        .onAppear { focused = true }
        .onChange(of: name) { errorMessage = nil }
        .interactiveDismissDisabled(saving)
        #if os(macOS)
            .frame(minWidth: 380, minHeight: 260)
        #elseif os(iOS)
            .presentationDetents([.medium, .large])
        #endif
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var validationMessage: String? {
        guard !trimmedName.isEmpty else { return nil }
        do {
            _ = try SearchPinRequest(name: trimmedName)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    private var canSave: Bool { !saving && !trimmedName.isEmpty && validationMessage == nil }

    private func submit() {
        guard canSave else { return }
        let submitted = trimmedName
        saving = true
        errorMessage = nil
        Task {
            defer { saving = false }
            do {
                try await save(submitted)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#if DEBUG
    #Preview("Pin to Home") {
        SearchPinNameSheet(title: "Pin to Home", initialName: "Movie Night") { _ in }
            .preferredColorScheme(.dark)
    }
#endif
