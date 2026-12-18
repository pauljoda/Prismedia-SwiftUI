#if os(iOS)
    enum AdministrativeSettingsPage: Identifiable {
        case grids, libraries, users, backups, diagnostics, web
        case settings(String, query: String)

        var id: String {
            switch self {
            case .grids: "app-settings"
            case .libraries: "libraries"
            case .users: "users"
            case .backups: "database-backups"
            case .diagnostics: "diagnostics"
            case .web: "web"
            case .settings(let id, _): "settings.\(id)"
            }
        }
    }
#endif
