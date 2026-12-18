import SwiftUI

struct AdministrativeUserRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let user: UserAccount
    let isCurrent: Bool
    let isWorking: Bool
    var canEdit = true
    let onEdit: () -> Void
    let onPassword: () -> Void
    let onToggleEnabled: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: PrismediaSpacing.medium) {
            Button(action: onEdit) {
                HStack(spacing: PrismediaSpacing.medium) {
                    if !dynamicTypeSize.isAccessibilitySize { AccountAvatar(user: user) }
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                        Text(user.displayName).font(.headline)
                        Text("@\(user.username)\(isCurrent ? " · You" : "")")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Label(accessSummary, systemImage: user.isAdmin ? "checkmark.shield" : "books.vertical")
                            .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        if !user.enabled {
                            Label("Disabled", systemImage: "nosign")
                                .font(.caption.bold()).foregroundStyle(PrismediaColor.warning)
                        } else if let lastLoginAt = user.lastLoginAt {
                            Text("Last sign-in \(lastLoginAt, format: .relative(presentation: .named))")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("Never signed in").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(isWorking || !canEdit)
            .accessibilityHint("Edit account and permissions")
            Menu("User Actions", systemImage: "ellipsis.circle") {
                Button("Edit", systemImage: "pencil", action: onEdit)
                    .disabled(!canEdit)
                Button("Reset Password", systemImage: "key", action: onPassword)
                Button(user.enabled ? "Disable" : "Enable", systemImage: "power", action: onToggleEnabled)
                    .disabled(isCurrent)
                Divider()
                Button("Delete User", systemImage: "trash", role: .destructive, action: onDelete)
                    .disabled(isCurrent)
            }
            .labelStyle(.iconOnly)
            .accessibilityLabel("Actions for \(user.displayName)")
            .disabled(isWorking)
        }
        .padding(.vertical, PrismediaSpacing.extraSmall)
    }

    private var accessSummary: String {
        if user.isAdmin { return "Administrator · All libraries" }
        guard let count = user.libraryRootIDs?.count else { return "Member · Access unavailable" }
        if count == 0 { return "Member · No libraries" }
        return "Member · \(count) librar\(count == 1 ? "y" : "ies")"
    }
}

#if DEBUG
    #Preview("User · Accessibility") {
        AdministrativeUserRow(
            user: PrismediaPreviewData.user,
            isCurrent: true,
            isWorking: false,
            onEdit: {}, onPassword: {}, onToggleEnabled: {}, onDelete: {}
        )
        .padding()
        .environment(\.dynamicTypeSize, .accessibility3)
    }

    #Preview {
        AdministrativeUserRow(
            user: PrismediaPreviewData.user,
            isCurrent: true,
            isWorking: false,
            onEdit: {},
            onPassword: {},
            onToggleEnabled: {},
            onDelete: {}
        )
        .padding()
    }
#endif
