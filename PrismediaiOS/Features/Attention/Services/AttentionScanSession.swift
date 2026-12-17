#if os(iOS)
    import Foundation
    import Observation

    /// Keep pending requests across display changes. A successful submission
    /// stays locked until a fresh report is available for that library.
    @MainActor @Observable
    final class AttentionScanSession {
        private(set) var statuses: [UUID: AttentionScanStatus] = [:]

        var isRequesting: Bool { statuses.values.contains(.requesting) }

        func clearFinished() {
            statuses = statuses.filter { $0.value == .requesting }
        }

        func retry(_ issue: AttentionStorageIssue, using service: any AttentionServicing) async {
            guard issue.canRetry, statuses[issue.id] == nil || statuses[issue.id] == .failed else { return }
            statuses[issue.id] = .requesting
            do {
                let queued = try await service.retryStorageScan(rootID: issue.id)
                statuses[issue.id] = queued > 0 ? .queued : .noNewScan
            } catch {
                statuses[issue.id] = .failed
            }
        }
    }
#endif
