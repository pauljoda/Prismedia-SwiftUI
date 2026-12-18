import SwiftUI

struct AccountSessionsSection: View {
    @State private var sessions: [AccountSession] = []
    @State private var deviceCleanup: AccountDeviceCleanup?
    @State private var isSavingCleanup = false
    @State private var isLoading = true
    @State private var pendingRevocation: AccountSession?
    @State private var message: String?
    @State private var revoking = false
    let service: any AccountServicing
    let onRevokedCurrentSession: () async -> Void

    private var isBusy: Bool { isLoading || revoking || isSavingCleanup }

    var body: some View {
        Section("Signed-in Devices") {
            if let deviceCleanup {
                AccountDeviceCleanupControl(saved: deviceCleanup, isSaving: isSavingCleanup, onSave: saveCleanup)
                    .disabled(isBusy)
            }
            if isLoading && sessions.isEmpty {
                ProgressView("Loading devices…")
            } else if sessions.isEmpty && message == nil {
                ContentUnavailableView("No Active Sessions", systemImage: "rectangle.stack.badge.person.crop")
            } else {
                ForEach(sessions) { session in
                    AccountSessionRow(session: session, isWorking: isBusy) {
                        pendingRevocation = session
                    }
                }
            }
            Button("Refresh Devices", systemImage: "arrow.clockwise") { Task { await load() } }
                .disabled(isBusy)
            if let message { Text(message).font(.footnote).foregroundStyle(PrismediaColor.destructive) }
        }
        .task { if isLoading { await load() } }
        .confirmationDialog(
            pendingRevocation?.isCurrent == true ? "Sign out this device?" : "Revoke this session?",
            isPresented: Binding(get: { pendingRevocation != nil }, set: { if !$0 { pendingRevocation = nil } }),
            titleVisibility: .visible, presenting: pendingRevocation
        ) { target in
            Button(target.isCurrent ? "Sign Out" : "Revoke", role: .destructive) {
                Task { await revoke(target) }
            }
        } message: { target in
            Text("\(target.deviceName ?? target.client ?? "This device") will need the account password to sign in again.")
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            apply(try await service.sessions())
        } catch { message = error.localizedDescription }
    }

    private func apply(_ response: AccountSessionsResponse) {
        deviceCleanup = response.deviceCleanup
        sessions = response.items.sorted {
            if $0.isCurrent != $1.isCurrent { return $0.isCurrent }
            return $0.lastSeenAt > $1.lastSeenAt
        }
        message = nil
    }

    private func saveCleanup(_ policy: AccountDeviceCleanup) async throws {
        guard !isBusy else { return }
        isSavingCleanup = true
        defer { isSavingCleanup = false }
        apply(try await service.updateDeviceCleanup(policy))
    }

    private func revoke(_ target: AccountSession) async {
        guard !isBusy else { return }
        revoking = true
        message = nil
        defer { revoking = false }
        do {
            try await service.revoke(sessionID: target.id)
            pendingRevocation = nil
            if target.isCurrent {
                await onRevokedCurrentSession()
                return
            }
            sessions.removeAll { $0.id == target.id }
        } catch {
            pendingRevocation = nil
            message = error.localizedDescription
        }
    }
}

#if DEBUG
    #Preview { Form { AccountSessionsSection(service: AccountPreviewService(), onRevokedCurrentSession: {}) } }
#endif
