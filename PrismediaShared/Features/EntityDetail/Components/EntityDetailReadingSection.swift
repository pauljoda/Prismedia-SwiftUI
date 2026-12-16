import SwiftUI

/// Reading progress presentation with no service discovery or owned state.
/// The page supplies the value state and actions at the feature boundary.
struct EntityDetailReadingSection: View {
    @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
    @Environment(\.artworkSecondaryText) private var artworkSecondaryText
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    let state: EntityDetailReadingState
    let horizontalPadding: CGFloat
    let onResume: () -> Void
    let onStartOver: () -> Void
    let onToggleCompletion: (MediaProgressStatus) -> Void
    let onRetry: () -> Void
    let onDismissError: () -> Void

    @ViewBuilder
    var body: some View {
        switch state.phase {
        case .idle:
            EmptyView()
        case .loading:
            loadingContent
        case .failure(let message):
            failureContent(message)
        case .content, .comicContainer:
            progressContent(state.progressPresentation)
        case .singleFile:
            progressContent(state.progressPresentation, isSingleFile: true)
        }
    }

    private var loadingContent: some View {
        HStack(spacing: PrismediaSpacing.medium) {
            ProgressView()
                .tint(artworkPrimaryAccent)
            Text("Loading reading progress…")
                .font(.subheadline)
                .foregroundStyle(artworkSecondaryText)
        }
        .padding(PrismediaSpacing.extraLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .prismediaPanel()
        .padding(.horizontal, horizontalPadding)
        .accessibilityIdentifier("entity-detail.reading-progress.loading")
    }

    private func failureContent(_ message: String) -> some View {
        ContentUnavailableView {
            Label("Couldn’t Load Reading Progress", systemImage: "book.closed")
        } description: {
            Text(message)
        } actions: {
            PrismediaButton("Try Again", variant: .prominent, action: onRetry)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
        .prismediaPanel()
        .padding(.horizontal, horizontalPadding)
        .accessibilityIdentifier("entity-detail.reading-progress.failure")
    }

    @ViewBuilder
    private func progressContent(_ progress: ReadingProgressPresentation?, isSingleFile: Bool = false) -> some View {
        #if os(iOS)
            if isSingleFile, progress == nil, horizontalSizeClass == .compact {
                PrismediaButton(
                    "Read",
                    systemImage: "book.fill",
                    variant: .prominent,
                    form: .fill,
                    primaryTint: artworkPrimaryAccent,
                    action: onResume
                )
                .disabled(state.isMutating)
                .padding(.horizontal, horizontalPadding)
                .accessibilityIdentifier("entity-detail.action.read")
            }
        #endif
        if progress != nil || state.errorMessage != nil {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                if let errorMessage = state.errorMessage {
                    MediaProgressErrorBanner(
                        message: errorMessage,
                        textColor: artworkSecondaryText,
                        accessibilityIdentifier: "entity-detail.reading-progress.error",
                        onDismiss: onDismissError
                    )
                }

                if let progress {
                    MediaProgressCard(
                        presentation: MediaProgressCardPresentation(
                            readingProgress: progress,
                            isBusy: state.isMutating
                        ),
                        onResume: onResume,
                        onStartOver: onStartOver,
                        onToggleCompletion: { onToggleCompletion(progress.status) },
                        isComic: state.isComic,
                        isSingleFile: isSingleFile
                    )
                }
            }
            .padding(.horizontal, horizontalPadding)
            .accessibilityIdentifier("entity-detail.reading-progress")
        }
    }

    #if DEBUG
        fileprivate static let previewManifest = ComicReaderPreviewData.manifest

        fileprivate static let previewEPUB = EntityDetail(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            kind: .book,
            title: "The Quiet Frequency",
            parentEntityID: nil,
            sortOrder: nil,
            hasSourceMedia: true,
            capabilities: [
                .bookMetadata(.init(bookType: "novel", format: .epub)),
                .progress(
                    EntityProgressCapability(
                        currentEntityID: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
                        unit: .cfi,
                        index: 4_250,
                        total: 10_000,
                        mode: .scrolled,
                        completedAt: nil,
                        updatedAt: nil,
                        workIndex: nil,
                        workTotal: nil,
                        location: "epubcfi(/6/4!/4/2/2:14)"
                    )
                )
            ],
            childrenByKind: [],
            relationships: []
        )

        fileprivate static func previewState(
            _ outcome: EntityDetailReadingLoadOutcome,
            mutationError: String? = nil
        ) -> EntityDetailReadingState {
            var state = EntityDetailReadingState()
            let request = state.beginLoad(entityID: previewManifest.bookID)
            state.finishLoad(outcome, request: request)
            if let mutationError, let mutation = state.beginMutation() {
                state.finishMutation(.failure(mutationError), request: mutation)
            }
            return state
        }

        fileprivate static var previewLoadingState: EntityDetailReadingState {
            var state = EntityDetailReadingState()
            state.beginLoad(entityID: previewManifest.bookID)
            return state
        }
    #endif
}

#if DEBUG
    #Preview("Reading · Content Error · Dark") {
        PreviewShell {
            EntityDetailReadingSection(
                state: EntityDetailReadingSection.previewState(
                    .content(EntityDetailReadingSection.previewManifest),
                    mutationError: "The server is unavailable."
                ),
                horizontalPadding: PrismediaSpacing.extraLarge,
                onResume: {},
                onStartOver: {},
                onToggleCompletion: { _ in },
                onRetry: {},
                onDismissError: {}
            )
            .padding(.vertical)
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Reading · EPUB Progress") {
        PreviewShell {
            EntityDetailReadingSection(
                state: EntityDetailReadingSection.previewState(
                    .singleFile(EntityDetailReadingSection.previewEPUB)
                ),
                horizontalPadding: PrismediaSpacing.extraLarge,
                onResume: {},
                onStartOver: {},
                onToggleCompletion: { _ in },
                onRetry: {},
                onDismissError: {}
            )
            .padding(.vertical)
        }
    }

    #Preview("Reading · Loading") {
        PreviewShell {
            EntityDetailReadingSection(
                state: EntityDetailReadingSection.previewLoadingState,
                horizontalPadding: PrismediaSpacing.extraLarge,
                onResume: {},
                onStartOver: {},
                onToggleCompletion: { _ in },
                onRetry: {},
                onDismissError: {}
            )
            .padding(.vertical)
        }
    }

    #Preview("Reading · Failure · Accessibility") {
        PreviewShell {
            EntityDetailReadingSection(
                state: EntityDetailReadingSection.previewState(
                    .failure("The server is unavailable.")
                ),
                horizontalPadding: PrismediaSpacing.extraLarge,
                onResume: {},
                onStartOver: {},
                onToggleCompletion: { _ in },
                onRetry: {},
                onDismissError: {}
            )
            .padding(.vertical)
        }
        .environment(\.dynamicTypeSize, .accessibility3)
    }
#endif
