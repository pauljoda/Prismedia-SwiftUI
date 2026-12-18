import XCTest

@testable import PrismediaCore

final class AdministrativeHealthReportTests: XCTestCase {
    @MainActor
    func testPartialFailuresDoNotBlockSafeQueueingAndStaleChecksDoNotMislead() async {
        let report = AdministrativeHealthReport()
        await report.api.fetch { HealthResponse(status: "ok") }
        await report.worker.fetch {
            AdministrativeWorkerHealth(status: "offline", workerID: nil, lastSeenAt: nil, staleAfterSeconds: 45)
        }
        await report.backups.fetch { throw URLError(.timedOut) }
        await report.restore.fetch {
            AdministrativeDatabaseRestoreStatus(restorePending: false, restoreFailed: false, error: nil)
        }
        XCTAssertEqual(report.statuses(at: .now), [.ready, .attention, .ready, .unavailable])
        XCTAssertTrue(report.canQueue(at: .now))
        XCTAssertFalse(report.canQueue(at: .now.addingTimeInterval(61)))
        let checkedAt = report.api.checkedAt
        await report.api.fetch { throw URLError(.notConnectedToInternet) }
        XCTAssertEqual(report.api.checkedAt, checkedAt)
        XCTAssertEqual(report.apiStatus(at: .now), .stale)
        XCTAssertFalse(report.canQueue(at: .now))
        await report.api.fetch { HealthResponse(status: "ok") }
        XCTAssertTrue(report.canQueue(at: .now))
        for failed in [true, false] {
            await report.restore.fetch {
                AdministrativeDatabaseRestoreStatus(restorePending: !failed, restoreFailed: failed, error: nil)
            }
            XCTAssertFalse(report.canQueue(at: .now))
        }
    }

    @MainActor
    func testHealthReportUsesServerHeartbeatAndExportsOnlySafeValues() async {
        let report = AdministrativeHealthReport()
        await report.api.fetch { HealthResponse(status: "ok", runtime: "private-runtime", version: "4.2.1-private") }
        await report.worker.fetch {
            AdministrativeWorkerHealth(status: "online", workerID: "private-worker", lastSeenAt: .distantPast,
                                       staleAfterSeconds: 45)
        }
        await report.backups.fetch {
            AdministrativeDatabaseBackupList(backups: [], nextAutomaticBackupAt: nil, backupDirectory: "/private",
                                              automaticRetentionDays: 7, restoreConfirmationText: "private-phrase")
        }
        await report.restore.fetch {
            AdministrativeDatabaseRestoreStatus(restorePending: false, restoreFailed: true, error: "private-error")
        }
        XCTAssertEqual(report.workerStatus(at: .now), .ready)
        let summary = report.supportSummary(at: .now)
        XCTAssertFalse(summary.contains("private"))
        XCTAssertTrue(summary.contains("4.2.1"))
        XCTAssertTrue(summary.contains("Needs attention"))
    }
}
