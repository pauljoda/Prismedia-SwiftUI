import SwiftUI

struct BookChapterRow: View {
    @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
    @Environment(\.artworkSecondaryText) private var artworkSecondaryText

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let chapter: BookChapterMapping
    let number: Int
    var numberDigits = 2
    let progressLabel: String?
    let onRead: () -> Void
    let onListen: () -> Void
    /// Opens this chapter in both formats; nil when the Book keeps reading and listening Separate.
    let onCombined: (() -> Void)?

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: PrismediaSpacing.small))
            : AnyLayout(HStackLayout(spacing: PrismediaSpacing.small))
        layout {
            HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
                Text(number, format: .number.grouping(.never).precision(.integerLength(numberDigits)))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(artworkSecondaryText)
                    .fixedSize()

                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(chapter.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(PrismediaColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    currentProgress
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            actionButtons.fixedSize()
        }
        .padding(.vertical, PrismediaSpacing.small)
        .padding(.horizontal, PrismediaSpacing.large)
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
                    title: "Read and Listen",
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
        PrismediaButton(title, systemImage: systemImage, form: .compactIcon, action: action)
            .frame(
                minWidth: PrismediaLayout.minimumHitTarget,
                minHeight: PrismediaLayout.minimumHitTarget
            )
            .contentShape(.rect)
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
