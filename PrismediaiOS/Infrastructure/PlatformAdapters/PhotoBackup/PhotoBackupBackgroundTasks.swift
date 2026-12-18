#if os(iOS)
    import BackgroundTasks
    import UIKit

    /// Connects photo backup to the system's background time: a visible task for a backup the person
    /// starts, an overnight task while charging, and a short grace period for everything else.
    @MainActor
    final class PhotoBackupBackgroundTasks: PhotoBackupBackgroundExecuting {
        private static let continuedIdentifier = "com.pauljoda.Prismedia.photo-backup.run"
        private static let scheduledIdentifier = "com.pauljoda.Prismedia.photo-backup.sync"
        /// Keeps a finished overnight run from being repeated while the phone is still charging.
        private static let scheduledInterval: TimeInterval = 60 * 60
        private static let progressUnits: Int64 = 1_000

        private let session: PhotoBackupSession
        private var continuedTask: BGContinuedProcessingTask?
        private var gracePeriod = UIBackgroundTaskIdentifier.invalid

        init(session: PhotoBackupSession) {
            self.session = session
            session.background = self
        }

        /// Registers the launch handlers. Must be called before the app finishes launching.
        func register() {
            BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.continuedIdentifier, using: .main) { task in
                nonisolated(unsafe) let task = task
                MainActor.assumeIsolated {
                    guard let task = task as? BGContinuedProcessingTask else { return }
                    self.follow(task)
                }
            }
            BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.scheduledIdentifier, using: .main) { task in
                nonisolated(unsafe) let task = task
                MainActor.assumeIsolated { self.runScheduled(task) }
            }
        }

        func continueCurrentRun() {
            guard continuedTask == nil else { return }
            let request = BGContinuedProcessingTaskRequest(
                identifier: Self.continuedIdentifier,
                title: String(localized: "Photo Backup"),
                subtitle: session.configuration?.destination.folder.name ?? ""
            )
            request.strategy = .fail
            // When the system has no room, the run still continues while the app is open.
            submit(request)
        }

        func scheduleNextRun() {
            guard session.configuration != nil else { return }
            let request = BGProcessingTaskRequest(identifier: Self.scheduledIdentifier)
            request.requiresNetworkConnectivity = true
            request.requiresExternalPower = true
            request.earliestBeginDate = Date(timeIntervalSinceNow: Self.scheduledInterval)
            submit(request)
        }

        func cancelScheduledRuns() {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.scheduledIdentifier)
        }

        /// Gives a running backup time to finish its current photo after the app leaves the screen.
        func appDidEnterBackground() {
            scheduleNextRun()
            guard session.isRunning, continuedTask == nil, gracePeriod == .invalid else { return }
            gracePeriod = UIApplication.shared.beginBackgroundTask(withName: Self.continuedIdentifier) {
                MainActor.assumeIsolated {
                    self.session.stop()
                    self.endGracePeriod()
                }
            }
            Task {
                _ = await session.waitUntilFinished()
                endGracePeriod()
            }
        }

        func appDidBecomeActive() {
            endGracePeriod()
        }

        private func endGracePeriod() {
            guard gracePeriod != .invalid else { return }
            UIApplication.shared.endBackgroundTask(gracePeriod)
            gracePeriod = .invalid
        }

        private func follow(_ task: BGContinuedProcessingTask) {
            continuedTask = task
            task.progress.totalUnitCount = Self.progressUnits
            // The system also ends the task when the person stops it from the Dynamic Island.
            task.expirationHandler = {
                Task { @MainActor in self.session.stop() }
            }
            Task {
                while session.isRunning {
                    let progress = session.progress
                    task.progress.completedUnitCount = Int64(
                        (progress?.fractionCompleted ?? 0) * Double(Self.progressUnits))
                    if let progress {
                        task.updateTitle(
                            task.title,
                            subtitle: String(localized: "\(progress.backedUp) of \(progress.total)"))
                    }
                    try? await Task.sleep(for: .seconds(1))
                }
                task.setTaskCompleted(success: await session.waitUntilFinished())
                continuedTask = nil
            }
        }

        private func runScheduled(_ task: BGTask) {
            scheduleNextRun()
            task.expirationHandler = {
                Task { @MainActor in self.session.stop() }
            }
            Task {
                await connectStoredSession()
                session.start()
                task.setTaskCompleted(success: await session.waitUntilFinished())
            }
        }

        /// The system launches the app for a scheduled run without opening its interface, so nothing else
        /// restores the sign-in.
        private func connectStoredSession() async {
            guard session.service == nil, let stored = try? await KeychainSessionStore().load() else { return }
            let client = PrismediaAPIClient(serverURL: stored.serverURL).authenticated(with: stored.accessToken)
            guard let user = try? await client.currentUser(), user.id == stored.user.id,
                  let account = PhotoBackupAccount(session: stored.replacingUser(user)),
                  session.service == nil else { return }
            session.connect(account: account, service: PhotoBackupService(client: client))
            scheduleNextRun()
        }

        private func submit(_ request: BGTaskRequest) {
            if #available(iOS 27.0, *) {
                nonisolated(unsafe) let request = request
                Task.detached { try? await BGTaskScheduler.shared.submitTaskRequest(request) }
            } else {
                try? BGTaskScheduler.shared.submit(request)
            }
        }
    }
#endif
