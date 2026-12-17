import SwiftUI

#if os(iOS) || os(macOS)
    /// Reviews and manual acquisition work remain mounted above both adaptive shells.
    struct RequestSheetHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @State private var workspace = RequestWorkspaceSession()

        func body(content: Content) -> some View {
            @Bindable var state = workspace
            content
                .environment(workspace)
                .onChange(of: environment.session) { old, new in
                    if old?.user.id != new?.user.id || old?.serverURL != new?.serverURL
                        || old?.accessToken != new?.accessToken || old?.user.isAdmin != new?.user.isAdmin
                        || old?.user.canRequestContent != new?.user.canRequestContent {
                        workspace = RequestWorkspaceSession()
                    }
                }
                .onChange(of: environment.allowsNsfwContent) { workspace = RequestWorkspaceSession() }
                .sheet(item: $state.reviewRoute, onDismiss: workspace.finishReview) { route in
                    if let client = environment.client, let user = environment.session?.user,
                        user.isAdmin || user.canRequestContent {
                        RequestIdentifyFlowSheet(mode: .request, phase: workspace.flowPhase, showsBackToSearch: true) {
                            RequestReviewView(
                                service: AdministrationRequestFeatureService(administration: AdministrationService(client: client)),
                                route: route,
                                hidesNsfw: !client.allowsNsfwContent,
                                flowPhase: $state.flowPhase,
                                onNavigateToEntity: { intent in
                                    router.open(link: EntityLink(entityID: intent.entityID, kind: intent.entityKind))
                                    workspace.reviewRoute = nil
                                }
                            )
                        }
                        #if os(iOS)
                            .presentationSizing(.page)
                        #endif
                    }
                }
                .sheet(item: $state.acquisition) { item in
                    if let client = environment.client, environment.session?.user.isAdmin == true {
                        RequestActivityAcquisitionDetailView(
                            acquisitionID: item.id, service: client, onEnterReleaseDate: releaseDateAction(item)
                        )
                        #if os(iOS)
                            .presentationSizing(.page)
                        #endif
                    }
                }
                .sheet(isPresented: $state.showsSettings) {
                    if let client = environment.client, environment.session?.user.isAdmin == true {
                        RequestAcquisitionSettingsView(service: AdministrationService(client: client))
                    }
                }
                #if os(iOS)
                    .sheet(isPresented: Binding(
                        get: { workspace.webPath != nil },
                        set: { if !$0 { workspace.webPath = nil } }
                    )) {
                        if let path = workspace.webPath, let session = environment.session {
                            NavigationStack {
                                EmbeddedAdminContentView(session: session, path: path)
                                    .navigationTitle("Web Manager")
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar {
                                        ToolbarItem(placement: .confirmationAction) {
                                            PrismediaToolbarActionButton("Done", systemImage: "checkmark") {
                                                workspace.webPath = nil
                                            }
                                        }
                                    }
                            }
                            .presentationSizing(.page)
                        }
                    }
                #endif
        }

        private func releaseDateAction(_ item: RequestActivityDownload) -> (@MainActor @Sendable () -> Void)? {
            guard let entityID = item.entityID else { return nil }
            return { @MainActor @Sendable in
                router.open(link: EntityLink(entityID: entityID, kind: item.kind, intent: .editReleaseDate))
            }
        }
    }
#endif
