import Foundation

/// Home visibility belongs to this server and account on the current device.
@MainActor
struct PersonalDiscoveryService {
    let loader: any PersonalDiscoveryLoading
    private let defaults: UserDefaults?
    private let key: String

    init(loader: any PersonalDiscoveryLoading, userID: UUID, server: URL, defaults: UserDefaults? = .standard) {
        self.loader = loader
        self.defaults = defaults
        key = "home.discovery.hidden.\(server.absoluteString).\(userID.uuidString)"
    }

    var showsOnHome: Bool {
        get { defaults?.bool(forKey: key) != true }
        nonmutating set { defaults?.set(!newValue, forKey: key) }
    }

    func shelves() async throws -> [PersonalDiscoveryShelf] {
        try await loader.personalDiscovery().shelves.filter { !$0.items.isEmpty }
    }
}
