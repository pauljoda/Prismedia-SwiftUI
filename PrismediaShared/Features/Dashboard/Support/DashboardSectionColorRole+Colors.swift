import SwiftUI

extension DashboardSectionColorRole {
    var colors: [Color] {
        switch self {
        case .continueWatching:
            [PrismediaPaper.neutral.bright, PrismediaPaper.neutral.mid]
        case .recent:
            [PrismediaPaper.neutral.bright, PrismediaPaper.neutral.mid]
        case .entity(let kind):
            [PrismediaPaper.paper(for: kind).bright, PrismediaPaper.paper(for: kind).mid]
        }
    }
}
