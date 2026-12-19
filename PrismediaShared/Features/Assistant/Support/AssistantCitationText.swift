import Foundation

/// Splits answer text into plain runs and citation groups such as `[e1, e2]`.
enum AssistantCitationText {
    enum Piece: Hashable, Sendable {
        case text(String)
        case citations([String])
    }

    static func pieces(of text: String) -> [Piece] {
        var pieces: [Piece] = []
        var remainder = Substring(text)
        let pattern = /\[(e\d+(?:\s*,\s*e\d+)*)\]/
        while let match = remainder.firstMatch(of: pattern) {
            if match.range.lowerBound > remainder.startIndex {
                pieces.append(.text(String(remainder[remainder.startIndex..<match.range.lowerBound])))
            }
            let refs = match.output.1.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            pieces.append(.citations(refs))
            remainder = remainder[match.range.upperBound...]
        }
        if !remainder.isEmpty { pieces.append(.text(String(remainder))) }
        return pieces
    }

    /// References cited in `texts`, in first-cited order, limited to `known` evidence.
    static func citedReferences(in texts: [String], known: Set<String>) -> [String] {
        var refs: [String] = []
        for text in texts {
            for case .citations(let group) in pieces(of: text) {
                for ref in group where known.contains(ref) && !refs.contains(ref) { refs.append(ref) }
            }
        }
        return refs
    }
}
