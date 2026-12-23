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

    /// Every title a step or card in this message named. Only these may become links, so an identity
    /// the model made up stays plain text.
    var namedTitles: [UUID: AssistantTitleReference] {
        var titles: [UUID: AssistantTitleReference] = [:]
        func add(_ id: UUID?, _ title: String?, _ kind: String?) {
            guard let id, let title, let kind, generatedEntityKindDefinitions[EntityKind(rawValue: kind)] != nil else { return }
            titles[id] = AssistantTitleReference(id: id, title: title, kind: kind)
        }
        func add(_ value: JSONValue) {
            add(value["entityId"]?.stringValue.flatMap(UUID.init(uuidString:)), value["title"]?.stringValue, value["kind"]?.stringValue)
        }
        for part in parts {
            switch part {
            case .proposal(let proposal):
                proposal.targets.forEach(add)
            case .tool(let step) where step.state == .done:
                switch step.tool {
                case PrismediaContractCodes.AssistantToolKind.investigateSeries:
                    add(step.output?["scope"]?["seriesId"]?.stringValue.flatMap(UUID.init(uuidString:)),
                        step.output?["title"]?.stringValue, PrismediaContractCodes.EntityKind.videoSeries)
                case PrismediaContractCodes.AssistantToolKind.readActivity:
                    if case .array(let items)? = step.output?["items"] { items.forEach(add) }
                default:
                    for item in AssistantTitleReference.catalog(in: step) { add(item.id, item.title, item.kind) }
                    for item in AssistantToolOutputs.moments(in: step) { add(item.id, item.title, item.kind) }
                    for item in AssistantToolOutputs.stats(in: step)?.current.top ?? [] { add(item.id, item.title, item.kind) }
                }
            default:
                break
            }
        }
        return titles
    }

    /// Whether the reply has any visible answer text yet.
    var hasText: Bool { texts.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
}
