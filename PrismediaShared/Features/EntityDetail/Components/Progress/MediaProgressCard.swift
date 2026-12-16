import SwiftUI

/// Reading and audiobook progress for an entity detail page.
struct MediaProgressCard: View {
    @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent

    let presentation: MediaProgressCardPresentation
    let onResume: () -> Void
    let onStartOver: () -> Void
    let onToggleCompletion: () -> Void

    var isComic = false
    var isSingleFile = false
    var isPlayingThisBook = false
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    var body: some View {
        #if os(iOS)
            if isSingleFile || presentation.kind == .listen
                || (horizontalSizeClass == .compact && (isComic || presentation.kind == .watch))
            {
                compactProgress
            } else {
                standardProgress
            }
        #else
            standardProgress
        #endif
    }

    /// The cover does not repeat the controls, so this action stays available even
    /// when a title is new, completed, or currently playing.
    private var compactActionTitle: String {
        if presentation.kind == .watch { return presentation.resumeTitle }
        if isPlayingThisBook { return "Pause" }
        if presentation.status == .inProgress { return "Resume" }
        if presentation.kind == .listen {
            return presentation.status == .completed ? "Listen Again" : "Listen"
        }
        return presentation.resumeTitle
    }

    private var compactProgress: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            if let context = presentation.contextLabel {
                Text(context)
                    .font(.headline)
                    .foregroundStyle(PrismediaColor.textPrimary)
            }
            HStack {
                Text(presentation.positionLabel ?? presentation.statusTitle)
                Spacer()
                if presentation.percent > 0 {
                    Text("\(presentation.percent)%")
                }
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(PrismediaColor.textSecondary)
            if presentation.kind != .watch || presentation.percent > 0 { progressBar }
            GlassEffectContainer(spacing: PrismediaSpacing.small) {
                HStack(spacing: PrismediaSpacing.small) {
                    PrismediaButton(
                        compactActionTitle,
                        systemImage: isPlayingThisBook ? "pause.fill" : presentation.resumeSystemImage,
                        variant: .prominent,
                        form: .fill,
                        primaryTint: artworkPrimaryAccent,
                        action: onResume
                    )
                    .accessibilityHint(isPlayingThisBook ? "Pauses this audiobook" : presentation.resumeAccessibilityHint)
                    .accessibilityIdentifier(
                        isSingleFile
                            ? (presentation.status == .inProgress ? "entity-detail.action.resume" : "entity-detail.action.read")
                            : "media-progress.resume"
                    )
                    progressOptions
                }
            }
        }
        .disabled(presentation.isBusy)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(presentation.progressAccessibilityLabel)
    }

    private var standardProgress: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
            header
            progressRow
            resumeButton
        }
        .padding(PrismediaSpacing.extraLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .prismediaPanel()
        .disabled(presentation.isBusy)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(presentation.progressAccessibilityLabel)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
            Text("Your progress")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PrismediaColor.textSecondary)
                .textCase(.uppercase)

            Spacer(minLength: PrismediaSpacing.small)

            if presentation.isBusy {
                ProgressView()
                    .controlSize(.small)
                    .tint(artworkPrimaryAccent)
                    .accessibilityLabel("Updating progress")
            }

            progressOptions
        }
    }

    private var progressRow: some View {
        GlassEffectContainer(spacing: PrismediaSpacing.small) {
            HStack(spacing: PrismediaSpacing.medium) {
                VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                    HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
                        Label(
                            presentation.statusTitle,
                            systemImage: presentation.resumeSystemImage
                        )
                        .font(.headline)
                        .foregroundStyle(statusTint)

                        Spacer(minLength: PrismediaSpacing.small)

                        if presentation.percent > 0 {
                            Text("\(presentation.percent)%")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(PrismediaColor.textPrimary)
                                .accessibilityLabel(
                                    "\(presentation.percent) percent complete"
                                )
                        }
                    }

                    progressBar
                    progressLabels
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private var resumeButton: some View {
        if presentation.showsResume {
            PrismediaButton(
                isComic && presentation.status == .inProgress ? "Resume" : presentation.resumeTitle,
                systemImage: presentation.resumeSystemImage,
                variant: .prominent,
                form: .fill,
                primaryTint: artworkPrimaryAccent,
                action: onResume
            )
            .accessibilityHint(presentation.resumeAccessibilityHint)
            .accessibilityIdentifier("media-progress.resume")
        }
    }

    @ViewBuilder
    private var progressOptions: some View {
        if presentation.showsStartOver || presentation.showsCompletionToggle {
            Menu {
                if presentation.showsStartOver {
                    Button(
                        "Start Over",
                        systemImage: "arrow.counterclockwise",
                        action: onStartOver
                    )
                    .accessibilityHint(presentation.startOverAccessibilityHint)
                    .accessibilityIdentifier("media-progress.start-over")
                }

                if presentation.showsCompletionToggle {
                    Button(
                        presentation.completionTitle,
                        systemImage: presentation.status == .completed
                            ? "circle"
                            : "checkmark.circle",
                        action: onToggleCompletion
                    )
                    .accessibilityHint(presentation.completionAccessibilityHint)
                    .accessibilityIdentifier("media-progress.completion")
                }
            } label: {
                Label("Progress Options", systemImage: "ellipsis")
                    .labelStyle(.iconOnly)
                    .padding(PrismediaSpacing.small)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("Progress Options")
        }
    }

    @ViewBuilder
    private var progressLabels: some View {
        if presentation.positionLabel != nil || presentation.contextLabel != nil {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                if let positionLabel = presentation.positionLabel {
                    Text(positionLabel)
                        .font(.caption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .accessibilityLabel("Current position, \(positionLabel)")
                }

                if let contextLabel = presentation.contextLabel {
                    Text(contextLabel)
                        .font(.caption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .accessibilityLabel("Context, \(contextLabel)")
                }
            }
        }
    }

    @ViewBuilder
    private var progressBar: some View {
        if presentation.percent > 0 {
            ProgressView(value: Double(presentation.percent), total: 100)
                .tint(statusTint)
                .accessibilityLabel("Progress")
                .accessibilityValue("\(presentation.percent) percent complete")
        }
    }

    private var statusTint: Color {
        presentation.status == .notStarted
            ? PrismediaColor.textMuted
            : artworkPrimaryAccent
    }
}

#if DEBUG
    #Preview("Media Progress · Reading") {
        ZStack {
            PrismediaBackdrop()

            MediaProgressCard(
                presentation: MediaProgressCardPresentation(
                    kind: .read,
                    status: .inProgress,
                    percent: 42,
                    positionLabel: "Book page 84 of 200",
                    contextLabel: "Ch. 4: The Long Way Home",
                    showsResume: true,
                    showsStartOver: true,
                    showsCompletionToggle: true
                ),
                onResume: {},
                onStartOver: {},
                onToggleCompletion: {}
            )
            .padding(PrismediaSpacing.extraExtraLarge)
        }
        .environment(\.artworkPrimaryAccent, PrismediaColor.spectrumCyan)
        .preferredColorScheme(.dark)
    }

    #Preview("Media Progress · Listening · Accessibility") {
        ZStack {
            PrismediaBackdrop()

            MediaProgressCard(
                presentation: MediaProgressCardPresentation(
                    kind: .listen,
                    status: .inProgress,
                    percent: 68,
                    positionLabel: "6:52:10 of 10:04:00",
                    contextLabel: "Part 9 of 14",
                    showsResume: true,
                    showsStartOver: true,
                    showsCompletionToggle: true
                ),
                onResume: {},
                onStartOver: {},
                onToggleCompletion: {}
            )
            .padding(PrismediaSpacing.extraExtraLarge)
        }
        .environment(\.artworkPrimaryAccent, PrismediaColor.spectrumOrange)
        .environment(\.dynamicTypeSize, .accessibility3)
        .preferredColorScheme(.dark)
    }
#endif
