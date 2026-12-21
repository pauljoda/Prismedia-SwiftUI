import SwiftUI

/// Something the person asked, washed with the prism spectrum so outgoing messages read at a glance.
struct AssistantUserMessageView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(PrismediaTypography.body)
            .foregroundStyle(PrismediaColor.textPrimary)
            .prismediaTextSelection()
            .padding(.horizontal, PrismediaSpacing.medium)
            .padding(.vertical, PrismediaSpacing.small)
            .background {
                let shape = RoundedRectangle(cornerRadius: PrismediaRadius.card)
                shape.fill(PrismediaColor.elevatedContentBackground)
                    .overlay {
                        shape.fill(
                            LinearGradient(colors: Self.wash, startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .opacity(0.34)
                    }
                    .overlay {
                        shape.strokeBorder(
                            LinearGradient(colors: Self.wash, startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: PrismediaLayout.hairline
                        )
                        .opacity(0.7)
                    }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, PrismediaSpacing.section)
    }

    private static let wash = [
        PrismediaColor.materialSpectrumBlue,
        PrismediaColor.materialSpectrumViolet,
        PrismediaColor.materialSpectrumMagenta,
    ]
}

#if DEBUG
    #Preview("Question") {
        AssistantUserMessageView(text: "Which episode has someone saying “meet me at the lighthouse at midnight”?")
            .padding()
            .preferredColorScheme(.dark)
    }
#endif
