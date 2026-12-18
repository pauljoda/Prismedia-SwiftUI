import Foundation

/// Editable account values, separate from the last account confirmed by the server.
struct AdministrativeUserDraft: Equatable {
    var username: String
    var displayName: String
    var password = ""
    var role: UserRole
    var allowNsfw: Bool
    var canCreateLibraries: Bool
    var canRequestContent: Bool
    var enabled: Bool
    var rootIDs: Set<UUID>

    init(user: UserAccount?) {
        username = user?.username ?? ""
        displayName = user?.displayName ?? ""
        role = user?.role ?? .member
        allowNsfw = user?.allowNsfw ?? false
        canCreateLibraries = user?.canCreateLibraries ?? false
        canRequestContent = user?.canRequestContent ?? false
        enabled = user?.enabled ?? true
        rootIDs = Set(user?.libraryRootIDs ?? [])
    }

    func isValid(requiresPassword: Bool) -> Bool {
        (1...64).contains(trimmedUsername.utf16.count) && (!requiresPassword || password.count >= 8)
    }

    mutating func setAllowNsfw(_ allowed: Bool, roots: [AdministrativeLibraryRoot]) {
        allowNsfw = allowed
        if !allowed { rootIDs.subtract(roots.filter(\.isNsfw).map(\.id)) }
    }

    var createMutation: AdministrativeUserCreateMutation {
        AdministrativeUserCreateMutation(
            username: trimmedUsername, password: password,
            displayName: trimmedDisplayName.isEmpty ? nil : trimmedDisplayName,
            role: role, allowNsfw: allowNsfw, canCreateLibraries: canCreateLibraries,
            canRequestContent: canRequestContent, enabled: enabled
        )
    }

    /// Only changed properties belong in PATCH. In particular, resending a stale
    /// permission could overwrite another administrator's more recent decision.
    func updateMutation(from original: AdministrativeUserDraft, isSelf: Bool) -> AdministrativeUserUpdateMutation {
        AdministrativeUserUpdateMutation(
            username: trimmedUsername == original.trimmedUsername ? nil : trimmedUsername,
            displayName: trimmedDisplayName == original.trimmedDisplayName ? nil : trimmedDisplayName,
            role: isSelf || role == original.role ? nil : role,
            allowNsfw: allowNsfw == original.allowNsfw ? nil : allowNsfw,
            canCreateLibraries: canCreateLibraries == original.canCreateLibraries ? nil : canCreateLibraries,
            canRequestContent: canRequestContent == original.canRequestContent ? nil : canRequestContent,
            enabled: isSelf || enabled == original.enabled ? nil : enabled
        )
    }

    private var trimmedUsername: String { username.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedDisplayName: String { displayName.trimmingCharacters(in: .whitespacesAndNewlines) }
}
