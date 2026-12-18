import SwiftUI

#if os(iOS)
    /// Editors stay mounted above the tab/sidebar switch, including text drafts and nested navigation.
    struct AdministrativeSettingsHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @State private var workspace = AdministrativeSettingsWorkspace()

        func body(content: Content) -> some View {
            @Bindable var state = workspace
            content
                .environment(workspace)
                .onChange(of: environment.session) { workspace = AdministrativeSettingsWorkspace() }
                .onChange(of: environment.allowsNsfwContent) { workspace = AdministrativeSettingsWorkspace() }
                .sheet(item: $state.page, onDismiss: finish) { page in
                    if let session = environment.session, let client = environment.client,
                       session.user.isAdmin || session.user.canCreateLibraries {
                        NavigationStack {
                            editor(page, session: session, client: client)
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbar {
                                    ToolbarItem(placement: .cancellationAction) {
                                        PrismediaToolbarActionButton("Close", systemImage: "xmark") { state.page = nil }
                                            .disabled(workspace.busy)
                                    }
                                }
                        }
                        .interactiveDismissDisabled(workspace.busy)
                        .presentationSizing(.page)
                    }
                }
        }

        @ViewBuilder private func editor(
            _ page: AdministrativeSettingsPage, session: AuthSession, client: PrismediaAPIClient
        ) -> some View {
            switch page {
            case .libraries:
                AdministrativeLibrariesView(user: session.user, service: LibraryAdministrationService(client: client),
                    userService: session.user.isAdmin ? UserAdministrationService(client: client) : nil)
            case .grids:
                AppSettingsView()
            case .web:
                EmbeddedAdminContentView(session: session, path: "/settings?nativeContent")
                    .navigationTitle("Web Manager")
            case .users where session.user.isAdmin:
                AdministrativeUsersView(currentUser: session.user, service: UserAdministrationService(client: client),
                                        libraryService: LibraryAdministrationService(client: client))
            case .backups where session.user.isAdmin:
                AdministrativeDatabaseBackupsView(
                    service: DatabaseBackupService(client: client),
                    onRestoreScheduled: { await environment.beginDatabaseRestore() })
            case .diagnostics where session.user.isAdmin:
                AdministrativeServerHealthView(workspace: workspace, checks: client, service: DiagnosticsService(client: client))
            case .settings(let id, let query) where session.user.isAdmin:
                AdministrativeServerSettingsEditor(
                    workspace: workspace, sectionID: id, initialQuery: query, service: AdministrationService(client: client),
                    hidesNsfw: !environment.allowsNsfwContent)
            default:
                ContentUnavailableView("Settings Unavailable", systemImage: "lock")
            }
        }

        private func finish() {
            guard environment.session?.user.isAdmin == true, let client = environment.client else { return }
            if workspace.opensJobs, let jobs = ModeCatalog.operate.destination(id: AdministrativeDestination.jobs.rawValue) {
                workspace.opensJobs = false
                router.selectRoot(mode: ModeCatalog.operate, destination: jobs)
            } else if workspace.needsRefresh {
                workspace.needsRefresh = false
                Task { await workspace.refresh(service: AdministrationService(client: client), client: client) }
            }
        }
    }
#endif
