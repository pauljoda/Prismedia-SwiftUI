import Foundation

/// AI SDK UI message stream v1 vocabulary: chunk and part types the server emits.
// prism-vocab: external
enum AssistantStreamVocabulary {
    static let done = "[DONE]"
    static let start = "start"
    static let finish = "finish"
    static let error = "error"
    static let textStart = "text-start"
    static let textDelta = "text-delta"
    static let toolInputAvailable = "tool-input-available"
    static let toolOutputAvailable = "tool-output-available"
    static let toolOutputError = "tool-output-error"
    static let textPart = "text"
    static let toolPartPrefix = "tool-"
    static let dataPrefix = "data-"
    static let evidencePart = "data-evidence"
    static let proposalPart = "data-proposal"
    static let runPart = "data-run"
    static let noticePart = "data-notice"
    static let stateOutputAvailable = "output-available"
    static let stateOutputError = "output-error"
}
