import Foundation
import Observation

/// Retains confirmed account writes so a failed library-access request can be retried safely.
@Observable @MainActor
final class AdministrativeUserSaveSession {
    private(set) var account: UserAccount?
    private(set) var hasSavedAccount = false
    private(set) var libraryAccessNeedsRetry = false
    private(set) var isSaving = false
    private(set) var error: String?

    private(set) var confirmed: AdministrativeUserDraft

    init(user: UserAccount?) {
        account = user
        confirmed = AdministrativeUserDraft(user: user)
    }

    func dismissError() { error = nil }

    /// Saves one immutable draft, then its library grants. A confirmed creation is never repeated.
    func save(
        _ draft: AdministrativeUserDraft,
        currentUserID: UUID,
        service: any UserAdministrationServicing
    ) async -> UserAccount? {
        guard !isSaving, draft.isValid(requiresPassword: account == nil) else { return nil }
        isSaving = true
        error = nil
        defer { isSaving = false }
        do {
            let saved: UserAccount
            if let account {
                let changes = draft.updateMutation(from: confirmed, isSelf: account.id == currentUserID)
                if changes == AdministrativeUserUpdateMutation() {
                    saved = account
                } else {
                    saved = try await service.update(id: account.id, mutation: changes)
                }
            } else {
                saved = try await service.create(draft.createMutation)
            }
            account = saved
            hasSavedAccount = true
            // PATCH omits library grants. Keep the last confirmed set until
            // the separate replacement succeeds, even across partial retries.
            let priorGrants = confirmed.rootIDs
            confirmed = draft
            confirmed.password = ""
            confirmed.rootIDs = priorGrants
            if !saved.isAdmin && (draft.rootIDs != priorGrants || libraryAccessNeedsRetry) {
                libraryAccessNeedsRetry = true
                try await service.replaceLibraryAccess(id: saved.id, rootIDs: Array(draft.rootIDs))
                confirmed.rootIDs = draft.rootIDs
            }
            libraryAccessNeedsRetry = false
            return saved
        } catch {
            self.error = error.localizedDescription
            return nil
        }
    }
}
