import SwiftUI

/// Something the person asked.
struct AssistantUserMessageView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(PrismediaTypography.body)
            .foregroundStyle(PrismediaColor.textPrimary)
            .prismediaTextSelection()
            .padding(.horizontal, PrismediaSpacing.medium)
            .padding(.vertical, PrismediaSpacing.small)
            .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, PrismediaSpacing.section)
    }
}
