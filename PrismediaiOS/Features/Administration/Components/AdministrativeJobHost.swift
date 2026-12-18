import SwiftUI

#if os(iOS)
    struct AdministrativeJobHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var workspace = AdministrativeJobWorkspace()

        func body(content: Content) -> some View {
            @Bindable var state = workspace
            content
                .environment(workspace)
                .onChange(of: environment.session) { workspace = AdministrativeJobWorkspace() }
                .onChange(of: environment.allowsNsfwContent) { workspace = AdministrativeJobWorkspace() }
                .sheet(item: $state.selected) { job in
                    if let session = workspace.session, environment.session?.user.isAdmin == true {
                        AdministrativeJobInspector(job: job, session: session)
                    }
                }
                .sheet(item: $state.workflow) { graph in
                    if let client = environment.client, environment.session?.user.isAdmin == true {
                        AdministrativeWorkflowInspector(graph: graph, client: client)
                    }
                }
                .sheet(isPresented: $state.showsWeb) {
                    if let session = environment.session, session.user.isAdmin {
                        NavigationStack {
                            EmbeddedAdminContentView(session: session, path: "/jobs?nativeContent")
                                .navigationTitle("Web Manager")
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbar {
                                    ToolbarItem(placement: .confirmationAction) {
                                        PrismediaToolbarActionButton("Done", systemImage: "checkmark") {
                                            workspace.showsWeb = false
                                        }
                                    }
                                }
                        }
                        .presentationSizing(.page)
                    }
                }
        }
    }
#endif
