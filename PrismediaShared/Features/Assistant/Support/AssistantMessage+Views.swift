import Foundation

extension AssistantMessage {
    /// The run part of a reply, if any.
    var runInfo: AssistantRunInfo? {
        for case .run(let info) in parts { return info }
        return nil
    }

    /// Evidence recorded during the reply, by reference.
    var evidenceByReference: [String: AssistantEvidence] {
        var evidence: [String: AssistantEvidence] = [:]
        for case .evidence(let item) in parts { evidence[item.ref] = item }
        return evidence
    }

    /// Answer text, in order.
    var texts: [String] {
        parts.compactMap { if case .text(_, let text) = $0 { text } else { nil } }
    }

    /// Whether the reply has any visible answer text yet.
    var hasText: Bool { texts.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
}
