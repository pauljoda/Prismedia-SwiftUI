import SwiftUI

struct BookChapterRow: View {
    @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
    @Environment(\.artworkSecondaryText) private var artworkSecondaryText

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let chapter: BookChapterMapping
    let number: Int
    let progressLabel: String?
    let onRead: () -> Void
    let onListen: () -> Void
    /// Opens this chapter in both formats; nil when the Book keeps reading and listening Separate.
    let onCombined: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.small))
                : AnyLayout(HStackLayout(spacing: PrismediaSpacing.medium))
            layout {
                Text(number, format: .number.precision(.integerLength(2)))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(artworkSecondaryText)

                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(chapter.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(PrismediaColor.textPrimary)
                        .multilineTextAlignment(.leading)
                    currentProgress
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if chapter.readTarget == nil, chapter.audioTrack != nil {
                    PrismediaButton(
                        chapter.listeningResume == nil ? "Listen" : "Resume", systemImage: "headphones", action: onListen
                    )
                } else if chapter.audioTrack == nil, chapter.readTarget != nil {
                    PrismediaButton(
                        chapter.readingResume == nil ? "Read" : "Resume", systemImage: "book.pages", action: onRead
                    )
                }
            }
            if chapter.readTarget != nil, chapter.audioTrack != nil {
                actionButtons
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.vertical, PrismediaSpacing.medium)
        .padding(.horizontal, PrismediaSpacing.large)
        .padding(.leading, CGFloat(min(chapter.depth, 3)) * PrismediaSpacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if chapter.isCurrentProgress {
                artworkPrimaryAccent.opacity(PrismediaOpacity.backdropSpectrum)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("entity-detail.book-chapter.\(chapter.id)")
    }

    @ViewBuilder
    private var currentProgress: some View {
        if chapter.isCurrentProgress {
            Label(
                progressLabel ?? "Current position",
                systemImage: "bookmark.fill"
            )
            .font(.caption.weight(.semibold))
            .foregroundStyle(artworkPrimaryAccent)
            .lineLimit(2)
        }
    }

    private var actionButtons: some View {
        HStack(spacing: PrismediaSpacing.extraSmall) {
            if chapter.readTarget != nil {
                actionButton(
                    title: chapter.readingResume == nil ? "Read" : "Resume Reading",
                    systemImage: "book.pages",
                    hint: "Opens this chapter in the native reader",
                    action: onRead
                )
            }
            if chapter.audioTrack != nil {
                actionButton(
                    title: chapter.listeningResume == nil ? "Listen" : "Resume Listening",
                    systemImage: "headphones",
                    hint: "Plays this audiobook chapter",
                    action: onListen
                )
            }
            if let onCombined, case .some(.epub) = chapter.readTarget, chapter.audioTrack != nil {
                actionButton(
                    title: "Combined",
                    systemImage: "square.2.layers.3d",
                    hint: "Opens this chapter and starts its companion audiobook chapter",
                    action: onCombined
                )
            }
        }
    }

    private func actionButton(
        title: String,
        systemImage: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .frame(
            minWidth: PrismediaLayout.minimumHitTarget,
            minHeight: PrismediaLayout.minimumHitTarget
        )
        .contentShape(.rect)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}

#if DEBUG
    #Preview("Book Chapter Row · Combined") {
        BookChapterRow(
            chapter: BookChapterMapping(
                id: "chapter-7",
                title: "Chapter 7: The Long Way Home",
                order: 6,
                depth: 0,
                readTarget: .epub(location: "Text/chapter-7.xhtml"),
                audioTrack: MusicTrack(
                    id: UUID(uuidString: "77777777-7777-7777-7777-777777777777")!,
                    title: "Chapter 7"
                ),
                isCurrentProgress: true
            ),
            number: 7,
            progressLabel: "42% read",
            onRead: {},
            onListen: {},
            onCombined: {}
        )
        .background(PrismediaBackdrop())
        .preferredColorScheme(.dark)
    }
#endif
