import Foundation

extension AssistantMessage {
    /// Applies one stream chunk, following the AI SDK's rules for building UI message parts:
    /// text accumulates by id, tool steps update in place, and data parts with the same id replace.
    /// Returns an error message when the chunk reports one.
    @discardableResult
    mutating func apply(_ chunk: AssistantStreamChunk) -> String? {
        switch chunk {
        case .start(_, _, let runID):
            if let runID { self.runID = runID }
        case .textStart(let id):
            if !parts.contains(where: { if case .text(id, _) = $0 { return true } else { return false } }) {
                parts.append(.text(id: id, text: ""))
            }
        case .textDelta(let id, let delta):
            if let index = parts.lastIndex(where: { if case .text(id, _) = $0 { return true } else { return false } }),
                case .text(_, let text) = parts[index] {
                parts[index] = .text(id: id, text: text + delta)
            } else {
                parts.append(.text(id: id, text: delta))
            }
        case .toolInput(let id, let tool, let input):
            parts.append(.tool(AssistantToolStep(id: id, tool: tool, state: .running, input: input)))
        case .toolOutput(let id, let output):
            updateTool(id) { step in
                step.state = .done
                step.output = output
            }
        case .toolError(let id, let errorText):
            updateTool(id) { step in
                step.state = .failed
                step.errorText = errorText
            }
        case .data(let type, let id, let data):
            guard let part = Self.dataPart(type: type, id: id, data: data) else { return nil }
            if let index = parts.firstIndex(where: { $0.sameDataSlot(as: part) }) {
                parts[index] = part
            } else {
                parts.append(part)
            }
        case .error(let message):
            return message
        case .finish:
            break
        }
        return nil
    }

    /// Reads a stored or streamed data part.
    static func dataPart(type: String, id: String?, data: JSONValue) -> AssistantMessagePart? {
        switch type {
        case AssistantStreamVocabulary.evidencePart:
            return data.decoded(as: AssistantEvidence.self).map(AssistantMessagePart.evidence)
        case AssistantStreamVocabulary.proposalPart:
            return data.decoded(as: AssistantProposal.self).map(AssistantMessagePart.proposal)
        case AssistantStreamVocabulary.runPart:
            return data.decoded(as: AssistantRunInfo.self).map(AssistantMessagePart.run)
        case AssistantStreamVocabulary.noticePart:
            return data["message"]?.stringValue.map { .notice(id: id ?? UUID().uuidString, message: $0) }
        default:
            return nil
        }
    }

    private mutating func updateTool(_ id: String, _ change: (inout AssistantToolStep) -> Void) {
        guard let index = parts.firstIndex(where: { if case .tool(let step) = $0 { step.id == id } else { false } }),
            case .tool(var step) = parts[index]
        else { return }
        change(&step)
        parts[index] = .tool(step)
    }
}
