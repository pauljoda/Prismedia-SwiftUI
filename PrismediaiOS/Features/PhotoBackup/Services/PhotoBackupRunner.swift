import Foundation

/// Sends everything the server does not have yet, one file at a time, oldest first.
struct PhotoBackupRunner: Sendable {
    let account: PhotoBackupAccount
    let service: any PhotoBackupServicing
    let source: any PhotoBackupSource
    let ledger: PhotoBackupLedgerStore
    var temporaryDirectory = Self.defaultTemporaryDirectory
    var retryDelays: [Duration] = [.seconds(1), .seconds(4)]

    private static var defaultTemporaryDirectory: URL { URL.temporaryDirectory.appending(path: "PhotoBackup") }

    /// Removes files left behind when the system ended the app during a run.
    /// Only safe at launch: a stopped run can still be finishing when the next one starts.
    static func removeAbandonedFiles() {
        try? FileManager.default.removeItem(at: defaultTemporaryDirectory)
    }

    /// Counts what is on the server without sending anything.
    @concurrent
    func progress(_ configuration: PhotoBackupConfiguration) async -> PhotoBackupProgress {
        let (assets, pending) = await plan(configuration)
        return PhotoBackupProgress(backedUp: assets.count - pending.count, total: assets.count)
    }

    /// Runs until everything is sent, the task is cancelled, or the server cannot accept more.
    /// A single item that fails is counted and skipped, so it never holds up the rest.
    @concurrent
    func run(
        _ configuration: PhotoBackupConfiguration,
        report: @escaping @Sendable (PhotoBackupProgress) async -> Void
    ) async throws {
        try await retrying { try await service.verify(configuration) }
        let (assets, pending) = await plan(configuration)
        var progress = PhotoBackupProgress(backedUp: assets.count - pending.count, total: assets.count)
        await report(progress)
        for item in pending {
            try Task.checkCancellation()
            do {
                let current = progress
                try await backUp(item, configuration: configuration) { fraction in
                    Task {
                        var partial = current
                        partial.currentFileFraction = fraction
                        await report(partial)
                    }
                }
                progress.backedUp += 1
            } catch is PhotoBackupExportError {
                progress.failed += 1
            } catch let error as PrismediaAPIError where error.refusesSinglePhoto {
                progress.failed += 1
            } catch let error as URLError where error.isInterruption {
                // A proxy that limits upload sizes drops the connection instead of answering.
                // If the server can still be reached, only this item is the problem.
                try await service.verify(configuration)
                progress.failed += 1
            }
            await report(progress)
        }
    }

    private func backUp(
        _ item: PhotoBackupItem,
        configuration: PhotoBackupConfiguration,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        for part in item.parts {
            let directory = temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            for photo in try await source.export(item.asset, part: part, to: directory) {
                try await retrying {
                    guard try await !service.contains(photo, configuration: configuration) else { return }
                    try await service.upload(photo, configuration: configuration, progress: progress)
                }
            }
            try await ledger.append(
                PhotoBackupLedgerEntry(asset: item.asset.id, part: part, modifiedAt: item.asset.modifiedAt),
                for: configuration.destination,
                account: account
            )
        }
    }

    private func plan(
        _ configuration: PhotoBackupConfiguration
    ) async -> (assets: [PhotoBackupAsset], pending: [PhotoBackupItem]) {
        let assets = await source.assets()
        let recorded = await ledger.load(for: configuration.destination, account: account)
        return (
            PhotoBackupPlanner.included(assets, configuration: configuration),
            PhotoBackupPlanner.pending(assets, ledger: recorded, configuration: configuration)
        )
    }

    /// Rides out a short network interruption, but not one that needs the person or another network.
    private func retrying(_ operation: () async throws -> Void) async throws {
        for delay in retryDelays {
            do {
                return try await operation()
            } catch let error as URLError where error.isInterruption {
                try await Task.sleep(for: delay)
            }
        }
        try await operation()
    }
}

extension PrismediaAPIError {
    /// Whether the server turned down this photo rather than the backup as a whole.
    fileprivate var refusesSinglePhoto: Bool {
        guard case .httpStatus(let status, let problem) = self else { return false }
        return status == 413
            || problem?.code == PrismediaContractCodes.ProblemCode.invalidUpload
            || problem?.code == PrismediaContractCodes.ProblemCode.invalidPath
    }
}

extension URLError {
    /// Whether the connection failed for a reason that can pass by itself.
    fileprivate var isInterruption: Bool { code != .cancelled && networkUnavailableReason == nil }
}
