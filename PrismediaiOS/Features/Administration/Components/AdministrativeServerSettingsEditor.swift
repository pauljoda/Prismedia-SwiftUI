import SwiftUI

#if os(iOS)
    struct AdministrativeServerSettingsEditor: View {
        @State private var feedback: String?
        let workspace: AdministrativeSettingsWorkspace
        let sectionID: String
        let initialQuery: String
        let service: any AdministrationServicing
        let hidesNsfw: Bool

        private var loading: AdministrativeSettingsLoadSession { workspace.loading }
        private var section: AdministrativeSettingsSection? { workspace.sections.first { $0.id == sectionID } }

        var body: some View {
            Group {
                if let section {
                    AdministrativeSettingsDetailView(
                        section: section, initialQuery: initialQuery,
                        cacheStatus: loading.cache.items.first, plugins: loading.plugins.items,
                        canEditSettings: loading.catalog.isReady && !workspace.busy,
                        isRefreshingSettings: loading.catalog.isLoading, isSavingSetting: workspace.busy,
                        arePluginsAvailable: loading.plugins.isReady, isCacheReady: loading.cache.isReady,
                        hidesNsfw: hidesNsfw, blocklistService: service, profileService: service,
                        onSave: save, onClearCache: clearCache, onCreateBackup: createBackup)
                } else {
                    ContentUnavailableView("Settings Unavailable", systemImage: "gearshape")
                }
            }
            .alert("Settings", isPresented: Binding(
                get: { feedback != nil }, set: { if !$0 { feedback = nil } })
            ) { Button("OK", role: .cancel) {} } message: { Text(feedback ?? "") }
        }

        private func save(_ setting: AdministrativeSetting, _ value: AdministrativeJSONValue) async
            -> AdministrativeSettingsSection? {
            guard loading.catalog.isReady, !workspace.busy else { return nil }
            workspace.busy = true
            defer { workspace.busy = false }
            do {
                let updated = try await service.updateSetting(key: setting.key, value: value)
                loading.accept(updated)
                let confirmed = section
                await loading.loadCatalog(service: service)
                return section ?? confirmed
            } catch {
                feedback = error.localizedDescription
                return nil
            }
        }

        private func clearCache() async -> AdministrativeTranscodeCacheStatus? {
            guard !workspace.busy, loading.cache.isReady else { return nil }
            workspace.busy = true
            defer { workspace.busy = false }
            do {
                let status = try await service.clearTranscodeCache()
                loading.accept(status)
                feedback = "Transcode cache cleared."
                return status
            } catch { feedback = error.localizedDescription; return nil }
        }

        private func createBackup() async -> Bool {
            guard !workspace.busy else { return false }
            workspace.busy = true
            defer { workspace.busy = false }
            do {
                _ = try await service.createDatabaseBackup()
                workspace.needsRefresh = true
                feedback = "Database backup created."
                return true
            } catch { feedback = error.localizedDescription; return false }
        }
    }
#endif
