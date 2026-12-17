import SwiftUI

#if os(iOS) || os(macOS)
    struct AdministrativeFilesView: View {
        @Environment(AdministrativeFileWorkspace.self) private var workspace
        @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 250
        let service: any FileAdministrationServicing

        init(service: any FileAdministrationServicing) { self.service = service }

        private var libraries: [AdministrativeFileRoot] {
            let query = workspace.rootQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            return workspace.roots.items.filter {
                query.isEmpty || $0.label.localizedStandardContains(query) || $0.path.localizedStandardContains(query)
            }
        }

        var body: some View {
            @Bindable var state = workspace
            NavigationStack(path: $state.path) {
                ScrollView {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                        Text("Libraries").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                        PrismediaFilterField(label: "Filter libraries", prompt: "Filter by name or path", text: $state.rootQuery)
                        if let error = workspace.roots.errorMessage {
                            PrismediaRetryView(
                                title: "Couldn’t Load Libraries", message: error, isRetrying: workspace.roots.isLoading,
                                retry: { Task { await load() } })
                        }
                        if libraries.isEmpty && workspace.roots.errorMessage == nil {
                            emptyState
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: PrismediaSpacing.medium)],
                                  spacing: PrismediaSpacing.medium) {
                            ForEach(libraries) { root in
                                NavigationLink(
                                    value: AdministrativeFileLocation(rootID: root.id, rootLabel: root.label, path: "")
                                ) {
                                    AdministrativeFileRootRow(root: root)
                                        .padding(PrismediaSpacing.medium)
                                        .prismediaPanel()
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("administration.files.root.\(root.id.uuidString)")
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(PrismediaSpacing.large)
                }
                .prismediaScreenBackground()
                .navigationTitle("Files")
                #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Refresh Libraries", systemImage: "arrow.clockwise") { Task { await load() } }
                                .disabled(workspace.roots.isLoading)
                            #if os(iOS)
                                Button("Open Web Manager", systemImage: "safari") { workspace.showsWebManager = true }
                            #endif
                        } label: {
                            Label("Library Actions", systemImage: "ellipsis")
                        }
                    }
                }
                .navigationDestination(for: AdministrativeFileLocation.self) { location in
                    AdministrativeFileBrowserView(location: location, service: service)
                }
                .refreshable { await PrismediaRefreshAction.perform { await load() } }
            }
            .task(id: ObjectIdentifier(workspace)) {
                workspace.service = service
                await load()
            }
            .accessibilityIdentifier("administration.files")
        }

        @ViewBuilder private var emptyState: some View {
            if workspace.roots.isLoading {
                PrismediaLoadingView("Loading libraries…")
            } else if !workspace.rootQuery.isEmpty {
                ContentUnavailableView.search(text: workspace.rootQuery)
            } else {
                ContentUnavailableView(
                    "No Libraries", systemImage: "externaldrive",
                    description: Text("Add a library in Settings."))
            }
        }

        private func load() async {
            let request = workspace.roots.begin()
            do {
                let loaded = try await service.roots()
                workspace.roots.succeed(loaded, request: request, isCancelled: Task.isCancelled)
                if let current = workspace.path.first, !Task.isCancelled, workspace.roots.isReady,
                    !workspace.roots.items.contains(where: { $0.id == current.rootID }) {
                    workspace.path.removeAll()
                }
            } catch {
                workspace.roots.fail(error, request: request, isCancelled: Task.isCancelled)
            }
        }
    }

    #if DEBUG
        #Preview("Files") {
            AdministrativeFilesView(service: Step4AdministrationPreviewService())
                .environment(AdministrativeFileWorkspace())
        }
        #Preview("Files · Accessibility") {
            AdministrativeFilesView(service: Step4AdministrationPreviewService())
                .environment(AdministrativeFileWorkspace())
                .environment(\.dynamicTypeSize, .accessibility3)
        }
    #endif
#endif
