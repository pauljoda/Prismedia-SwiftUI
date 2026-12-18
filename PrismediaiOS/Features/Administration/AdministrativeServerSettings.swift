import SwiftUI

#if os(iOS)
    struct AdministrativeServerSettings: View {
        @Environment(AdministrativeSettingsWorkspace.self) private var workspace
        @Environment(\.prismediaPageIsActive) private var active
        @Environment(\.scenePhase) private var phase
        @ScaledMetric(relativeTo: .body) private var tileWidth: CGFloat = 266
        let isAdministrator: Bool
        let service: any AdministrationServicing
        let checks: any AdministrativeHealthChecking

        private var term: String { workspace.query.trimmingCharacters(in: .whitespacesAndNewlines) }
        private var loading: AdministrativeSettingsLoadSession { workspace.loading }
        private var columns: [GridItem] { [GridItem(.adaptive(minimum: tileWidth), spacing: PrismediaSpacing.medium)] }
        private var sections: [AdministrativeSettingsSection] {
            workspace.sections.filter { $0.matchesTitle(term) || !$0.matchingGroups(term).isEmpty }
        }

        var body: some View {
            @Bindable var state = workspace
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                        PrismediaFilterField(label: "Find settings", prompt: "Find settings and tools", text: $state.query)
                        if isAdministrator && matches("Server Health Diagnostics API Worker Backup Restore Maintenance Jobs Fingerprints Previews") {
                            AdministrativeHealthOverview(report: workspace.health) { state.page = .diagnostics }
                        }
                        if hasShortcuts {
                            Text("Library & Access").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                            shortcuts
                        }
                        if isAdministrator {
                            AdministrativeSettingsLoadFeedback(session: loading, service: service)
                            if !sections.isEmpty {
                                Text("Server Settings").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                                serverSections
                            }
                        }
                        if !term.isEmpty && !hasShortcuts && (!isAdministrator || (sections.isEmpty
                            && !matches("Server Health Diagnostics API Worker Backup Restore Maintenance Jobs Fingerprints Previews")
                            && !loading.catalog.isLoading)) {
                            ContentUnavailableView.search(text: term)
                        }
                    }
                    .padding(PrismediaSpacing.large)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .prismediaScreenBackground()
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Menu("Settings Actions", systemImage: "ellipsis") {
                            if isAdministrator {
                                Button("Refresh Settings", systemImage: "arrow.clockwise") { Task { await refresh() } }
                                    .disabled(loading.isLoading || workspace.health.loading)
                                Button("Server Health", systemImage: "waveform.path.ecg") { state.page = .diagnostics }
                            }
                            Button("Open Web Manager", systemImage: "safari") {
                                workspace.needsRefresh = true
                                state.page = .web
                            }
                        }
                        .prismediaToolbarActionLabelStyle()
                    }
                }
                .refreshable { await refresh() }
            }
            .task(id: "\(ObjectIdentifier(workspace))-\(phase)-\(active)") {
                guard active, phase == .active, workspace.page == nil else { return }
                await refresh()
            }
            .accessibilityIdentifier("administration.settings")
        }

        private func refresh() async {
            guard isAdministrator, !workspace.busy else { return }
            await workspace.refresh(service: service, client: checks)
        }

        private func matches(_ label: String) -> Bool { term.isEmpty || label.localizedStandardContains(term) }

        private var hasShortcuts: Bool {
            matches("Watched Libraries Folders Storage Scan Rules") || matches("Entity Grids App Settings Display")
                || (isAdministrator && (matches("Users Permissions Accounts") || matches("Database Backups Restore")))
        }

        private var shortcuts: some View {
            LazyVGrid(columns: columns, alignment: .leading, spacing: PrismediaSpacing.medium) {
                if matches("Watched Libraries Folders Storage Scan Rules") {
                    tile("Watched Libraries", "Folders and scan rules", "folder", .libraries)
                }
                if isAdministrator && matches("Users Permissions Accounts") {
                    tile("Users", "Accounts and permissions", "person.2", .users)
                }
                if isAdministrator && matches("Database Backups Restore") {
                    tile("Database Backups", "Schedule and restore", "archivebox", .backups)
                }
                if matches("Entity Grids App Settings Display") {
                    tile("Entity Grids", "Display on this device", "rectangle.grid.2x2", .grids)
                }
            }
        }

        private func tile(_ title: String, _ detail: String, _ symbol: String, _ page: AdministrativeSettingsPage) -> some View {
            AdministrativeSettingsTile(title: title, description: detail, symbol: symbol, accent: PrismediaColor.textSecondary) {
                if case .backups = page { workspace.needsRefresh = true }
                workspace.page = page
            }
            .accessibilityIdentifier("administration.settings.section.\(page.id)")
        }

        private var serverSections: some View {
            LazyVGrid(columns: columns, alignment: .leading, spacing: PrismediaSpacing.medium) {
                ForEach(sections) { section in
                    let matches = term.isEmpty ? [] : section.matchingGroups(term).flatMap(\.settings)
                    let query = matches.isEmpty ? "" : term
                    let detail = matches.prefix(2).map(\.label).joined(separator: " · ")
                    let index = workspace.sections.firstIndex { $0.id == section.id } ?? 0
                    AdministrativeSettingsTile(
                        title: section.title, description: query.isEmpty ? section.description : detail,
                        symbol: section.systemImageName, accent: PrismediaColor.materialSpectrumColor(at: index)
                    ) {
                        workspace.page = .settings(section.id, query: query)
                    }
                    .accessibilityIdentifier("administration.settings.section.\(section.id)")
                }
            }
        }
    }
#endif
