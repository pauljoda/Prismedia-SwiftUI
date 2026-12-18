import Foundation

enum AdministrativeUserFilter: String, CaseIterable {
    case all = "All users"
    case administrators = "Administrators"
    case members = "Members"
    case disabled = "Disabled"
    case unassigned = "No libraries"
    case requests = "Can request content"
    case createLibraries = "Can create libraries"

    func includes(_ user: UserAccount) -> Bool {
        switch self {
        case .all: true
        case .administrators: user.isAdmin
        case .members: !user.isAdmin
        case .disabled: !user.enabled
        case .unassigned: !user.isAdmin && user.libraryRootIDs?.isEmpty == true
        case .requests: user.enabled && (user.isAdmin || user.canRequestContent)
        case .createLibraries: user.enabled && (user.isAdmin || user.canCreateLibraries)
        }
    }
}
