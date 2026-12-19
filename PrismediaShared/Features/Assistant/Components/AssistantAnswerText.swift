import SwiftUI

/// Answer text with inline Markdown emphasis and numbered citations. Links and images are not rendered.
struct AssistantAnswerText: View {
    let text: String
    /// Citation number for each evidence reference that resolves.
    let numbers: [String: Int]

    var body: some View {
        Text(attributed)
            .font(PrismediaTypography.body)
            .foregroundStyle(PrismediaColor.textPrimary)
            .prismediaTextSelection()
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var attributed: AttributedString {
        var result = AttributedString()
        for piece in AssistantCitationText.pieces(of: text) {
            switch piece {
            case .text(let run):
                var part = (try? AttributedString(
                    markdown: run,
                    options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
                )) ?? AttributedString(run)
                part.link = nil
                result += part
            case .citations(let refs):
                for ref in refs {
                    var marker = AttributedString(numbers[ref].map { " [\($0)]" } ?? String(localized: " [unverified]"))
                    marker.font = PrismediaTypography.compactCaptionEmphasized
                    marker.foregroundColor = PrismediaColor.textSecondary
                    result += marker
                }
            }
        }
        return result
    }
}

#if DEBUG
    #Preview("Answer") {
        AssistantAnswerText(text: "It is **Pikachu's Fever** [e1, e2].", numbers: ["e1": 1, "e2": 2])
            .padding()
            .preferredColorScheme(.dark)
    }
#endif
