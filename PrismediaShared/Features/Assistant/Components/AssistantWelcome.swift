import SwiftUI

/// The empty chat: the prism, what the assistant can do right now, and questions to start from.
/// Without a model the server still searches dialogue, so that is offered on its own, with a way
/// for administrators to add a model.
struct AssistantWelcome: View {
    @Bindable var session: AssistantSession
    let openSettings: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var status: AssistantServerStatus? { session.serverStatus }
    private var dialogueOnly: Bool { status?.modelConfigured == false }

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraLarge) {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                PrismediaBrandView(markSize: 44, isDecorative: true)
                    .background { AssistantSpectrumGlow() }
                    .phaseAnimator(reduceMotion ? [0.0] : [0.0, 1.0]) { mark, phase in
                        mark
                            .scaleEffect(1 + phase * 0.05)
                            .rotationEffect(.degrees(phase * 4 - 2))
                    } animation: { _ in .easeInOut(duration: 2.4) }
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    if dialogueOnly {
                        Text("Dialogue search")
                            .font(PrismediaTypography.sectionTitle)
                            .foregroundStyle(PrismediaColor.textPrimary)
                    }
                    if let detail {
                        Text(detail)
                            .font(PrismediaTypography.metadata)
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                }
            }
            AssistantStarters(session: session, dialogueOnly: dialogueOnly)
            if dialogueOnly, let openSettings {
                PrismediaButton(String(localized: "Add a model in Settings"), systemImage: "gearshape", action: openSettings)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var detail: String? {
        guard let status else { return nil }
        if dialogueOnly {
            return status.indexedSubtitleTracks > 0
                ? String(localized: "Type a line you remember. \(status.indexedSubtitleTracks.formatted()) subtitle tracks are searchable.")
                : String(localized: "Type a line you remember.")
        }
        return status.model.map { String(localized: "\($0) · \(status.indexedSubtitleTracks.formatted()) subtitle tracks") }
    }
}

#if DEBUG
    #Preview("Welcome") {
        ScrollView {
            AssistantWelcome(session: AssistantPreviewFixtures.session(), openSettings: {}).padding()
        }
        .preferredColorScheme(.dark)
    }
#endif
