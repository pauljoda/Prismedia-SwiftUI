import Foundation
import Observation

/// This device's photo backup for the signed-in account: its choices, progress, and current run.
@Observable
@MainActor
final class PhotoBackupSession {
    private(set) var configuration: PhotoBackupConfiguration?
    private(set) var activity = PhotoBackupActivity.idle
    /// `nil` until the photo library has been counted.
    private(set) var progress: PhotoBackupProgress?
    private(set) var access: PhotoLibraryAccess
    private(set) var service: (any PhotoBackupServicing)?

    @ObservationIgnored weak var background: (any PhotoBackupBackgroundExecuting)?
    private(set) var account: PhotoBackupAccount?
    @ObservationIgnored private var run: Task<Void, Never>?
    @ObservationIgnored private var runID = 0
    private let source: any PhotoBackupSource
    private let configurations: PhotoBackupConfigurationStore
    private let ledger: PhotoBackupLedgerStore

    init(
        source: any PhotoBackupSource,
        configurations: PhotoBackupConfigurationStore,
        ledger: PhotoBackupLedgerStore
    ) {
        self.source = source
        self.configurations = configurations
        self.ledger = ledger
        access = source.access()
    }

    private var dismissedSetup = false
    var showsTimelineCard: Bool { account != nil && (configuration != nil || !dismissedSetup) }

    /// Hides only this account’s setup invitation on this device. Active backups remain visible.
    func dismissSetup() {
        guard let account, configuration == nil else { return }
        configurations.dismissSetup(for: account)
        dismissedSetup = true
    }

    var isRunning: Bool { activity == .running }

    /// Follows the signed-in account. Signing out stops the backup but keeps its choices for next time.
    func connect(account: PhotoBackupAccount?, service: (any PhotoBackupServicing)?) {
        self.service = service
        guard account != self.account else { return }
        stop()
        runID += 1
        self.account = account
        dismissedSetup = account.map(configurations.dismissedSetup(for:)) ?? false
        configuration = account.flatMap(configurations.load(for:))
        activity = .idle
        progress = nil
        if configuration == nil { background?.cancelScheduledRuns() }
    }

    func requestAccess() async -> PhotoLibraryAccess {
        access = await source.requestAccess()
        return access
    }

    /// Turns backup on and starts the first run.
    /// - Parameter isNewFolder: Whether the folder was just created, so nothing in it can be recorded yet.
    func turnOn(_ configuration: PhotoBackupConfiguration, isNewFolder: Bool) async {
        guard let account else { return }
        if isNewFolder { await ledger.reset(for: configuration.destination, account: account) }
        guard account == self.account, !Task.isCancelled else { return }
        self.configuration = configuration
        configurations.save(configuration, for: account)
        startFromUser()
    }

    /// Stops backing up. Photos on the server stay, and so does the record of them, so turning backup
    /// on again for the same folder continues where it ended.
    func turnOff() {
        stop()
        configuration = nil
        progress = nil
        activity = .idle
        if let account { configurations.save(nil, for: account) }
        background?.cancelScheduledRuns()
    }

    func update(_ change: (inout PhotoBackupConfiguration) -> Void) {
        guard let account, var configuration else { return }
        change(&configuration)
        guard configuration != self.configuration else { return }
        self.configuration = configuration
        configurations.save(configuration, for: account)
        stop()
        start()
    }

    /// Starts a run the person asked for, which may continue after they leave the app.
    func startFromUser() {
        start()
        if isRunning { background?.continueCurrentRun() }
    }

    /// Continues a backup that ended early, for example because there was no Wi-Fi.
    func resumeIfStopped() {
        if case .stopped = activity { start() }
    }

    /// Starts a run unless one is going or backup is off.
    func start() {
        access = source.access()
        guard !isRunning, access.allowsReading, let configuration, let runner else { return }
        runID += 1
        let id = runID
        activity = .running
        run = Task { [weak self] in
            do {
                try await runner.run(configuration) { [weak self] progress in
                    await self?.accept(progress, from: id)
                }
                self?.finish(.idle, from: id)
            } catch {
                self?.finish(Task.isCancelled ? .idle : .stopped(PhotoBackupStopReason(error)), from: id)
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        run?.cancel()
        runID += 1
        activity = .idle
        progress?.currentFileFraction = 0
    }

    /// Waits for the current run. Returns whether everything the choices include is backed up.
    func waitUntilFinished() async -> Bool {
        while isRunning, let run { await run.value }
        return activity == .idle && progress?.remaining == 0
    }

    /// Counts the library without sending anything, so the settings show where things stand.
    func refreshProgress() async {
        access = source.access()
        guard !isRunning, access.allowsReading, let configuration, let runner else { return }
        let id = runID
        let counted = await runner.progress(configuration)
        guard id == runID, !isRunning, self.configuration == configuration else { return }
        progress = counted
    }

    private var runner: PhotoBackupRunner? {
        guard let account, let service else { return nil }
        return PhotoBackupRunner(account: account, service: service, source: source, ledger: ledger)
    }

    private func accept(_ progress: PhotoBackupProgress, from id: Int) {
        // Byte updates travel separately from finished files and can arrive after them.
        guard id == runID, isRunning,
            progress.fractionCompleted >= (self.progress?.fractionCompleted ?? 0) || progress.currentFileFraction == 0
        else { return }
        self.progress = progress
    }

    private func finish(_ activity: PhotoBackupActivity, from id: Int) {
        guard id == runID else { return }
        self.activity = activity
        progress?.currentFileFraction = 0
    }
}
