import SwiftUI

#if os(iOS) || os(macOS)
    struct RequestWorkspaceView: View {
        @Environment(RequestWorkspaceSession.self) private var workspace

        let administrationService: any AdministrationServicing
        let activityService: any RequestActivityServicing
        let detailDependencies: EntityDetailDependencies
        let navigationPath: Binding<[EntityLink]>
        let hidesNsfw: Bool
        let showsAdministrativeTools: Bool
        let resolveAssetURL: (String) -> URL?

        var body: some View {
            @Bindable var state = workspace
            NavigationStack(path: navigationPath) {
                VStack(spacing: 0) {
                    if showsAdministrativeTools {
                        RequestWorkspaceSectionBar(selection: $state.section)
                        Divider()
                    }
                    sectionContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .prismediaScreenBackground()
                .navigationTitle("Requests")
                #if os(iOS)
                    .navigationBarTitleDisplayMode(.inline)
                #endif
                .prismediaEntityDestinations(dependencies: detailDependencies)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        #if os(iOS)
                            Menu {
                                if showsAdministrativeTools {
                                    Button("Acquisition Settings", systemImage: "gearshape") {
                                        workspace.showsSettings = true
                                    }
                                    Button("Downloads in Web Manager", systemImage: "arrow.down.circle") {
                                        workspace.webPath = "/downloads?nativeContent"
                                    }
                                }
                                Button("Requests in Web Manager", systemImage: "safari") {
                                    workspace.webPath = "/request?nativeContent"
                                }
                            } label: {
                                Label("Request Options", systemImage: "ellipsis")
                            }
                        #else
                            if showsAdministrativeTools {
                                PrismediaToolbarActionButton("Acquisition Settings", systemImage: "gearshape") {
                                    workspace.showsSettings = true
                                }
                            }
                        #endif
                    }
                }
            }
            .accessibilityIdentifier("request.workspace")
        }

        @ViewBuilder
        private var sectionContent: some View {
            @Bindable var state = workspace
            switch (showsAdministrativeTools, workspace.section) {
            case (false, _), (true, .discover):
                RequestFeatureView(
                    service: administrationService,
                    kind: $state.kind,
                    hidesNsfw: hidesNsfw,
                    onNavigateToEntity: { intent in
                        openEntity(intent.entityID, intent.entityKind)
                    }
                )
            case (true, .activity(let activitySection)):
                RequestActivitySurface(
                    section: activitySection,
                    service: activityService,
                    resolveAssetURL: resolveAssetURL,
                    onOpenEntity: openEntity,
                    onEnterReleaseDate: openReleaseDateEditor
                )
                .id(activitySection)
            }
        }

        private func openEntity(_ entityID: UUID, _ kind: EntityKind) {
            navigationPath.wrappedValue.append(EntityLink(entityID: entityID, kind: kind))
        }

        private func openReleaseDateEditor(_ entityID: UUID, _ kind: EntityKind) {
            navigationPath.wrappedValue.append(
                EntityLink(entityID: entityID, kind: kind, intent: .editReleaseDate)
            )
        }

    }

    #if DEBUG
        #Preview("Request Workspace") {
            RequestWorkspaceView(
                administrationService: AdministrativePreviewService(),
                activityService: PreviewRequestActivityService(scenario: .content),
                detailDependencies: EntityDetailDependencies(
                    detailLoader: PreviewEntityDetailLoader(detail: EntityDetailPreviewFixture.detail),
                    mutator: nil,
                    collectionItemsLoader: nil,
                    readerService: nil,
                    videoPlaybackService: VideoPlaybackPreviewService(),
                    onEntityMutated: {}
                ),
                navigationPath: .constant([]),
                hidesNsfw: true,
                showsAdministrativeTools: true,
                resolveAssetURL: { URL(string: $0) }
            )
            .environment(RequestWorkspaceSession())
        }
    #endif
#endif
