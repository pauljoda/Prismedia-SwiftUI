import SwiftUI

/// Draft a question, leaving the final wording and sending to the person in chat.
struct AssistantStarters: View {
    @Bindable var session: AssistantSession

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            ForEach(suggestions, id: \.self) { question in
                Button {
                    session.draft = question
                } label: {
                    FullWidthButtonLabel {
                        HStack(spacing: PrismediaSpacing.medium) {
                            Text(verbatim: question)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.up.left").foregroundStyle(PrismediaColor.textMuted)
                        }
                        .padding(PrismediaSpacing.medium)
                        .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var suggestions: [String] {
        switch session.pendingContext.count {
        case 0:
            [String(localized: "What can I finish in 30 minutes?"),
             String(localized: "Which shows am I one episode away from finishing?"),
             String(localized: "Find a movie I added recently but haven’t watched.")]
        case 1:
            [String(localized: "Where did I leave off?"),
             String(localized: "What else in my library is like this?"),
             String(localized: "Check the available files and explain any quality issues.")]
        default:
            [String(localized: "Compare these without spoilers."),
             String(localized: "Which of these haven’t I finished?"),
             String(localized: "Make a collection from these items.")]
        }
    }
}

#if DEBUG
    #Preview("Questions") {
        AssistantStarters(session: AssistantPreviewFixtures.session()).preferredColorScheme(.dark)
    }
#endif
