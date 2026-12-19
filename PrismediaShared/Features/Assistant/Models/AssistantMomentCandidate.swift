import Foundation

/// A ranked answer to "where does this happen", with the evidence behind it.
public struct AssistantMomentCandidate: Decodable, Hashable, Sendable, Identifiable {
    public let entityId: UUID
    public let kind: String
    public let title: String
    public let seriesId: UUID?
    public let seriesTitle: String?
    public let seasonNumber: Int?
    public let episodeNumber: Int?
    public let owned: Bool
    /// An `AssistantEvidenceConfidence` code.
    public let confidence: String
    public let bestMomentSeconds: Double?
    public let evidence: [AssistantEvidence]

    public var id: UUID { entityId }
}
