import Foundation

public struct AdministrativeFileOperationResponse: Decodable, Sendable {
    public let scansQueued: Int
}

extension AdministrativeFileOperationResponse {
    private enum CodingKeys: String, CodingKey { case scansQueued }

    public init(from decoder: Decoder) throws {
        scansQueued = try decoder.container(keyedBy: CodingKeys.self).decodeFlexibleInt(forKey: .scansQueued)
    }
}
