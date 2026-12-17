#if os(iOS)
    import Foundation

    enum AttentionScanStatus: Equatable {
        case requesting
        case queued
        case noNewScan
        case failed

        var message: String {
            switch self {
            case .requesting: String(localized: "Requesting a protected scan…")
            case .queued: String(localized: "Scan queued. Refresh after it finishes.")
            case .noNewScan: String(localized: "No new scan queued. Check Jobs for an active scan.")
            case .failed: String(localized: "Couldn’t confirm the scan. Check Jobs before retrying.")
            }
        }
    }
#endif
