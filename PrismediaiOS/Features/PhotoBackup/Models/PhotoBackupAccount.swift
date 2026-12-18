import Foundation

/// The signed-in user a backup belongs to. Another user or server on the same device has its own backup.
struct PhotoBackupAccount: Equatable, Sendable {
    let serverURL: URL
    let userID: UUID

    init(serverURL: URL, userID: UUID) {
        self.serverURL = serverURL
        self.userID = userID
    }

    /// Backup uses the same library-creation permission as the server upload routes.
    init?(session: AuthSession) {
        guard session.user.enabled, session.user.isAdmin || session.user.canCreateLibraries else { return nil }
        self.init(serverURL: session.serverURL, userID: session.user.id)
    }

    var storageKey: String { "\(serverURL.absoluteString)|\(userID.uuidString.lowercased())" }
}
