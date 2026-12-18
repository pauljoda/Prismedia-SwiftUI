import Foundation
import Observation

/// A failed refresh preserves the last reading but never certifies it as current.
@MainActor @Observable
final class AdministrativeHealthReading<Value: Sendable> {
    private(set) var value: Value?
    private(set) var checkedAt: Date?
    private(set) var failed = false
    private(set) var loading = false
    @ObservationIgnored private var generation = 0

    func status(at now: Date, healthy: (Value) -> Bool) -> AdministrativeHealthStatus {
        if loading { return .checking }
        guard let value, let checkedAt else { return failed ? .unavailable : .checking }
        guard !failed, now.timeIntervalSince(checkedAt) < 60 else { return .stale }
        return healthy(value) ? .ready : .attention
    }

    func fetch(_ operation: () async throws -> Value) async {
        generation += 1
        let request = generation
        loading = true
        defer { if request == generation { loading = false } }
        do {
            let result = try await operation()
            guard generation == request, !Task.isCancelled else { return }
            value = result
            checkedAt = .now
            failed = false
        } catch {
            guard generation == request, !Task.isCancelled else { return }
            failed = true
        }
    }
}
