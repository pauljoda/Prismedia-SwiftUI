import SwiftUI

struct AdministrativeUserEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AdministrativeUserDraft
    @State private var reviewing = false
    @State private var discarding = false
    private let original: AdministrativeUserDraft
    private let hasGrantSnapshot: Bool
    @State private var saveSession: AdministrativeUserSaveSession
    let currentUserID: UUID
    let roots: [AdministrativeLibraryRoot]
    let service: any UserAdministrationServicing
    let onSaved: (UserAccount) -> Void

    init(
        target: AdministrativeUserEditorTarget,
        currentUserID: UUID,
        roots: [AdministrativeLibraryRoot],
        service: any UserAdministrationServicing,
        onSaved: @escaping (UserAccount) -> Void
    ) {
        original = AdministrativeUserDraft(user: target.user)
        hasGrantSnapshot = target.user == nil || target.user?.libraryRootIDs != nil
        self.currentUserID = currentUserID
        self.roots = roots
        self.service = service
        self.onSaved = onSaved
        _draft = State(initialValue: AdministrativeUserDraft(user: target.user))
        _saveSession = State(initialValue: AdministrativeUserSaveSession(user: target.user))
    }

    var body: some View {
        NavigationStack {
            Form {
                if saveSession.libraryAccessNeedsRetry && !saveSession.isSaving {
                    Section {
                        Text("Account saved. Library access still needs to be saved.")
                        Button("Retry Save", systemImage: "arrow.clockwise") { Task { await save() } }
                            .disabled(!isValid)
                    }
                }
                if saveSession.isSaving { Section { ProgressView("Saving user…") } }
                AdministrativeUserAccountFields(draft: $draft, requiresPassword: saveSession.account == nil)
                Section {
                    Picker("Role", selection: $draft.role) {
                        Text("Member").tag(UserRole.member)
                        Text("Administrator").tag(UserRole.admin)
                    }
                    .disabled(isSelf)
                    Toggle("Account enabled", isOn: $draft.enabled).disabled(isSelf)
                } header: {
                    Text("Account Access")
                } footer: {
                    if isSelf { Text("You cannot disable your own account or change your own role.") }
                }
                Section {
                    Toggle("Allow NSFW content", isOn: Binding(
                        get: { draft.allowNsfw },
                        set: { draft.setAllowNsfw($0, roots: roots) }
                    ))
                    if draft.role == .admin {
                        Label("Create libraries", systemImage: "checkmark")
                        Label("Request content", systemImage: "checkmark")
                    } else {
                        Toggle(isOn: $draft.canCreateLibraries) {
                            Text("Create libraries")
                            Text("Also enables Photo Backup on iPhone and iPad.")
                        }
                        Toggle("Request content", isOn: $draft.canRequestContent)
                    }
                } header: {
                    Text("Permissions")
                } footer: {
                    if original.allowNsfw && !draft.allowNsfw {
                        Text("Saving removes all NSFW library grants, including hidden ones.")
                    } else if draft.role == .admin {
                        Text("Library creation and requests are included with the administrator role.")
                    }
                }
                AdministrativeUserLibrariesSection(draft: $draft, roots: roots, hasGrantSnapshot: hasGrantSnapshot)
            }
            .disabled(saveSession.isSaving)
            .prismediaScreenBackground()
            .navigationTitle(saveSession.account == nil ? "Add User" : "Edit User")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    PrismediaToolbarActionButton("Close", systemImage: "xmark") {
                        if hasChanges { discarding = true } else { dismiss() }
                    }
                        .disabled(saveSession.isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    PrismediaToolbarActionButton("Save", systemImage: "checkmark") { reviewing = true }
                        .disabled(!hasChanges || !isValid || saveSession.isSaving)
                }
            }
        }
        .interactiveDismissDisabled(saveSession.isSaving || hasChanges)
        .confirmationDialog("Save changes for @\(draft.username)?", isPresented: $reviewing, titleVisibility: .visible) {
            Button("Save Changes") { Task { await save() } }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text(reviewSummary)
        }
        .confirmationDialog("Discard unsaved changes?", isPresented: $discarding, titleVisibility: .visible) {
            Button("Discard Changes", role: .destructive) { dismiss() }
        } message: {
            if saveSession.libraryAccessNeedsRetry {
                Text("The account was already saved. Its pending library access changes will be discarded.")
            }
        }
        .alert(
            saveSession.libraryAccessNeedsRetry ? "Library Access Not Saved" : "Unable to Save User",
            isPresented: Binding(
                get: { saveSession.error != nil },
                set: { if !$0 { saveSession.dismissError() } }
            )
        ) {
            Button("Retry Save") { Task { await save() } }
                .disabled(!isValid)
            Button("Keep Editing", role: .cancel) { }
        } message: {
            if saveSession.libraryAccessNeedsRetry {
                Text("The account was saved. Retry to finish saving its library access. \(saveSession.error ?? "")")
            } else {
                Text(saveSession.error ?? "")
            }
        }
    }

    private var isSelf: Bool { saveSession.account?.id == currentUserID }
    private var isValid: Bool { draft.isValid(requiresPassword: saveSession.account == nil) }
    private var hasChanges: Bool { draft != original || saveSession.libraryAccessNeedsRetry }

    private var reviewSummary: String {
        let baseline = saveSession.confirmed
        let creating = saveSession.account == nil
        let roleChanged = creating || draft.role != baseline.role
        var changes: [String] = []
        if !creating && (draft.username != baseline.username || draft.displayName != baseline.displayName) {
            changes.append("Update profile details.")
        }
        if draft.enabled != baseline.enabled {
            changes.append(draft.enabled ? "Enable sign-in." : "Disable sign-in and end active sessions.")
        }
        if draft.role == .admin {
            if roleChanged { changes.append("Grant administrator access to the server and all libraries.") }
        } else {
            if roleChanged {
                changes.append(hasGrantSnapshot ? "Member · \(draft.rootIDs.count) assigned \(draft.rootIDs.count == 1 ? "library" : "libraries")" : "Member access · Library grants unchanged")
            }
            if draft.canCreateLibraries != baseline.canCreateLibraries || (roleChanged && !creating) {
                changes.append(draft.canCreateLibraries
                    ? "Allow library creation and Photo Backup." : "Remove library creation and Photo Backup.")
            }
            if draft.canRequestContent != baseline.canRequestContent || (roleChanged && !creating) {
                changes.append(draft.canRequestContent ? "Allow content requests." : "Block content requests.")
            }
            let removed = baseline.rootIDs.subtracting(draft.rootIDs)
            let added = draft.rootIDs.subtracting(baseline.rootIDs)
            if !removed.isEmpty { changes.append("Remove access to " + libraryNames(removed) + ".") }
            if !added.isEmpty { changes.append("Grant access to " + libraryNames(added) + ".") }
        }
        if draft.allowNsfw != baseline.allowNsfw {
            changes.append(draft.allowNsfw ? "Allow NSFW content." : "Block NSFW content and remove restricted library grants.")
        }
        return changes.joined(separator: "\n")
    }

    private func libraryNames(_ ids: Set<UUID>) -> String {
        let labels = roots.filter { ids.contains($0.id) }.map(\.label)
        guard labels.count == ids.count, labels.count <= 3 else { return "\(ids.count) libraries" }
        return labels.formatted()
    }

    private func save() async {
        guard !saveSession.isSaving, isValid else { return }
        let result = await saveSession.save(draft, currentUserID: currentUserID, service: service)
        if saveSession.hasSavedAccount, let account = saveSession.account {
            draft.password = ""
            onSaved(account)
        }
        if result != nil { dismiss() }
    }
}

#if DEBUG
    #Preview("User Editor") {
        AdministrativeUserEditor(
            target: AdministrativeUserEditorTarget(),
            currentUserID: PrismediaPreviewData.user.id,
            roots: [], service: Step3AdministrationPreviewService(), onSaved: { _ in }
        )
    }
#endif
