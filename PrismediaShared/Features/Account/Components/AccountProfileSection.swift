import SwiftUI

struct AccountProfileSection: View {
    @State private var displayName: String
    @State private var editing = false
    @State private var failed = false
    @State private var isSaving = false
    @State private var message: String?
    let user: UserAccount
    let service: any AccountServicing
    let onSaved: () async -> Void

    init(user: UserAccount, service: any AccountServicing, onSaved: @escaping () async -> Void) {
        self.user = user
        self.service = service
        self.onSaved = onSaved
        _displayName = State(initialValue: user.displayName)
    }

    var body: some View {
        Section {
            HStack(spacing: PrismediaSpacing.medium) {
                AccountAvatar(user: user, prominent: true)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(user.displayName).font(.title3.bold())
                    Text("@\(user.username) · \(user.isAdmin ? "Administrator" : "Member")")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                Button(editing ? "Cancel" : "Edit Profile", systemImage: editing ? "xmark" : "pencil") {
                    displayName = user.displayName
                    message = nil
                    editing.toggle()
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .disabled(isSaving)
                .accessibilityIdentifier("account.edit-profile")
            }
            .padding(.vertical, PrismediaSpacing.small)
            if editing {
                PrismediaFormField("Display name") {
                    TextField("Display name", text: $displayName)
                        .textContentType(.name)
                        .disabled(isSaving)
                        .onChange(of: displayName) { message = nil }
                }
                if !isValid {
                    Text("Use 1 to 128 characters.").font(.footnote).foregroundStyle(PrismediaColor.destructive)
                }
                Button(isSaving ? "Saving…" : "Save Profile", systemImage: "checkmark") { Task { await save() } }
                    .disabled(!isValid || isSaving || displayName.trimmingCharacters(in: .whitespacesAndNewlines) == user.displayName)
            }
            if let message {
                Text(message).font(.footnote).foregroundStyle(failed ? PrismediaColor.destructive : PrismediaColor.textSecondary)
            }
            #if os(iOS) || os(macOS)
                DisclosureGroup {
                    LabeledContent("Libraries", value: user.isAdmin ? "All" : "Assigned only")
                    LabeledContent("Create libraries", value: user.isAdmin || user.canCreateLibraries ? "Allowed" : "Off")
                    LabeledContent("Request content", value: user.isAdmin || user.canRequestContent ? "Allowed" : "Off")
                    LabeledContent("NSFW content", value: user.allowNsfw ? "Allowed" : "Off")
                } label: {
                    Label("Permissions", systemImage: "lock.shield")
                }
            #endif
        }
    }

    private var isValid: Bool {
        let count = displayName.trimmingCharacters(in: .whitespacesAndNewlines).count
        return (1...128).contains(count)
    }

    private func save() async {
        guard isValid, !isSaving else { return }
        isSaving = true
        failed = false
        defer { isSaving = false }
        do {
            _ = try await service.updateProfile(
                displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            await onSaved()
            editing = false
            message = "Profile saved."
        } catch {
            failed = true
            message = error.localizedDescription
        }
    }
}

#if DEBUG
    #Preview {
        Form { AccountProfileSection(user: PrismediaPreviewData.user, service: AccountPreviewService(), onSaved: {}) }
    }
#endif
