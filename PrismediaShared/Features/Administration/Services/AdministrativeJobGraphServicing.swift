import Foundation

protocol AdministrativeJobGraphServicing: Sendable {
    func jobGraphs() async throws -> [AdministrativeJobGraph]
    func jobGraph(id: UUID) async throws -> AdministrativeJobGraphDetail
    func cancelJobGraph(id: UUID) async throws -> Bool
}
