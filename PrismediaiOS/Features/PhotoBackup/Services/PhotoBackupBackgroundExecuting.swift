import Foundation

/// Lets a backup keep going when the app is not on screen.
@MainActor
protocol PhotoBackupBackgroundExecuting: AnyObject {
    /// Asks the system to keep the running backup going after the person leaves the app.
    /// Only allowed for a backup the person just started.
    func continueCurrentRun()

    /// Asks the system to run a backup later, normally overnight.
    func scheduleNextRun()

    func cancelScheduledRuns()
}
