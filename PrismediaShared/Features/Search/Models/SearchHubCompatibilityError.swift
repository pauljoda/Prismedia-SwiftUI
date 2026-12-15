import Foundation

/// A filter that an older server would silently ignore.
enum SearchHubCompatibilityError: LocalizedError {
    case requiresDiscovery

    var errorDescription: String? {
        "Update Prismedia Server to \(PrismediaServerVersion.searchDiscovery) or later to filter by runtime, people or tags."
    }
}
