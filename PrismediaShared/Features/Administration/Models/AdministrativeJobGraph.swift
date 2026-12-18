import Foundation

/// A logical workflow may contain several worker runs and waits.
struct AdministrativeJobGraph: Decodable, Identifiable, Sendable {
    let id: UUID
    let displayName: String
    let status: String
    let rootEntityKind: String?
    let rootEntityId: String?
    let currentNodeType: String?
    let waitReason: String?
    let progress: Int
    let nodeCount: Int
    let terminalNodeCount: Int
    let warningCount: Int
    let createdAt: Date
    let updatedAt: Date
    let finishedAt: Date?

    var isActive: Bool {
        typealias Status = PrismediaContractCodes.JobGraphStatus
        return [Status.running, Status.queued, Status.waiting].contains(status)
    }

    private enum CodingKeys: String, CodingKey {
        case id, displayName, status, rootEntityKind, rootEntityId, currentNodeType, waitReason
        case progress, nodeCount, terminalNodeCount, warningCount, createdAt, updatedAt, finishedAt
    }

    init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(UUID.self, forKey: .id)
        displayName = try fields.decode(String.self, forKey: .displayName)
        status = try fields.decode(String.self, forKey: .status)
        rootEntityKind = try fields.decodeIfPresent(String.self, forKey: .rootEntityKind)
        rootEntityId = try fields.decodeIfPresent(String.self, forKey: .rootEntityId)
        currentNodeType = try fields.decodeIfPresent(String.self, forKey: .currentNodeType)
        waitReason = try fields.decodeIfPresent(String.self, forKey: .waitReason)
        progress = try PrismediaDecoding.integer(from: fields, forKey: .progress)
        nodeCount = try PrismediaDecoding.integer(from: fields, forKey: .nodeCount)
        terminalNodeCount = try PrismediaDecoding.integer(from: fields, forKey: .terminalNodeCount)
        warningCount = try PrismediaDecoding.integer(from: fields, forKey: .warningCount)
        createdAt = try fields.decode(Date.self, forKey: .createdAt)
        updatedAt = try fields.decode(Date.self, forKey: .updatedAt)
        finishedAt = try fields.decodeIfPresent(Date.self, forKey: .finishedAt)
    }
}
