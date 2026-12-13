import Foundation

/// Whether this device gets a folder of its own or joins one that is already there.
enum PhotoBackupFolderChoice: CaseIterable, Identifiable, Sendable {
    case new
    case existing

    var id: Self { self }

    var title: String {
        switch self {
        case .new: String(localized: "New Folder")
        case .existing: String(localized: "Existing Folder")
        }
    }
}
