import Foundation

/// Where the photo backup stands, in short.
enum PhotoBackupStatus: Equatable, Sendable {
    case off
    case running
    case attention
    case waiting
    case done

    init(
        isOn: Bool, access: PhotoLibraryAccess, activity: PhotoBackupActivity, progress: PhotoBackupProgress?
    ) {
        self =
            switch activity {
            case _ where !isOn: .off
            case _ where !access.allowsReading: .attention
            case .running: .running
            // Waiting for Wi-Fi ends by itself.
            case .stopped(.waitingForWiFi): .waiting
            case .stopped: .attention
            case .idle: progress.map { $0.remaining == 0 } == true ? .done : .waiting
            }
    }

    @MainActor
    init(_ backup: PhotoBackupSession) {
        self.init(
            isOn: backup.configuration != nil, access: backup.access, activity: backup.activity,
            progress: backup.progress)
    }

    var title: String {
        switch self {
        case .off: String(localized: "Off")
        case .running: String(localized: "Backing Up")
        case .attention: String(localized: "Needs Attention")
        case .waiting: String(localized: "Not Finished")
        case .done: String(localized: "Backed Up")
        }
    }

    var systemImage: String {
        switch self {
        case .off: "iphone.slash"
        case .running: "arrow.up.circle"
        case .attention: "externaldrive.badge.exclamationmark"
        case .waiting: "clock.arrow.circlepath"
        case .done: "externaldrive.badge.checkmark"
        }
    }
}
