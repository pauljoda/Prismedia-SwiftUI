import SwiftUI

/// Names what a page of photos shows, with what can be done with it beside the name.
struct PhotoHeading<Actions: View>: View {
    let title: String
    /// Short facts, such as the number of photos and their days.
    let facts: [String]
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(alignment: .center, spacing: PrismediaSpacing.medium) {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                Text(title).font(.title2.bold())
                if !facts.isEmpty {
                    Text(facts.joined(separator: " · "))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            actions
        }
        .padding(.horizontal, PrismediaSpacing.large)
        .padding(.vertical, PrismediaSpacing.medium)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Heading") {
        PhotosPreview { _ in
            PhotoHeading(title: "Portugal", facts: ["Aug 12–14, 2025", "33"]) {
                Image(systemName: "ellipsis.circle")
            }
        }
    }
#endif
