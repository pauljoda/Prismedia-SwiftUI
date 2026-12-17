import Foundation

public struct AdministrativeFileUploadProgress: Hashable, Sendable {
    public let completed: Int
    public let total: Int
    public let currentPath: String?
    public var currentFraction: Double = 0

    public var fraction: Double {
        guard total > 0 else { return 0 }
        return (Double(completed) + min(1, max(0, currentFraction))) / Double(total)
    }
}
