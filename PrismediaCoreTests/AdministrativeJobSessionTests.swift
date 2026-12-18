import XCTest

@testable import PrismediaCore

final class AdministrativeJobSessionTests: XCTestCase {
    @MainActor
    func testRefreshFailureRetainsActivityWithoutBecomingAnActionError() async {
        let service = AdministrativeJobServiceStub()
        await service.configure(response: snapshot(3))
        let session = AdministrativeJobSession(service: service)
        await session.refresh()
        await service.configure(readError: URLError(.notConnectedToInternet))
        await session.refresh()
        XCTAssertTrue(session.hasLoaded)
        XCTAssertEqual(session.snapshot.counts.first?.count, 3)
        XCTAssertNotNil(session.refreshError)
        XCTAssertNil(session.actionError)
        await service.configure(response: snapshot(4))
        await session.refresh()
        XCTAssertNil(session.refreshError)
        XCTAssertEqual(session.snapshot.counts.first?.count, 4)
    }

    @MainActor
    func testSuccessfulCommandIsNotReportedAsFailedWhenFollowupReadFails() async {
        let service = AdministrativeJobServiceStub()
        await service.configure(readError: URLError(.timedOut))
        let session = AdministrativeJobSession(service: service)
        await session.perform(.run(type: "scan-library"))
        XCTAssertNotNil(session.notice)
        XCTAssertNil(session.actionError)
        XCTAssertNotNil(session.refreshError)
        XCTAssertFalse(session.isMutating)
    }

    @MainActor
    func testOldPollCannotReplacePostCommandActivity() async {
        let service = AdministrativeJobServiceStub()
        let session = AdministrativeJobSession(service: service)
        await service.holdNextRead()
        let poll = Task { await session.refresh() }
        while !(await service.isReadHeld()) { await Task.yield() }
        await service.configure(response: snapshot(2))
        await session.perform(.clearFailures(type: nil))
        await service.finishHeldRead(snapshot(10))
        await poll.value
        XCTAssertEqual(session.snapshot.counts.first?.count, 2)
        XCTAssertFalse(session.isRefreshing)
    }

    @MainActor
    func testCommandIsNotResubmittedWhileItsRefreshIsPending() async {
        let service = AdministrativeJobServiceStub()
        let session = AdministrativeJobSession(service: service)
        await service.holdNextRead()
        let command = Task { await session.perform(.stop(type: nil)) }
        while !(await service.isReadHeld()) { await Task.yield() }
        await session.perform(.stop(type: nil))
        await service.finishHeldRead(snapshot(0))
        await command.value
        let count = await service.mutationCount
        XCTAssertEqual(count, 1)
    }

    @MainActor
    func testMutationRetryClearsPriorErrorAndReadCancellationStaysSilent() async {
        let service = AdministrativeJobServiceStub()
        let session = AdministrativeJobSession(service: service)
        await service.configure(mutationError: URLError(.timedOut))
        await session.perform(.cancel(id: UUID()))
        XCTAssertNotNil(session.actionError)
        XCTAssertNil(session.notice)
        await service.configure(readError: URLError(.cancelled))
        await session.perform(.cancel(id: UUID()))
        XCTAssertNil(session.actionError)
        XCTAssertNil(session.refreshError)
        XCTAssertNotNil(session.notice)
        XCTAssertFalse(session.isRefreshing)
    }

    func testAlertsRequireAnObservedTransitionAndIgnoreRoutineWork() {
        typealias Job = PrismediaContractCodes.JobType
        typealias Status = PrismediaContractCodes.JobRunStatus
        let scan = UUID()
        let preview = UUID()
        let failed = UUID()
        let cancelled = UUID()
        var alerts = AdministrativeJobAlerts()
        alerts.observe([
            job(UUID(), Job.databaseBackup, Status.completed),
            job(scan, Job.scanAudio, Status.running),
            job(preview, Job.generatePreview, Status.queued),
            job(failed, Job.probeVideo, Status.running),
            job(cancelled, Job.scanBook, Status.queued),
        ], baseline: true)
        XCTAssertTrue(alerts.items.isEmpty)
        let next = [
            job(UUID(), Job.databaseBackup, Status.failed),
            job(scan, Job.scanAudio, Status.completed),
            job(preview, Job.generatePreview, Status.completed),
            job(failed, Job.probeVideo, Status.failed),
            job(cancelled, Job.scanBook, Status.cancelled),
        ]
        alerts.observe(next)
        XCTAssertEqual(alerts.unread, [scan, failed])
        alerts.markRead()
        alerts.observe(next)
        XCTAssertEqual(alerts.items.map(\.id), [scan, failed])
        XCTAssertTrue(alerts.unread.isEmpty)
        alerts.clear()
        alerts.observe([job(preview, Job.generatePreview, Status.running)])
        alerts.observe([job(preview, Job.generatePreview, Status.failed)], baseline: true)
        XCTAssertTrue(alerts.items.isEmpty)
    }

    func testActivitySearchAndRecoveryDoNotBroadenTargetedJobs() {
        typealias Job = PrismediaContractCodes.JobType
        typealias Status = PrismediaContractCodes.JobRunStatus
        let failure = job(UUID(), Job.scanLibrary, Status.failed)
        XCTAssertTrue(failure.canRunAgain)
        XCTAssertTrue(failure.matches("  SCAN library "))
        XCTAssertTrue(AdministrativeJobFilter.failed.matches(failure))
        XCTAssertFalse(AdministrativeJobFilter.history.matches(failure))
        let targeted = job(UUID(), Job.scanLibrary, Status.failed, label: "Summer Photos")
        XCTAssertTrue(targeted.matches("summer"))
        XCTAssertTrue(targeted.matches("photos scan summer"))
        XCTAssertFalse(targeted.matches("photos winter"))
        XCTAssertTrue(job(UUID(), Job.scanComic, Status.failed).canRunAgain)
        XCTAssertFalse(targeted.canRunAgain)
        XCTAssertEqual(targeted.hidingMaintenanceDetails, targeted)
        for kind in [Job.libraryMaintenance, Job.recycleBinCleanup] {
            let maintenance = job(UUID(), kind, Status.failed, label: "Private title")
            XCTAssertFalse(maintenance.hidingMaintenanceDetails.matches("private"))
        }
        XCTAssertFalse(job(UUID(), Job.acquisitionImport, Status.failed).canRunAgain)
        XCTAssertFalse(job(UUID(), Job.scanLibrary, Status.running).canRunAgain)
    }

    private func job(_ id: UUID, _ type: String, _ status: String, label: String? = nil) -> AdministrativeJobRun {
        .init(id: id, type: type, status: status, progress: 0, message: nil, targetKind: nil,
              targetID: nil, targetLabel: label, createdAt: .now, startedAt: nil, finishedAt: nil)
    }

    private func snapshot(_ failures: Int) -> AdministrativeJobListResponse {
        .init(items: [], counts: [.init(type: "scan-library", status: "failed", count: failures)])
    }
}
