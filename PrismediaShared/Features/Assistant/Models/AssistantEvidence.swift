import Foundation

/// Something Prismedia's own tools recorded during a run, cited in answers as `[e3]`.
public struct AssistantEvidence: Decodable, Hashable, Sendable {
    public let ref: String
    /// An `AssistantEvidenceKind` code such as `subtitle-cue`.
    public let kind: String
    public let entityId: UUID?
    public let text: String
    public let startSeconds: Double?
    public let endSeconds: Double?
    public let language: String?
    public let source: String?

    public init(
        ref: String, kind: String, entityId: UUID?, text: String, startSeconds: Double? = nil,
        endSeconds: Double? = nil, language: String? = nil, source: String? = nil
    ) {
        self.ref = ref
        self.kind = kind
        self.entityId = entityId
        self.text = text
        self.startSeconds = startSeconds
        self.endSeconds = endSeconds
        self.language = language
        self.source = source
    }
}
