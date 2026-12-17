import Foundation
import Observation

/// Keeps unsaved edits separate from server-provided values. Bypass is local
/// to the current viewer, and comparison never changes the saved filter.
@MainActor
@Observable
final class VisualFilterSession {
    private(set) var state: VisualFilterState?
    private(set) var isEditing = false
    private(set) var isSaving = false
    private(set) var failure: String?
    var enabled = true
    var showingOriginal = false
    private(set) var restoring = false
    var draft = VisualAdjustments.neutral {
        didSet {
            restoring = false
            showingOriginal = false
        }
    }
    var changed: Bool { restoring || draft != (state?.effective?.adjustments ?? .neutral) }

    /// Preview removal of the override. Only Save writes the change for other viewers.
    func restore() {
        guard isEditing, state?.own != nil else { return }
        draft = state?.inherited?.adjustments ?? .neutral
        restoring = true
    }

    private var entityID: UUID?
    private var revision = 0
    private var service: (any VisualFilterServicing)?

    var available: Bool { state?.canEdit == true || state?.effective != nil }
    var active: Bool { state?.effective != nil && enabled }

    var applied: VisualAdjustments {
        if isEditing { return showingOriginal ? .neutral : draft }
        return enabled ? state?.effective?.adjustments ?? .neutral : .neutral
    }

    func load(_ service: (any VisualFilterServicing)?, for id: UUID) async {
        if entityID != id {
            entityID = id
            state = nil
            self.service = nil
            isEditing = false
            isSaving = false
            enabled = true
            showingOriginal = false
            draft = .neutral
            failure = nil
        }
        guard let service, !isEditing else { return }
        revision &+= 1
        let expected = revision
        // A server without filter support must still play videos normally.
        guard let result = try? await service.state(for: id),
            result.entityId == id, revision == expected, !Task.isCancelled else { return }
        self.service = service
        state = result
    }

    func edit() {
        guard state?.canEdit == true, !isEditing else { return }
        revision &+= 1
        failure = nil
        draft = state?.effective?.adjustments ?? .neutral
        showingOriginal = false
        isEditing = true
    }

    func cancel() {
        guard !isSaving else { return }
        isEditing = false
        failure = nil
    }

    func save() async {
        guard let service, let state, state.canEdit, isEditing, !isSaving else { return }
        let expected = revision
        isSaving = true
        failure = nil
        defer { if revision == expected { isSaving = false } }
        do {
            let result: VisualFilterState
            if restoring {
                result = try await service.remove(for: state.entityId)
            } else {
                result = try await service.save(draft, for: state.entityId)
            }
            guard revision == expected else { return }
            guard result.entityId == state.entityId else { throw URLError(.badServerResponse) }
            self.state = result
            enabled = true
            isEditing = false
        } catch {
            guard revision == expected else { return }
            failure = "Couldn’t save picture changes. Try again."
        }
    }
}
