import Foundation
import Observation

#if os(iOS)
    @Observable @MainActor
    final class AdministrativeSettingsWorkspace {
        var query = ""
        var page: AdministrativeSettingsPage?
        var opensJobs = false
        var busy = false
        var needsRefresh = false
        let loading = AdministrativeSettingsLoadSession()
        let health = AdministrativeHealthReport()

        var sections: [AdministrativeSettingsSection] {
            guard let catalog = loading.catalog.items.first else { return [] }
            return AdministrativeSettingsSectionCatalog.sections(for: catalog)
        }

        func refresh(service: any AdministrationServicing, client: any AdministrativeHealthChecking) async {
            async let settings: () = loading.load(service: service)
            async let status: () = health.refresh(using: client)
            _ = await (settings, status)
        }
    }
#endif
