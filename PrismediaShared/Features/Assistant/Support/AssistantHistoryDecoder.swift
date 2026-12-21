import Foundation

/// Rebuilds chat messages from a stored conversation's AI SDK UI message parts.
enum AssistantHistoryDecoder {
    static func messages(from detail: AssistantConversationDetail) -> [AssistantMessage] {
        detail.messages.map { stored in
            var message = AssistantMessage(
                id: stored.id,
                role: AssistantMessageRole(rawValue: stored.role) ?? .assistant,
                parts: stored.parts.enumerated().compactMap { index, part in self.part(part, index: index) },
                runID: stored.runId
            )
            // Durable task status can change while no stream is attached.
            if let id = stored.runId, let status = stored.runStatus, message.runInfo?.status != status {
                var current = message.runInfo ?? AssistantRunInfo(runId: id, status: status)
                current.status = status
                message.parts.removeAll { if case .run = $0 { return true }; return false }
                message.parts.append(.run(current))
            }
            return message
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
