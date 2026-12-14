import Foundation
import Observation

/// What was decided in a visit to a review list, so that it can be taken back step by step.
@Observable
@MainActor
final class PhotoReviewHistory {
    typealias Step = @MainActor () async throws -> Void

    private var steps: [Step] = []
    /// Why the last change could not be saved.
    private(set) var errorMessage: String?
    /// Whether anything was saved, so that other pages have to read their photos again.
    private(set) var hasChanges = false

    var canUndo: Bool { !steps.isEmpty }

    func remember(_ step: @escaping Step) { steps.append(step) }

    func undo() async {
        guard let step = steps.popLast() else { return }
        if await !attempt(step) { steps.append(step) }
    }

    /// Carries out a change and keeps the reason when it fails.
    @discardableResult
    func attempt(_ change: Step) async -> Bool {
        do {
            try await change()
            errorMessage = nil
            hasChanges = true
            return true
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
            return false
        }
    }

    func dismissError() { errorMessage = nil }
}
