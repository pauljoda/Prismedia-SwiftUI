#if os(iOS)
    import SwiftUI

    extension AdministrativeHealthStatus {
        var symbol: String {
            switch self {
            case .ready: "checkmark.circle.fill"
            case .checking: "ellipsis.circle"
            case .unavailable: "questionmark.circle"
            case .stale: "clock"
            case .attention: "exclamationmark.triangle"
            }
        }

        var color: Color {
            switch self {
            case .ready: PrismediaColor.success
            case .checking, .stale: PrismediaColor.textSecondary
            case .unavailable, .attention: PrismediaColor.warning
            }
        }
    }
#endif
