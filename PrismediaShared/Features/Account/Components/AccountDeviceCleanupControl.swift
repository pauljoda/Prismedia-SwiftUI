import SwiftUI

/// Stages changes locally so choosing an interval never signs out a device.
struct AccountDeviceCleanupControl: View {
    let saved: AccountDeviceCleanup
    let isSaving: Bool
    let onSave: (AccountDeviceCleanup) async throws -> Void
    @State private var draft: AccountDeviceCleanup
    @State private var confirming = false
    @State private var errorMessage: String?

    init(saved: AccountDeviceCleanup, isSaving: Bool, onSave: @escaping (AccountDeviceCleanup) async throws -> Void) {
        self.saved = saved
        self.isSaving = isSaving
        self.onSave = onSave
        _draft = State(initialValue: saved)
    }

    var body: some View {
        Toggle(isOn: $draft.enabled) {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                Text("Auto clear stale devices")
                Text("Sign out inactive devices on this account.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("account.device-cleanup")
        .onChange(of: saved) { draft = saved }
        .onChange(of: draft) { errorMessage = nil }
        if draft.enabled {
            Picker("Inactivity limit", selection: $draft.days) {
                ForEach(AccountDeviceCleanup.allowedDays, id: \.self) { days in
                    Text(days == 1 ? "1 day" : "\(days) days").tag(days)
                }
            }
            .accessibilityIdentifier("account.device-cleanup.days")
        }
        if draft != saved {
            Button(isSaving ? "Saving…" : "Save Changes", systemImage: "checkmark") {
                if draft.requiresConfirmation(from: saved) {
                    confirming = true
                } else {
                    Task { await save() }
                }
            }
            .confirmationDialog(
                "Apply the inactivity limit?", isPresented: $confirming, titleVisibility: .visible
            ) {
                Button("Apply Limit", role: .destructive) { Task { await save() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Devices inactive for more than \(interval) will be signed out immediately. They’ll need to sign in again.")
            }
            if let errorMessage {
                Text(errorMessage).font(.footnote).foregroundStyle(PrismediaColor.destructive)
            }
        }
    }

    private var interval: String { draft.days == 1 ? "1 day" : "\(draft.days) days" }

    private func save() async {
        errorMessage = nil
        do { try await onSave(draft) }
        catch { errorMessage = error.localizedDescription }
    }
}

#if DEBUG
    #Preview {
        Form {
            AccountDeviceCleanupControl(saved: .init(enabled: true, days: 60), isSaving: false) { _ in }
        }
    }
#endif
