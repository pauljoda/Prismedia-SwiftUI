import SwiftUI

struct BookCombinedProgressCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent

    let presentation: BookCombinedProgressPresentation
    var isPlaying = false
    let onContinueReading: () -> Void
    let onContinueListening: () -> Void
    let onContinueCombined: () -> Void
    let onStartOver: () -> Void
    let onToggleCompletion: () -> Void

    var body: some View {
        Group {
            #if os(iOS)
                compactContent
            #else
                standardContent
            #endif
        }
        .disabled(presentation.isBusy || presentation.isLoading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("combined-book-progress")
    }

    private var standardContent: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
            header
            if let explanation = presentation.separateExplanation ?? presentation.actions.combinedExplanation {
                Text(explanation)
                    .font(.subheadline)
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
            progress
            actions
        }
        .padding(PrismediaSpacing.extraLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .prismediaPanel()
    }

    private var compactContent: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            HStack(spacing: PrismediaSpacing.small) {
                if let meters = presentation.separateMeters {
                    HStack(spacing: PrismediaSpacing.large) {
                        BookFormatProgressMeter(
                            title: "Reading", systemImage: "book.fill",
                            percent: meters.readingPercent, tint: artworkPrimaryAccent
                        )
                        BookFormatProgressMeter(
                            title: "Listening", systemImage: "headphones",
                            percent: meters.listeningPercent, tint: artworkPrimaryAccent
                        )
                    }
                } else {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                        HStack {
                            Text(presentation.chapterLabel ?? presentation.positionLabel ?? String(localized: "Read & Listen"))
                                .font(.headline)
                            Spacer(minLength: PrismediaSpacing.small)
                            if presentation.percent > 0 {
                                Text("\(presentation.percent)%")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(PrismediaColor.textSecondary)
                            }
                        }
                        if presentation.percent > 0 {
                            ProgressView(value: Double(presentation.percent), total: 100)
                                .tint(artworkPrimaryAccent)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Book progress")
                    .accessibilityValue(progressAccessibilityValue)
                }
                progressOptions
            }
            actions
            if let explanation = presentation.separateExplanation ?? presentation.actions.combinedExplanation {
                Text(explanation)
                    .font(.caption)
                    .foregroundStyle(PrismediaColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .redacted(reason: presentation.isLoading ? .placeholder : [])
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                Text("Your progress")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(PrismediaColor.textSecondary)
                Text("Read & Listen")
                    .font(.title3.bold())
                    .foregroundStyle(PrismediaColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: PrismediaSpacing.small)
            if presentation.isBusy {
                ProgressView()
                    .controlSize(.small)
                    .tint(artworkPrimaryAccent)
                    .accessibilityLabel(
                        presentation.isLoading ? "Loading progress" : "Updating progress"
                    )
            }
            progressOptions
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            if let meters = presentation.separateMeters {
                // A Separate Book keeps each format's own progress; nothing merges them.
                BookFormatProgressMeter(
                    title: "Reading",
                    systemImage: "book.fill",
                    percent: meters.readingPercent,
                    tint: artworkPrimaryAccent
                )
                BookFormatProgressMeter(
                    title: "Listening",
                    systemImage: "headphones",
                    percent: meters.listeningPercent,
                    tint: artworkPrimaryAccent.opacity(PrismediaOpacity.secondaryMeter)
                )
            } else {
                HStack {
                    Label("Overall", systemImage: "book.pages")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PrismediaColor.textPrimary)
                    Spacer(minLength: PrismediaSpacing.large)
                    Text(presentation.isLoading ? "100%" : "\(presentation.percent)%")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textPrimary)
                        .redacted(reason: presentation.isLoading ? .placeholder : [])
                        .frame(minWidth: 48, alignment: .trailing)
                }
                ProgressView(value: Double(presentation.percent), total: 100)
                    .tint(artworkPrimaryAccent)
                    .opacity(presentation.isLoading ? 0 : 1)
                    .overlay {
                        if presentation.isLoading {
                            Capsule()
                                .fill(PrismediaColor.controlFill)
                                .redacted(reason: .placeholder)
                        }
                    }
                    .frame(height: 4)
            }
            Text(presentation.positionLabel ?? "Book position")
                .font(.caption)
                .foregroundStyle(PrismediaColor.textSecondary)
                .lineLimit(2)
                .opacity(
                    presentation.positionLabel == nil && !presentation.isLoading ? 0 : 1
                )
                .redacted(reason: presentation.isLoading ? .placeholder : [])
                .accessibilityHidden(presentation.positionLabel == nil)
            Label(
                presentation.chapterLabel ?? "Current chapter",
                systemImage: "bookmark.fill"
            )
            .font(.caption.weight(.semibold))
            .foregroundStyle(PrismediaColor.textSecondary)
            .lineLimit(2)
            .opacity(
                presentation.chapterLabel == nil && !presentation.isLoading ? 0 : 1
            )
            .redacted(reason: presentation.isLoading ? .placeholder : [])
            .accessibilityHidden(presentation.chapterLabel == nil)
            Label(
                presentation.activitySeconds.map {
                    "\(DurationPresentation.activity($0)) spent with this book"
                } ?? "Book activity",
                systemImage: "timer"
            )
            .font(.caption)
            .foregroundStyle(PrismediaColor.textSecondary)
            .opacity(
                presentation.activitySeconds == nil && !presentation.isLoading ? 0 : 1
            )
            .redacted(reason: presentation.isLoading ? .placeholder : [])
            .accessibilityHidden(presentation.activitySeconds == nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Book progress")
        .accessibilityValue(progressAccessibilityValue)
    }

    private var progressAccessibilityValue: String {
        if presentation.isLoading { return String(localized: "Loading book progress") }
        let amount =
            presentation.separateMeters.map {
                String(localized: "Reading \($0.readingPercent) percent, listening \($0.listeningPercent) percent")
            } ?? String(localized: "\(presentation.percent) percent")
        return presentation.chapterLabel.map { String(localized: "\(amount), current chapter \($0)") } ?? amount
    }

    @ViewBuilder
    private func formatButtons(splitLabels: Bool = false) -> some View {
        PrismediaButton(
            presentation.actions.readingTitle,
            systemImage: splitLabels ? nil : "book.fill",
            form: splitLabels ? .splitLabel : .fill,
            action: onContinueReading
        )
        .accessibilityHint(presentation.actions.readingHint ?? "")
        .accessibilityIdentifier("combined-book-progress.continue-reading")

        PrismediaButton(
            isPlaying ? String(localized: "Pause") : presentation.actions.listeningTitle,
            systemImage: splitLabels ? nil : (isPlaying ? "pause.fill" : "headphones"),
            form: splitLabels ? .splitLabel : .fill,
            action: onContinueListening
        )
        .accessibilityHint(isPlaying ? "Pauses this audiobook" : presentation.actions.listeningHint ?? "")
        .accessibilityIdentifier("combined-book-progress.continue-listening")
    }

    private var actions: some View {
        // Keep the buttons' glass independent when a fold changes their layout.
        VStack(spacing: PrismediaSpacing.small) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: PrismediaSpacing.small) { formatButtons() }
            } else {
                #if os(iOS)
                    // A regular-width window can still put this card in a narrow pane.
                    ViewThatFits(in: .horizontal) {
                        BookFormatButtonRow { formatButtons() }
                        BookFormatButtonRow { formatButtons(splitLabels: true) }
                        VStack(spacing: PrismediaSpacing.small) { formatButtons() }
                    }
                #else
                    HStack(spacing: PrismediaSpacing.small) { formatButtons() }
                #endif
            }

            // A Separate Book resumes each format on its own; only a Linked Book starts both.
            if presentation.isLinked {
                PrismediaButton(
                    presentation.actions.combinedTitle,
                    systemImage: "book.pages",
                    variant: .prominent,
                    form: .fill,
                    primaryTint: artworkPrimaryAccent,
                    action: onContinueCombined
                )
                .disabled(!presentation.actions.isCombinedAvailable)
                .accessibilityHint(
                    presentation.actions.combinedExplanation
                        ?? "Opens the reader and starts the audiobook near the saved Book position"
                )
                .accessibilityIdentifier("combined-book-progress.continue-combined")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var progressOptions: some View {
        Menu {
            Button("Start Over", systemImage: "arrow.counterclockwise", action: onStartOver)
            Button(
                presentation.status == .completed ? "Mark Incomplete" : "Mark Complete",
                systemImage: presentation.status == .completed ? "circle" : "checkmark.circle",
                action: onToggleCompletion
            )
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

#if os(iOS)
    /// Measure both halves using the wider action. Changing Listen to Pause must
    /// not persuade ViewThatFits to squeeze a long reading label into half a row.
    private struct BookFormatButtonRow: Layout {
        private let spacing = PrismediaSpacing.small

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
            let buttonWidth = ideal.map(\.width).max() ?? 0
            let width = proposal.width ?? (2 * buttonWidth + spacing)
            return CGSize(width: width, height: ideal.map(\.height).max() ?? 0)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            let width = max(0, (bounds.width - spacing) / 2)
            for (index, button) in subviews.enumerated() {
                let x = bounds.minX + CGFloat(index) * (width + spacing)
                button.place(
                    at: CGPoint(x: x, y: bounds.midY),
                    anchor: .leading,
                    proposal: ProposedViewSize(width: width, height: bounds.height)
                )
            }
        }
    }
#endif

#if DEBUG
    #Preview("Combined Book Progress") {
        PreviewShell {
            BookCombinedProgressCard(
                presentation: BookCombinedProgressPresentation(
                    progress: EntityProgressCapability(
                        currentEntityID: UUID(), unit: .cfi, index: 5_000, total: 10_000,
                        mode: .paged, completedAt: nil, updatedAt: nil, workIndex: nil,
                        workTotal: nil, location: "Text/chapter-5.xhtml"
                    ),
                    reading: nil,
                    chapterLabel: "Chapter 5: The Long Way Home",
                    activitySeconds: 7_420,
                    isLoading: false,
                    isBusy: false
                ),
                onContinueReading: {}, onContinueListening: {}, onContinueCombined: {},
                onStartOver: {}, onToggleCompletion: {}
            )
            .padding(PrismediaSpacing.extraLarge)
        }
    }

    #Preview("Combined Book Progress · Estimated and Unpaired") {
        PreviewShell {
            BookCombinedProgressCard(
                presentation: BookCombinedProgressPresentation(
                    progress: nil,
                    reading: nil,
                    chapterLabel: "Bonus Interview",
                    activitySeconds: 1_200,
                    isLoading: false,
                    isBusy: false,
                    actions: BookCombinedProgressActions(
                        readingTitle: "Continue Reading ≈",
                        readingHint: "Reading estimated from where you stopped listening.",
                        listeningTitle: "Continue Listening",
                        combinedTitle: "Read & Listen",
                        combinedExplanation: "“Bonus Interview” has no matching ebook chapter.",
                        isCombinedAvailable: false
                    )
                ),
                onContinueReading: {}, onContinueListening: {}, onContinueCombined: {},
                onStartOver: {}, onToggleCompletion: {}
            )
            .padding(PrismediaSpacing.extraLarge)
        }
    }

    #Preview("Combined Book Progress · Separate") {
        PreviewShell {
            BookCombinedProgressCard(
                presentation: BookCombinedProgressPresentation(
                    progress: nil,
                    reading: nil,
                    activitySeconds: 3_600,
                    isLoading: false,
                    isBusy: false,
                    actions: BookCombinedProgressActions(
                        readingTitle: "Continue Reading",
                        listeningTitle: "Continue Listening",
                        combinedTitle: "Read & Listen",
                        isCombinedAvailable: false
                    ),
                    separate: EntitySeparateProgress(
                        reason: .audioUnstructured,
                        readingFraction: 0.42,
                        listeningFraction: 0.12
                    )
                ),
                onContinueReading: {}, onContinueListening: {}, onContinueCombined: {},
                onStartOver: {}, onToggleCompletion: {}
            )
            .padding(PrismediaSpacing.extraLarge)
        }
    }

    #Preview("Combined Book Progress · Separate · Accessibility Type") {
        PreviewShell {
            BookCombinedProgressCard(
                presentation: BookCombinedProgressPresentation(
                    progress: nil,
                    reading: nil,
                    activitySeconds: nil,
                    isLoading: false,
                    isBusy: false,
                    actions: BookCombinedProgressActions(
                        readingTitle: "Start Reading",
                        listeningTitle: "Continue Listening",
                        combinedTitle: "Read & Listen",
                        isCombinedAvailable: false
                    ),
                    separate: EntitySeparateProgress(
                        reason: .noExactPairs,
                        readingFraction: nil,
                        listeningFraction: 0.3
                    )
                ),
                onContinueReading: {}, onContinueListening: {}, onContinueCombined: {},
                onStartOver: {}, onToggleCompletion: {}
            )
            .padding(PrismediaSpacing.extraLarge)
            .dynamicTypeSize(.accessibility2)
        }
    }

    #Preview("Combined Book Progress · Loading") {
        PreviewShell {
            BookCombinedProgressCard(
                presentation: BookCombinedProgressPresentation(
                    progress: nil,
                    reading: nil,
                    activitySeconds: nil,
                    isLoading: true,
                    isBusy: true
                ),
                onContinueReading: {}, onContinueListening: {}, onContinueCombined: {},
                onStartOver: {}, onToggleCompletion: {}
            )
            .padding(PrismediaSpacing.extraLarge)
        }
    }
#endif
