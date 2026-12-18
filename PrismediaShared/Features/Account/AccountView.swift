import SwiftUI

struct AccountView: View {
    @Environment(PrismediaAppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var exit: AccountExit?
    @State private var sessionRevision = 0
    let user: UserAccount
    let service: any AccountServicing
    let playbackPreferences: VideoPlaybackPreferences

    var body: some View {
        NavigationStack {
            Form {
                AccountProfileSection(user: user, service: service) {
                    await environment.verifyCurrentSession()
                }
                Section {
                    #if os(iOS)
                        if user.isAdmin || user.canCreateLibraries {
                            PhotoBackupStatusRow()
                        }
                    #endif
                    if user.allowNsfw {
                        Toggle(isOn: Binding(
                            get: { environment.allowsNsfwContent },
                            set: { environment.setAllowsNsfwContent($0) }
                        )) {
                            Label("Show NSFW Content", systemImage: "eye")
                        }
                    }
                    NavigationLink {
                        Form { AccountPasswordSection(service: service) { sessionRevision += 1 } }
                            .prismediaScreenBackground()
                            .navigationTitle("Change Password")
                    } label: {
                        Label("Change Password", systemImage: "key")
                    }
                }
                VideoPlaybackEngineSettingsSection(
                    playbackPreferences: playbackPreferences
                )
                AccountSessionsSection(service: service) { await environment.signOut() }
                    .id(sessionRevision)
                Section {
                    Button("Switch Account", systemImage: "person.2") { exit = .switchAccount }
                    Button("Sign Out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                        exit = .signOut
                    }
                }
            }
            .modifier(AccountExitConfirmation(action: $exit, user: user, onSignOut: {
                Task { await environment.signOut() }
            }))
            .prismediaScreenBackground()
            .navigationTitle("Account")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    PrismediaToolbarActionButton("Done", systemImage: "checkmark") {
                        dismiss()
                    }
                }
            }
        }
        .accessibilityIdentifier("account")
    }
}

#if DEBUG
    #Preview("Account · Content") {
        PreviewShell(signedIn: true) {
            AccountView(
                user: PrismediaPreviewData.user,
                service: AccountPreviewService(),
                playbackPreferences: VideoPlaybackPreferences(
                    store: InMemoryVideoPlaybackEnginePreferenceStore(),
                    vlcNetworkCachingStore: InMemoryVLCNetworkCachingPreferenceStore()
                )
            )
        }
        #if os(iOS)
            .environment(PhotoBackupPreviewData.session())
        #endif
    }

    #Preview("Account · Accessibility") {
        PreviewShell(signedIn: true) {
            AccountView(
                user: PrismediaPreviewData.user,
                service: AccountPreviewService(),
                playbackPreferences: VideoPlaybackPreferences(
                    store: InMemoryVideoPlaybackEnginePreferenceStore(),
                    vlcNetworkCachingStore: InMemoryVLCNetworkCachingPreferenceStore()
                )
            )
            .environment(\.dynamicTypeSize, .accessibility3)
        }
        #if os(iOS)
            .environment(PhotoBackupPreviewData.session())
        #endif
    }
#endif
