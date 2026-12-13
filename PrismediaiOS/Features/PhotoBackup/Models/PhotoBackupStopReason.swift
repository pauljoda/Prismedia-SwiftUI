import Foundation

/// Why a backup ended before it was finished. Every reason except a missing folder or a signed-out
/// session clears up by itself, and the next run continues where this one stopped.
enum PhotoBackupStopReason: Equatable, Sendable {
    case waitingForWiFi
    case serverUnavailable
    case folderMissing
    case signedOut
    case notPermitted
    case serverMessage(String)

    init(_ error: any Error) {
        if let error = error as? URLError {
            self = error.networkUnavailableReason == .cellular ? .waitingForWiFi : .serverUnavailable
            return
        }
        guard case .httpStatus(let status, let problem) = error as? PrismediaAPIError else {
            self = .serverUnavailable
            return
        }
        switch status {
        case 401: self = .signedOut
        case 403: self = .notPermitted
        case 404: self = .folderMissing
        case 502...504: self = .serverUnavailable
        default: self = .serverMessage(problem?.message ?? error.localizedDescription)
        }
    }

    var message: String {
        switch self {
        case .waitingForWiFi: String(localized: "Waiting for Wi-Fi")
        case .serverUnavailable: String(localized: "Can't reach the server")
        case .folderMissing: String(localized: "The backup folder is missing on the server")
        case .signedOut: String(localized: "Sign in again to continue")
        case .notPermitted: String(localized: "Your account can't back up photos")
        case .serverMessage(let message): message
        }
    }
}
