import SwiftUI

/// Three dots that ripple while a reply has no text yet.
struct AssistantTypingIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: PrismediaSpacing.extraSmall) {
                ForEach(0..<3, id: \.self) { index in
                    let wave = reduceMotion ? 0.5 : (sin(time * 5 - Double(index) * 0.8) + 1) / 2
                    Circle()
                        .fill(PrismediaColor.textSecondary)
                        .frame(width: 7, height: 7)
                        .opacity(0.35 + wave * 0.65)
                        .offset(y: -wave * 3)
                }
            }
            .padding(.horizontal, PrismediaSpacing.medium)
            .padding(.vertical, PrismediaSpacing.medium)
            .background(PrismediaColor.groupedContentBackground, in: .capsule)
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Working"))
    }
}

#if DEBUG
    #Preview("Typing") {
        AssistantTypingIndicator().padding().preferredColorScheme(.dark)
    }
#endif
