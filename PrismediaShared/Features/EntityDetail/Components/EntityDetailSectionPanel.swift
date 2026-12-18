import SwiftUI

struct EntityDetailSectionPanel: View {
    @Environment(\.videoPlaybackSession) private var videoPlaybackSession
    @Environment(\.artworkPrimaryAccent) private var artworkPrimaryAccent
    @Environment(\.artworkSecondaryText) private var artworkSecondaryText
    let presentation: EntityDetailPresentation
    let section: EntityDetailSectionID
    let horizontalPadding: CGFloat
    let ownerLink: EntityLink?
    let acquisitionService: (any EntityAcquisitionServicing)?
    let requestActivityService: (any RequestActivityServicing)?
    let transcriptSourceLoader: (any EntityTranscriptSourceLoading)?
    let chapterMapping: BookChapterMappingEditorPresentation?
    let onPlayVideoAt: (@MainActor (Double) -> Void)?
    let onAcquisitionMutated: @MainActor () async -> Void
    let onEntityPruned: @MainActor () -> Void
    let onEnterReleaseDate: @MainActor @Sendable () -> Void
    let onSaveChapterMappings: @MainActor ([BookChapterAudioMapping]) async throws -> [BookChapterAudioMapping]

    init(
        presentation: EntityDetailPresentation,
        section: EntityDetailSectionID,
        horizontalPadding: CGFloat,
        ownerLink: EntityLink? = nil,
        acquisitionService: (any EntityAcquisitionServicing)? = nil,
        requestActivityService: (any RequestActivityServicing)? = nil,
        transcriptSourceLoader: (any EntityTranscriptSourceLoading)? = nil,
        chapterMapping: BookChapterMappingEditorPresentation? = nil,
        onPlayVideoAt: (@MainActor (Double) -> Void)? = nil,
        onAcquisitionMutated: @escaping @MainActor () async -> Void = {},
        onEntityPruned: @escaping @MainActor () -> Void = {},
        onEnterReleaseDate: @escaping @MainActor @Sendable () -> Void = {},
        onSaveChapterMappings: @escaping @MainActor ([BookChapterAudioMapping]) async throws
            -> [BookChapterAudioMapping] = { _ in [] }
    ) {
        self.presentation = presentation
        self.section = section
        self.horizontalPadding = horizontalPadding
        self.ownerLink = ownerLink
        self.acquisitionService = acquisitionService
        self.requestActivityService = requestActivityService
        self.transcriptSourceLoader = transcriptSourceLoader
        self.chapterMapping = chapterMapping
        self.onPlayVideoAt = onPlayVideoAt
        self.onAcquisitionMutated = onAcquisitionMutated
        self.onEntityPruned = onEntityPruned
        self.onEnterReleaseDate = onEnterReleaseDate
        self.onSaveChapterMappings = onSaveChapterMappings
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
            switch section {
            case .details:
                detailsContent
            case .metadata:
                EntityDetailMetadataView(items: presentation.metadata)
            case .chapterMapping:
                if let chapterMapping {
                    BookChapterMappingEditor(
                        presentation: chapterMapping,
                        onSave: onSaveChapterMappings
                    )
                    .id("\(presentation.detail.id.uuidString):\(chapterMapping.revision)")
                }
            case .markers:
                markersContent
            case .transcript:
                transcriptContent
            case .acquisition:
                if !managedBookRenditions.isEmpty {
                    EntityManagedBookRenditionsView(renditions: managedBookRenditions)
                }
                if !bothBookRenditionsManaged {
                    EntityAcquisitionPanel(
                        entityID: presentation.detail.id,
                        entityTitle: presentation.detail.title,
                        entityKind: presentation.detail.kind,
                        hasOwnedContent: presentation.detail.hasSourceMedia,
                        canDeleteFiles: canDeleteAcquisitionFiles,
                        childGroups: presentation.detail.childrenByKind,
                        acquisitionService: acquisitionService,
                        requestActivityService: requestActivityService,
                        onMutated: onAcquisitionMutated,
                        onEntityPruned: onEntityPruned,
                        onEnterReleaseDate: onEnterReleaseDate
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, PrismediaSpacing.medium)
        .accessibilityIdentifier("entity-detail.panel.\(section.rawValue)")
    }

    private var canDeleteAcquisitionFiles: Bool {
        #if os(iOS) || os(macOS)
            presentation.detail.capability(EntityFileManagementCapability.self)?.canDeleteFiles == true
        #else
            false
        #endif
    }

    private var managedBookRenditions: [EntityExternalBookRenditionProvenance] {
        guard presentation.detail.kind == .book else { return [] }
        return presentation.detail.capability(EntityExternalLibraryProvenanceCapability.self)?
            .bookRenditions ?? []
    }

    private var bothBookRenditionsManaged: Bool {
        let formats = Set(managedBookRenditions
            .map(EntityManagedBookRenditionPresentation.init)
            .filter(\.isManagerOwned)
            .map(\.provenance.rendition))
        return formats.contains(.ebook) && formats.contains(.audiobook)
    }

    @ViewBuilder
    private var detailsContent: some View {
        if presentation.detail.kind != .collection,
            presentation.detail.relationships.isEmpty,
            EntityDetailReferencedContentPresentation(detail: presentation.detail) == nil
        {
            Text("No related details yet.")
                .foregroundStyle(artworkSecondaryText)
        }

        ForEach(presentation.detail.relationships, id: \.entityDetailGroupID) { group in
            relationshipGroup(group)
                .padding(.bottom, PrismediaSpacing.medium)
                .overlay(alignment: .bottom) {
                    Divider()
                        .overlay(PrismediaColor.borderSubtle)
                }
        }
    }

    @ViewBuilder
    private func relationshipGroup(_ group: EntityGroup) -> some View {
        if group.kind == .tag {
            EntityTags(tags: group.entities, title: group.label)
        } else {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                HStack {
                    sectionTitle(group.label)
                    Spacer()
                    Text(String(group.entities.count))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(artworkSecondaryText)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: relationshipCardSpacing) {
                        ForEach(group.entities) { item in
                            let cardWidth = relationshipCardWidth(for: item)
                            let subtitle = group.kind == .person
                                ? presentation.creditSubtitle(for: item.id)
                                : nil

                            EntityThumbnailNavigationSurface(
                                item: item,
                                layout: .rail,
                                preferredWidth: cardWidth,
                                previewSubtitle: subtitle,
                                subtitleLineLimit: subtitle == nil ? 1 : nil
                            )
                            .frame(width: cardWidth)
                        }
                    }
                    .padding(.vertical, PrismediaSpacing.medium)
                }
                .prismediaFocusSection()
            }
        }
    }

    private var markersContent: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
            ForEach(presentation.markers, id: \.id) { marker in
                Button {
                    if canSeekMarkers {
                        videoPlaybackSession?.activeController?.seek(to: marker.seconds)
                    } else {
                        onPlayVideoAt?(marker.seconds)
                    }
                } label: {
                    Label {
                        HStack {
                            Text(marker.title)
                            Spacer()
                            Text(VideoPlaybackPresentation.clockTime(marker.seconds))
                                .monospacedDigit()
                            if onPlayVideoAt != nil {
                                Image(systemName: "play.fill")
                                    .font(.caption)
                            }
                        }
                    } icon: {
                        Image(systemName: "bookmark.fill")
                            .foregroundStyle(artworkPrimaryAccent)
                    }
                    .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(artworkSecondaryText)
                .disabled(!canSeekMarkers && onPlayVideoAt == nil)
                .accessibilityIdentifier("video-detail.marker.\(marker.id)")
                .accessibilityLabel("\(marker.title), \(VideoPlaybackPresentation.clockTime(marker.seconds))")
                .accessibilityHint(
                    canSeekMarkers
                        ? "Seeks the active video to this marker"
                        : (onPlayVideoAt != nil ? "Plays from this marker" : "Start video playback to seek to this marker")
                )
            }
        }
    }

    private var canSeekMarkers: Bool {
        EntityMarkerSeekPolicy.canSeek(
            resolvedVideoID: PlayableVideoResolver.videoID(in: presentation.detail),
            activeVideoID: videoPlaybackSession?.activeVideoDetail?.id
        )
    }

    private var transcriptContent: some View {
        EntityTranscriptView(
            videoID: resolvedVideoID,
            subtitles: presentation.subtitles,
            sourceLoader: transcriptSourceLoader,
            currentTime: ownedPlaybackController?.currentTime,
            onSeek: ownedPlaybackController.map { controller in
                { @MainActor seconds in controller.seek(to: seconds) }
            } ?? onPlayVideoAt
        )
    }

    private var resolvedVideoID: UUID? {
        PlayableVideoResolver.videoID(in: presentation.detail)
    }

    private var ownedPlaybackController: VideoPlaybackController? {
        guard
            EntityTranscriptSeekPolicy.canSeek(
                ownerLink: ownerLink,
                resolvedVideoID: resolvedVideoID,
                activeOwnerLink: videoPlaybackSession?.activeOwnerLink,
                activeVideoID: videoPlaybackSession?.activeVideoDetail?.id
            )
        else { return nil }
        return videoPlaybackSession?.activeController
    }

    private func sectionTitle(_ value: String) -> some View {
        Text(value)
            .font(.title3.bold())
            .foregroundStyle(PrismediaColor.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private var relationshipCardSpacing: CGFloat {
        #if os(tvOS)
            28
        #else
            12
        #endif
    }

    private var relationshipCardHeight: CGFloat {
        #if os(tvOS)
            250
        #else
            147
        #endif
    }

    private func relationshipCardWidth(for item: EntityThumbnail) -> CGFloat {
        item.thumbnailArtworkPresentation.width(forHeight: relationshipCardHeight)
    }
}

extension EntityGroup {
    fileprivate var entityDetailGroupID: String {
        code ?? "\(kind.rawValue):\(label)"
    }
}

#if DEBUG
    #Preview("Entity Detail Panel") {
        NavigationStack {
            EntityDetailSectionPanel(
                presentation: EntityDetailPresentation(detail: EntityDetailPreviewFixture.detail),
                section: .details,
                horizontalPadding: PrismediaSpacing.extraLarge
            )
        }
        .padding(.vertical)
    }
#endif
