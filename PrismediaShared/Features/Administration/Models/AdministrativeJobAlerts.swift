import Foundation

/// Session-only activity observed on Jobs. A history fetch, a refresh or a return
/// to the foreground is never evidence of a new completion on its own.
struct AdministrativeJobAlerts {
    private typealias Job = PrismediaContractCodes.JobType
    private static let notable: Set<String> = [
        Job.scanAudio, Job.scanBook, Job.scanComic, Job.scanGallery, Job.scanLibrary, Job.refreshCollection,
        Job.monitoredSearch, Job.acquisitionImport, Job.databaseBackup, Job.bulkIdentify, Job.integrationTransfer,
        Job.acquireSubtitle, Job.acquireSubtitles,
    ]
    private var watching = Set<UUID>()
    private(set) var items: [AdministrativeJobRun] = []
    private(set) var unread = Set<UUID>()

    mutating func observe(_ jobs: [AdministrativeJobRun], baseline: Bool = false) {
        typealias Status = PrismediaContractCodes.JobRunStatus
        if !baseline {
            for job in jobs.reversed() where watching.contains(job.id) {
                guard job.status == Status.failed || (job.status == Status.completed && Self.notable.contains(job.type)),
                      !items.contains(where: { $0.id == job.id }) else { continue }
                items.insert(job, at: 0)
                unread.insert(job.id)
            }
            items = Array(items.prefix(50))
            unread.formIntersection(items.map(\.id))
        }
        watching = Set(jobs.filter(\.isCancellable).map(\.id))
    }

    mutating func markRead() { unread.removeAll() }
    mutating func clear() { items.removeAll(); markRead() }
}
