import SwiftUI

/// Draft a question, leaving the final wording and sending to the person in chat.
struct AssistantStarters: View {
    @Bindable var session: AssistantSession
    /// Without a model the server can only search dialogue, so every suggestion is a remembered line.
    let dialogueOnly: Bool

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: PrismediaLayout.listColumnMinimumWidth), spacing: PrismediaSpacing.small)],
            alignment: .leading,
            spacing: PrismediaSpacing.small
        ) {
            ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                let accent = PrismediaColor.materialSpectrumColor(at: index * 2)
                Button {
                    session.draft = suggestion.question
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
                        Image(systemName: suggestion.systemImage)
                            .font(.body.weight(.medium))
                            .foregroundStyle(accent.mix(with: PrismediaColor.onMedia, by: 0.36))
                            .frame(width: 22)
                            .accessibilityHidden(true)
                        Text(verbatim: suggestion.question)
                            .font(PrismediaTypography.metadata)
                            .foregroundStyle(PrismediaColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, PrismediaSpacing.medium)
                    .padding(.vertical, PrismediaSpacing.medium)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: PrismediaRadius.control)
                            .fill(LinearGradient(colors: [accent.opacity(0.32), accent.opacity(0.05)],
                                                 startPoint: .leading, endPoint: .trailing))
                    }
                    .background(PrismediaColor.groupedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
                    .overlay {
                        RoundedRectangle(cornerRadius: PrismediaRadius.control)
                            .strokeBorder(accent.opacity(0.46), lineWidth: PrismediaLayout.hairline)
                    }
                    .contentShape(.rect(cornerRadius: PrismediaRadius.control))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private struct Suggestion: Identifiable {
        let systemImage: String
        let question: String
        var id: String { question }
    }

    private var suggestions: [Suggestion] {
        if dialogueOnly {
            return [
                Suggestion(systemImage: "quote.opening", question: String(localized: "“Meet me at the lighthouse at midnight”")),
                Suggestion(systemImage: "text.magnifyingglass", question: String(localized: "Where does someone say “we’re going to need more coffee”?")),
                Suggestion(systemImage: "captions.bubble", question: String(localized: "“I never said it would be easy”")),
                Suggestion(systemImage: "waveform", question: String(localized: "Find the episode where they talk about the storm")),
            ]
        }
        switch session.pendingContext.count {
        case 0:
            return [
                Suggestion(systemImage: "timer", question: String(localized: "What can I finish in 30 minutes?")),
                Suggestion(systemImage: "flag.checkered", question: String(localized: "Which shows am I one episode away from finishing?")),
                Suggestion(systemImage: "sparkles.tv", question: String(localized: "Find a movie I added recently but haven’t watched.")),
                Suggestion(systemImage: "quote.bubble", question: String(localized: "Find the scene where someone says “meet me at the lighthouse”.")),
            ]
        case 1:
            return [
                Suggestion(systemImage: "bookmark", question: String(localized: "Where did I leave off?")),
                Suggestion(systemImage: "square.stack.3d.up", question: String(localized: "What else in my library is like this?")),
                Suggestion(systemImage: "film", question: String(localized: "Check the available files and explain any quality issues.")),
                Suggestion(systemImage: "rectangle.stack.badge.plus", question: String(localized: "Are any episodes missing?")),
            ]
        default:
            return [
                Suggestion(systemImage: "arrow.left.arrow.right", question: String(localized: "Compare these without spoilers.")),
                Suggestion(systemImage: "checklist", question: String(localized: "Which of these haven’t I finished?")),
                Suggestion(systemImage: "rectangle.stack", question: String(localized: "Make a collection from these items.")),
            ]
        }
    }
}

#if DEBUG
    #Preview("Questions") {
        AssistantStarters(session: AssistantPreviewFixtures.session(), dialogueOnly: false)
            .padding()
            .preferredColorScheme(.dark)
    }

    #Preview("Dialogue search") {
        AssistantStarters(session: AssistantPreviewFixtures.session(), dialogueOnly: true)
            .padding()
            .preferredColorScheme(.dark)
    }
#endif
