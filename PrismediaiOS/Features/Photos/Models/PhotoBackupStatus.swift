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
            case .idle where (progress?.failed ?? 0) > 0: .attention
            case .idle: progress.map { $0.remaining == 0 } == true ? .done : .waiting
            }
    }

    @MainActor
    init(_ backup: PhotoBackupSession) {
        self.init(
            isOn: backup.configuration != nil, access: backup.access, activity: backup.activity,
            progress: backup.progress)
    }

    @MainActor
    func detail(for backup: PhotoBackupSession) -> String {
        switch self {
        case .off:
            return String(localized: "Set up backup for this device")
        case .attention where !backup.access.allowsReading:
            return String(localized: "Photo access required")
        case .attention, .waiting:
            if case .stopped(let reason) = backup.activity { return reason.message }
            guard let progress = backup.progress else { return String(localized: "Checking photos") }
            if progress.failed > 0 {
                return String(localized: "Couldn’t back up \(progress.failed) · \(progress.remaining) remaining")
            }
            return String(localized: "\(progress.remaining) remaining")
        case .running:
            guard let progress = backup.progress, progress.total > 0 else { return title }
            return String(localized: "Backing up · \(progress.backedUp) of \(progress.total)")
        case .done:
            if backup.access == .limited { return String(localized: "Selected photos backed up") }
            return backup.progress?.total == 0 ? String(localized: "On · No items to back up") : title
        }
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
        case .off: "icloud.and.arrow.up"
        case .running: "arrow.up.circle"
        case .attention: "externaldrive.badge.exclamationmark"
        case .waiting: "clock.arrow.circlepath"
        case .done: "externaldrive.badge.checkmark"
        }
    }
}
