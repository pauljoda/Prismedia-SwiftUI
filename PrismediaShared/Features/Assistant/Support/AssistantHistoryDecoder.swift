import Foundation

/// Rebuilds chat messages from a stored conversation's AI SDK UI message parts.
enum AssistantHistoryDecoder {
    static func messages(from detail: AssistantConversationDetail) -> [AssistantMessage] {
        detail.messages.map { stored in
            AssistantMessage(
                id: stored.id,
                role: AssistantMessageRole(rawValue: stored.role) ?? .assistant,
                parts: stored.parts.enumerated().compactMap { index, part in self.part(part, index: index) },
                runID: stored.runId
            )
        }
    }

    static func part(_ value: JSONValue, index: Int) -> AssistantMessagePart? {
        guard let type = value["type"]?.stringValue else { return nil }
        if type == AssistantStreamVocabulary.textPart {
            return .text(id: "text-\(index)", text: value["text"]?.stringValue ?? "")
        }
        if type.hasPrefix(AssistantStreamVocabulary.toolPartPrefix), let id = value["toolCallId"]?.stringValue {
            let state: AssistantToolStepState = switch value["state"]?.stringValue {
            case AssistantStreamVocabulary.stateOutputAvailable: .done
            case AssistantStreamVocabulary.stateOutputError: .failed
            default: .running
            }
            return .tool(AssistantToolStep(
                id: id,
                tool: String(type.dropFirst(AssistantStreamVocabulary.toolPartPrefix.count)),
                state: state,
                input: value["input"],
                output: value["output"],
                errorText: value["errorText"]?.stringValue
            ))
        }
        if type.hasPrefix(AssistantStreamVocabulary.dataPrefix), let data = value["data"] {
            return AssistantMessage.dataPart(type: type, id: value["id"]?.stringValue, data: data)
        }
        return nil
    }
}
