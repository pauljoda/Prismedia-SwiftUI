import SwiftUI
import UniformTypeIdentifiers

#if os(iOS) || os(macOS)
    /// Keep importers, transfers and editors mounted while a fold replaces the navigation shell.
    struct AdministrativeFilesHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var workspace = AdministrativeFileWorkspace()

        func body(content: Content) -> some View {
            @Bindable var state = workspace
            content
                .environment(workspace)
                .modifier(AdministrativeFileConfirmations(workspace: workspace))
                .onChange(of: environment.session) { old, new in
                    if old?.user.id != new?.user.id || old?.serverURL != new?.serverURL
                        || old?.accessToken != new?.accessToken || new?.user.isAdmin != true { reset() }
                }
                .onChange(of: environment.allowsNsfwContent) { reset() }
                .sheet(item: $state.presentation, onDismiss: workspace.finishPresentation) { destination in
                    if let service = workspace.service, let location = workspace.path.last {
                        editor(destination, at: location, service: service)
                    }
                }
                .sheet(isPresented: $state.showsTransfer, onDismiss: workspace.finishTransfer) {
                    if let transfer = workspace.transfer {
                        AdministrativeFileTransferView(session: transfer)
                    }
                }
                .fileImporter(
                    isPresented: $state.showsImporter,
                    allowedContentTypes: workspace.importsFolder ? [.folder] : [.item],
                    allowsMultipleSelection: true,
                    onCompletion: importSelection,
                    onCancellation: { workspace.importerLocation = nil }
                )
                #if os(iOS)
                    .sheet(isPresented: $state.showsWebManager) {
                        if let session = environment.session, session.user.isAdmin {
                            NavigationStack {
                                EmbeddedAdminContentView(session: session, path: "/files?nativeContent")
                                    .navigationTitle("Web Manager")
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar {
                                        ToolbarItem(placement: .confirmationAction) {
                                            PrismediaToolbarActionButton("Done", systemImage: "checkmark") {
                                                workspace.showsWebManager = false
                                                workspace.revision += 1
                                            }
                                        }
                                    }
                            }
                            .presentationSizing(.page)
                        }
                    }
                #endif
        }

        @ViewBuilder private func editor(
            _ destination: AdministrativeFilePresentation, at location: AdministrativeFileLocation,
            service: any FileAdministrationServicing
        ) -> some View {
            switch destination {
            case .details(let entry):
                AdministrativeFileDetailView(entry: entry, isReadOnly: !workspace.isWritable(entry.rootID), service: service) {
                    workspace.handle($0, entry: entry)
                }
            case .name(let action):
                AdministrativeFileNameEditor(action: action, location: location, service: service) {
                    workspace.revision += 1
                }
            case .move(let entry):
                AdministrativeFileMoveSheet(entry: entry, roots: workspace.destinations, service: service) {
                    workspace.revision += 1
                }
            }
        }

        private func importSelection(_ result: Result<[URL], Error>) {
            guard let location = workspace.importerLocation else { return }
            workspace.importerLocation = nil
            switch result {
            case .success(let urls):
                if !urls.isEmpty { workspace.beginTransfer(.upload(urls, location)) }
            case .failure(let error): workspace.message = error.localizedDescription
            }
        }

        private func reset() {
            let transfer = workspace.transfer
            workspace = AdministrativeFileWorkspace()
            if let transfer { Task { await transfer.close() } }
        }
    }
#endif
