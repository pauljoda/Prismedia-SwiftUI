import Foundation

enum AdministrativeJobFilter: String, CaseIterable {
    case all = "All", active = "Running", queued = "Queued", failed = "Failed", history = "Finished"

    func matches(_ job: AdministrativeJobRun) -> Bool {
        switch self {
        case .all: true
        case .active: AdministrativeJobListResponse.activeStatuses.contains(job.status.lowercased())
        case .queued: AdministrativeJobListResponse.queuedStatuses.contains(job.status.lowercased())
        case .failed: AdministrativeJobListResponse.failedStatuses.contains(job.status.lowercased())
        case .history: !job.isCancellable && !Self.failed.matches(job)
        }
    }
}
