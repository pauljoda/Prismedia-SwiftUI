import Foundation

@MainActor
final class AdministrativeHealthReport {
    let api = AdministrativeHealthReading<HealthResponse>()
    let worker = AdministrativeHealthReading<AdministrativeWorkerHealth>()
    let backups = AdministrativeHealthReading<AdministrativeDatabaseBackupList>()
    let restore = AdministrativeHealthReading<AdministrativeDatabaseRestoreStatus>()

    var loading: Bool { api.loading || worker.loading || backups.loading || restore.loading }

    func refresh(using service: any AdministrativeHealthChecking) async {
        async let state: () = refreshPrerequisites(using: service)
        async let heartbeat: () = worker.fetch { try await service.administrativeWorkerHealth() }
        async let storage: () = backups.fetch { try await service.listAdministrativeDatabaseBackups() }
        _ = await (state, heartbeat, storage)
    }

    func refreshPrerequisites(using service: any AdministrativeHealthChecking) async {
        async let server: () = api.fetch { try await service.health() }
        async let database: () = restore.fetch { try await service.administrativeDatabaseRestoreStatus() }
        _ = await (server, database)
    }

    func apiStatus(at now: Date) -> AdministrativeHealthStatus {
        api.status(at: now) { $0.status.lowercased() == "ok" }
    }

    func workerStatus(at now: Date) -> AdministrativeHealthStatus {
        worker.status(at: now) { $0.status.lowercased() == "online" }
    }

    func restoreStatus(at now: Date) -> AdministrativeHealthStatus {
        restore.status(at: now) { !$0.restoreFailed && !$0.restorePending }
    }

    func backupStatus(at now: Date) -> AdministrativeHealthStatus {
        backups.status(at: now) { result in
            guard let latest = result.backups.max(by: { $0.createdAt < $1.createdAt }) else { return false }
            return latest.status != PrismediaContractCodes.DatabaseBackupStatus.failed
        }
    }

    func statuses(at now: Date) -> [AdministrativeHealthStatus] {
        [apiStatus(at: now), workerStatus(at: now), restoreStatus(at: now), backupStatus(at: now)]
    }

    func canQueue(at now: Date) -> Bool {
        apiStatus(at: now) == .ready && restoreStatus(at: now) == .ready
    }

    /// Only normalized build numbers, fixed status labels and counts leave the device.
    func supportSummary(at now: Date) -> String {
        let version = api.value?.serverVersion?.description ?? "Unknown"
        return [
            "Prismedia diagnostics", "Version · \(version)",
            "API · \(apiStatus(at: now).rawValue)",
            "Worker · \(workerStatus(at: now).rawValue)",
            "Restore · \(restoreStatus(at: now).rawValue)",
            "Backups · \(backupStatus(at: now).rawValue)",
            "Backup records · \(backups.value.map { String($0.backups.count) } ?? "Unknown")",
        ].joined(separator: "\n")
    }
}
