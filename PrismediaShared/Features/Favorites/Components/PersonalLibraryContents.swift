import SwiftUI

#if os(iOS) || os(macOS)
    struct PersonalLibraryContents: View {
        @Environment(PrismediaAppRouter.self) private var router
        let discovery: PersonalDiscoveryService
        let gridLoader: any EntityGridLoading
        let dependencies: EntityDetailDependencies
        let actionPolicy: EntityGridActionPolicy
        let revision: Int
        let onManage: (FavoritesSectionDefinition) -> Void
        @State private var refresh = 0
        @State private var showsOnHome = true

        var body: some View {
            @Bindable var router = router
            let selection = router.favoritesSelection
            ScrollView {
                VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                    FavoritesFilters(selection: $router.favoritesSelection)
                        .padding(.horizontal, PrismediaSpacing.large)
                    if selection.section == .discover {
                        FavoritesDiscovery(service: discovery, revision: revision &+ refresh)
                    } else {
                        FavoritesResults(
                            selection: selection, service: EntityGridService(loader: gridLoader),
                            dependencies: dependencies, policy: actionPolicy, revision: revision &+ refresh
                        ) {
                            router.favoritesSelection.clearFilters()
                            router.favoritesSelection.search = ""
                        }
                        .padding(.horizontal, PrismediaSpacing.large)
                    }
                }
                .padding(.vertical, PrismediaSpacing.large)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { refresh &+= 1 }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Toggle(isOn: Binding(get: { showsOnHome }, set: { value in
                            showsOnHome = value
                            discovery.showsOnHome = value
                            dependencies.onEntityMutated()
                        })) {
                            Label("Show Suggestions on Home", systemImage: "house")
                        }
                        Menu("Manage Favorites by Type", systemImage: "checkmark.circle") {
                            ForEach(FavoritesCatalog.sections) { section in
                                Button(section.title, systemImage: section.systemImage) { onManage(section) }
                            }
                        }
                    } label: {
                        Label("Favorites Options", systemImage: "ellipsis").labelStyle(.iconOnly)
                    }
                }
            }
            .onAppear { showsOnHome = discovery.showsOnHome }
        }
    }
#endif
