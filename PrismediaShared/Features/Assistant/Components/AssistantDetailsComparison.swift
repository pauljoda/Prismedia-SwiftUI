import SwiftUI

/// What a correction changes: the old and new value of each field, and the tags that come and go.
struct AssistantDetailsComparison: View {
    let edit: AssistantDetailsEdit

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            ForEach(edit.changes, id: \.field) { change in
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    Text(change.label)
                        .font(PrismediaTypography.caption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                    if let before = change.before, !before.isEmpty {
                        Text(before)
                            .strikethrough()
                            .font(PrismediaTypography.metadata)
                            .foregroundStyle(PrismediaColor.textSecondary)
                            .accessibilityLabel(Text("Before: \(before)"))
                    }
                    Text(change.after)
                        .font(PrismediaTypography.cardTitle)
                        .foregroundStyle(PrismediaColor.textPrimary)
                        .accessibilityLabel(Text("After: \(change.after)"))
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            if !edit.addTags.isEmpty || !edit.removeTags.isEmpty {
                EntityTagsFlowLayout(horizontalSpacing: PrismediaSpacing.small, verticalSpacing: PrismediaSpacing.small) {
                    ForEach(edit.addTags, id: \.self) { tag($0, adding: true) }
                    ForEach(edit.removeTags, id: \.self) { tag($0, adding: false) }
                }
            }
        }
    }

    private func tag(_ name: String, adding: Bool) -> some View {
        HStack(spacing: PrismediaSpacing.extraSmall) {
            Image(systemName: adding ? "plus" : "minus")
            Text(name).strikethrough(!adding)
        }
        .font(PrismediaTypography.captionEmphasized)
        .foregroundStyle(adding ? PrismediaColor.textPrimary : PrismediaColor.textSecondary)
        .padding(.horizontal, PrismediaSpacing.small)
        .padding(.vertical, PrismediaSpacing.extraSmall)
        .background(PrismediaColor.controlFill, in: .rect(cornerRadius: PrismediaRadius.badge))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(adding ? Text("Add tag \(name)") : Text("Remove tag \(name)"))
    }
}

#if DEBUG
    #Preview("Corrections") {
        AssistantDetailsComparison(edit: AssistantPreviewFixtures.correction)
            .padding()
            .preferredColorScheme(.dark)
    }

    #Preview("Corrections · Accessibility") {
        AssistantDetailsComparison(edit: AssistantPreviewFixtures.correction)
            .padding()
            .environment(\.dynamicTypeSize, .accessibility3)
            .preferredColorScheme(.dark)
    }
#endif
