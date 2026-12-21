import Foundation

/// Cumulative cost of the displayed turns and any attempts replaced by retries.
struct AssistantChatSpend: Decodable, Hashable, Sendable {
    var inputTokens = 0
    var outputTokens = 0
    var knownUsd: Double = 0
    var usesChatGptPlan: Bool?
    var incomplete = false

    mutating func include(_ run: AssistantRunInfo) {
        inputTokens += (run.inputTokens ?? 0) + (run.previous?.inputTokens ?? 0)
        outputTokens += (run.outputTokens ?? 0) + (run.previous?.outputTokens ?? 0)
        knownUsd += (run.estimatedUsd ?? 0) + (run.previous?.knownUsd ?? 0)
        if run.usesChatGptPlan == true || run.previous?.usesChatGptPlan == true { usesChatGptPlan = true }
        if run.incomplete == true || run.previous?.incomplete == true ||
            ((run.modelCalls ?? 0) > 0 && run.estimatedUsd == nil && run.usesChatGptPlan != true) {
            incomplete = true
        }
    }
}
