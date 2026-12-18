import SwiftUI

/// Leaving the current session always requires credentials to return.
struct AccountExitConfirmation: ViewModifier {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Binding var action: AccountExit?
    let user: UserAccount
    let onSignOut: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(
            action == .switchAccount ? "Switch accounts?" : "Sign out of this device?",
            isPresented: Binding(get: { action != nil }, set: { if !$0 { action = nil } }),
            titleVisibility: .visible, presenting: action
        ) { target in
            if target == .switchAccount {
                Button("Sign Out and Switch", role: .destructive) {
                    Task { await environment.signOut(switchingAccount: true) }
                }
            } else {
                Button("Sign Out", role: .destructive, action: onSignOut)
            }
            Button("Cancel", role: .cancel) {}
        } message: { target in
            if target == .switchAccount {
                Text("Sign out @\(user.username) on this device, then enter the next account’s username and password on this server.")
            } else {
                Text("You’ll need your password to sign back in as @\(user.username). Other devices stay signed in.")
            }
        }
    }
}
