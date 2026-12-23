import Foundation

/// Foundation parses the response as one document so inline emphasis can span citations.
/// Flatten tables into labeled values so they fit even inside a narrow inspector.
struct AssistantMarkdownBlock {
    var content: AttributedString
    var heading: Int?
    var marker: String?
    var depth = 0
    var quote = false
    var code = false
    var divider = false
    var column: String?
    var compact = false

    /// Titles this block links to.
    var linkedTitles: [UUID] {
        content.runs.compactMap { $0.link.flatMap(AssistantTitleReference.id(for:)) }
    }

    static func parse(_ source: String, titles: [UUID: AssistantTitleReference] = [:]) -> [Self] {
        guard let document = try? AttributedString(markdown: source, options: .init(
            interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible
        )) else { return [Self(content: AttributedString(source))] }

        var blocks: [Self] = []
        var headers: [Int: String] = [:]
        var listItem: Int?
        var previousList: Int?
        for (intent, range) in document.runs[\.presentationIntent] {
            var block = Self(content: AttributedString(document[range]))
            block.content.presentationIntent = nil
            // Copy the verified catalog title, even when the model supplied a misleading label.
            if block.content.runs.contains(where: { $0.link != nil }) {
                var safe = AttributedString()
                for (link, span) in block.content.runs[\.link] {
                    if let link, let id = AssistantTitleReference.id(for: link), let item = titles[id] {
                        var label = AttributedString(item.title)
                        label.link = link
                        label.inlinePresentationIntent = .stronglyEmphasized
                        safe += label
                    } else {
                        var plain = AttributedString(block.content[span])
                        plain.link = nil
                        safe += plain
                    }
                }
                block.content = safe
            }
            block.content.imageURL = nil
            var ordinal: Int?
            var list: Int?
            var headerCell = false
            for part in intent?.components ?? [] {
                switch part.kind {
                case .header(let level): block.heading = level
                case .listItem(let index):
                    if block.depth == 0, listItem != part.identity {
                        ordinal = index
                        listItem = part.identity
                    }
                    block.depth += 1
                case .orderedList, .unorderedList:
                    if list == nil {
                        list = part.identity
                        if let ordinal { block.marker = part.kind == .orderedList ? "\(ordinal)." : "•" }
                    }
                case .blockQuote: block.quote = true
                case .codeBlock: block.code = true
                case .thematicBreak: block.divider = true
                case .tableCell(let index):
                    block.column = headers[index]
                    block.compact = index > 0
                case .tableHeaderRow:
                    if !block.compact { headers.removeAll() }
                    headers[headers.count] = String(block.content.characters)
                    headerCell = true
                default: break
                }
            }
            if headerCell { continue }
            if let list { block.compact = list == previousList }
            previousList = list
            blocks.append(block)
        }
        return blocks
    }
}
