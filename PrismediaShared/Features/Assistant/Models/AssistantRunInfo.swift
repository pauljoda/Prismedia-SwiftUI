import Foundation

/// Status and usage of the run behind a reply.
public struct AssistantRunInfo: Decodable, Hashable, Sendable {
    public let runId: UUID
    /// An `AssistantRunStatus` code.
    public internal(set) var status: String
    public let message: String?
    public let provider: String?
    public let model: String?

    var modelCalls: Int?
    var inputTokens: Int?
    var outputTokens: Int?
    var estimatedUsd: Double?
    var usesChatGptPlan: Bool?
    var incomplete: Bool?
    var previous: AssistantChatSpend?

    public init(runId: UUID, status: String, message: String? = nil, provider: String? = nil, model: String? = nil) {
        self.runId = runId
        self.status = status
        self.message = message
        self.provider = provider
        self.model = model
    }

    /// True while the run can still produce output.
    public var isActive: Bool {
        status == PrismediaContractCodes.AssistantRunStatus.queued || status == PrismediaContractCodes.AssistantRunStatus.running
    }
}
