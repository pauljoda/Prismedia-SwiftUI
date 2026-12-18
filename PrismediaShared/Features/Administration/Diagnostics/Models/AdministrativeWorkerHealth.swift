import Foundation

public struct AdministrativeWorkerHealth: Decodable, Hashable, Sendable {
    public let status: String
    public let workerID: String?
    public let lastSeenAt: Date?
    public let staleAfterSeconds: Int

    public init(status: String, workerID: String?, lastSeenAt: Date?, staleAfterSeconds: Int) {
        self.status = status
        self.workerID = workerID
        self.lastSeenAt = lastSeenAt
        self.staleAfterSeconds = staleAfterSeconds
    }

    private enum CodingKeys: String, CodingKey {
        case status, lastSeenAt, staleAfterSeconds
        case workerID = "workerId"
    }
}

extension AdministrativeWorkerHealth {
    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        status = try fields.decode(String.self, forKey: .status)
        workerID = try fields.decodeIfPresent(String.self, forKey: .workerID)
        lastSeenAt = try fields.decodeIfPresent(Date.self, forKey: .lastSeenAt)
        staleAfterSeconds = try PrismediaDecoding.integer(from: fields, forKey: .staleAfterSeconds)
    }
}
