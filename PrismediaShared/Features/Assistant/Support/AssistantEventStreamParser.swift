import Foundation

/// Turns server-sent event lines into stream chunks. Each event is one `data:` line carrying JSON;
/// comments such as keep-alives and unknown chunk types are skipped.
enum AssistantEventStreamParser {
    /// The payload of a `data:` line, or nil for comments, blank lines and other fields.
    static func payload(of line: String) -> String? {
        guard line.hasPrefix("data:") else { return nil }
        return String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
    }

    /// Decodes one payload, or nil when it is the end marker or not a chunk the app uses.
    static func chunk(from payload: String) -> AssistantStreamChunk? {
        guard payload != AssistantStreamVocabulary.done,
            let data = payload.data(using: .utf8),
            let value = try? JSONDecoder().decode(JSONValue.self, from: data),
            let type = value["type"]?.stringValue
        else { return nil }
        let id = value["id"]?.stringValue
        switch type {
        case AssistantStreamVocabulary.start:
            let metadata = value["messageMetadata"]
            return .start(
                messageID: value["messageId"]?.stringValue,
                conversationID: metadata?["conversationId"]?.stringValue.flatMap(UUID.init(uuidString:)),
                runID: metadata?["runId"]?.stringValue.flatMap(UUID.init(uuidString:))
            )
        case AssistantStreamVocabulary.textStart:
            return id.map { .textStart(id: $0) }
        case AssistantStreamVocabulary.textDelta:
            guard let id, let delta = value["delta"]?.stringValue else { return nil }
            return .textDelta(id: id, delta: delta)
        case AssistantStreamVocabulary.toolInputAvailable:
            guard let call = value["toolCallId"]?.stringValue, let tool = value["toolName"]?.stringValue else { return nil }
            return .toolInput(id: call, tool: tool, input: value["input"])
        case AssistantStreamVocabulary.toolOutputAvailable:
            return value["toolCallId"]?.stringValue.map { .toolOutput(id: $0, output: value["output"]) }
        case AssistantStreamVocabulary.toolOutputError:
            guard let call = value["toolCallId"]?.stringValue else { return nil }
            return .toolError(id: call, errorText: value["errorText"]?.stringValue ?? "The step failed.")
        case AssistantStreamVocabulary.error:
            return .error(value["errorText"]?.stringValue ?? "The assistant stopped.")
        case AssistantStreamVocabulary.finish:
            return .finish
        default:
            guard type.hasPrefix(AssistantStreamVocabulary.dataPrefix), let data = value["data"] else { return nil }
            return .data(type: type, id: id, data: data)
        }
    }
}
