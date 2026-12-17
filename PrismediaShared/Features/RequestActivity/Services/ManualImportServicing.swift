import Foundation

protocol ManualImportServicing: Sendable {
    func manualImportReview(id: UUID) async throws -> ManualImportReview
    func submitManualImport(id: UUID, selections: [ManualImportSelection]) async throws -> RequestActivityAcquisitionDetail
    func rejectManualImport(id: UUID) async throws
}
