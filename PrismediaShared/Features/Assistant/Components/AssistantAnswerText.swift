import SwiftUI

/// Vertically wrapping Markdown with local navigation only for verified catalog references.
struct AssistantAnswerText: View {
    let text: String
    let numbers: [String: Int]
    var titles: [UUID: AssistantTitleReference] = [:]
    var actions: AssistantChatActions = .inert

    var body: some View {
        let blocks = AssistantMarkdownBlock.parse(text, titles: titles)
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
            ForEach(blocks.indices, id: \.self) { index in
                let block = blocks[index]
                if block.divider {
                    Divider()
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                        if let marker = block.marker {
                            Text(verbatim: marker).monospacedDigit().foregroundStyle(.secondary)
                        }
                        Text(attributed(block))
                            .font(font(block))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(block.heading != nil ? .isHeader : [])
                    }
                    .padding(.leading, CGFloat(min(3, max(0, block.depth - 1))) * PrismediaSpacing.medium)
                    .padding(.leading, block.quote ? PrismediaSpacing.medium : 0)
                    .overlay(alignment: .leading) {
                        if block.quote { Rectangle().fill(.secondary).frame(width: 2) }
                    }
                    .padding(.top, index == 0 || block.compact ? 0 : PrismediaSpacing.small)
                }
            }
        }
        .foregroundStyle(PrismediaColor.textPrimary)
        .environment(\.openURL, OpenURLAction { url in
            guard let id = AssistantTitleReference.id(for: url), let item = titles[id] else { return .discarded }
            actions.open(id, item.entityKind)
            return .handled
        })
        .prismediaTextSelection()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func font(_ block: AssistantMarkdownBlock) -> Font {
        if block.code { return PrismediaTypography.metadata.monospaced() }
        guard let level = block.heading else { return PrismediaTypography.body }
        return level <= 2 ? PrismediaTypography.sectionTitle : PrismediaTypography.subsectionTitle
    }

    private func attributed(_ block: AssistantMarkdownBlock) -> AttributedString {
        if block.code { return block.content }
        var result = AttributedString()
        if let column = block.column {
            result = AttributedString(column + "  ")
            result.font = PrismediaTypography.subsectionTitle
        }
        for run in block.content.runs {
            let value = block.content[run.range]
            if run.link != nil || run.inlinePresentationIntent?.contains(.code) == true {
                result += AttributedString(value)
                continue
            }
            for piece in AssistantCitationText.pieces(of: String(value.characters)) {
                switch piece {
                case .text(let content):
                    result += AttributedString(content, attributes: run.attributes)
                case .citations(let refs):
                    for ref in refs {
                        var marker = AttributedString(numbers[ref].map { " [\($0)]" } ?? String(localized: " [unverified]"))
                        marker.font = PrismediaTypography.compactCaptionEmphasized
                        marker.foregroundColor = PrismediaColor.textSecondary
                        result += marker
                    }
                }
            }
        }
        return result
    }
}

#if DEBUG
    #Preview("Answer") {
        AssistantAnswerText(text: "### Soundtracks\n- **Harbor Lights** [e1, e2]\n- Orbit Kitchen", numbers: ["e1": 1, "e2": 2])
            .padding()
            .preferredColorScheme(.dark)
    }
#endif
