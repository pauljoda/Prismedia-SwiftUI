import Foundation

/// Each endpoint can fail independently during startup, maintenance or a server upgrade.
protocol AdministrativeHealthChecking: Sendable {
    func health() async throws -> HealthResponse
    func administrativeWorkerHealth() async throws -> AdministrativeWorkerHealth
    func listAdministrativeDatabaseBackups() async throws -> AdministrativeDatabaseBackupList
    func administrativeDatabaseRestoreStatus() async throws -> AdministrativeDatabaseRestoreStatus
}
