import Foundation

/// The signed-in user a backup belongs to. Another user or server on the same device has its own backup.
struct PhotoBackupAccount: Equatable, Sendable {
    let serverURL: URL
    let userID: UUID

    init(serverURL: URL, userID: UUID) {
        self.serverURL = serverURL
        self.userID = userID
    }

    init(session: AuthSession) {
        self.init(serverURL: session.serverURL, userID: session.user.id)
    }

    var storageKey: String { "\(serverURL.absoluteString)|\(userID.uuidString.lowercased())" }
}
