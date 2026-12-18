import SwiftUI

struct ActivityRow: View {
    @Environment(MusicPlayerController.self) private var player
    @Environment(\.dynamicTypeSize) private var typeSize
    let entry: ActivityEntry
    let service: ContinueService
    var dismissed = false
    let onNavigate: (EntityLink) -> Void
    let onChanged: () -> Void

    private var item: EntityThumbnail { entry.item }
    private var activity: DashboardActivity { DashboardActivity(item: item) }
    private var isSeries: Bool { item.kind == .videoSeries || item.kind == .videoSeason }
    private var canPlay: Bool {
        !entry.detailOnly && !item.isWanted && (MusicEntityProjection.canQueue(item) || isSeries ||
            (activity.intent == .playback && item.sourceMediaAvailability != false))
    }

    var body: some View {
        HStack(spacing: PrismediaSpacing.small) {
            Button {
                open()
            } label: {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.small))
                    : AnyLayout(HStackLayout(spacing: PrismediaSpacing.medium))
                layout {
                    DashboardActivityArtwork(item: item, height: PrismediaLayout.activityArtworkHeight)
                        .frame(width: PrismediaLayout.activityArtworkHeight)
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                        HStack(spacing: PrismediaSpacing.extraSmall) {
                            Image(systemName: canPlay ? "play.fill" : symbol)
                                .accessibilityHidden(true)
                                .foregroundStyle(PrismediaColor.entityAccent(for: item.kind))
                            Text(item.kind.displayLabel)
                            if let event = entry.event {
                                Text("·")
                                Text(event.occurredAt, style: .time)
                            }
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        Text(item.title).font(PrismediaTypography.subsectionTitle)
                        if let event = entry.event {
                            Text(eventLabel(event)).font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            if !activity.subtitle.isEmpty {
                                Text(activity.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            DashboardActivityMeter(activity: activity)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint(actionHint)

            if entry.event != nil {
                if !entry.detailOnly && (canPlay || canRead) {
                    PrismediaButton("Show Details", systemImage: "info.circle", form: .actionIcon) {
                        onNavigate(activity.detailLink)
                    }
                }
            } else {
                ContinueMenu(item: item, dismissed: dismissed, service: service, onChanged: onChanged) {
                    onNavigate(activity.detailLink)
                }
            }
        }
        .padding(PrismediaSpacing.medium)
        .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
    }

    private var canRead: Bool {
        !entry.detailOnly && activity.intent == .resumeBook && !item.isWanted
    }

    private var symbol: String {
        canRead ? activity.symbol : "chevron.forward"
    }

    private var actionHint: String {
        if canPlay {
            if item.isFinished { return "Play Again" }
            return item.isInProgress || (item.resumeSeconds ?? 0) > 0 ? "Resume" : "Play"
        }
        if canRead {
            if item.isInProgress { return activity.buttonTitle }
            return activity.isListening ? "Listen" : "Read"
        }
        return "Show Details"
    }

    private func eventLabel(_ event: ConsumptionStatisticsEvent) -> String {
        let label = StatisticsEventFilter.allCases.first { $0.kind == event.kind }?.rawValue ?? "Activity"
        let verb = event.kind == .skipped ? "Skipped" : label
        if event.kind != .completed, let position = event.positionSeconds, position > 0 {
            return "\(verb) · \(VideoPlaybackPresentation.clockTime(position))"
        }
        guard let subtitle = item.subtitle, !subtitle.isEmpty else { return verb }
        return "\(verb) · \(subtitle)"
    }

    private func open() {
        if entry.detailOnly {
            onNavigate(EntityLink(entityID: item.id, kind: item.kind))
        } else if MusicEntityProjection.canQueue(item) {
            player.play(
                tracks: [MusicTrack(thumbnail: item)], queueMode: .ordered,
                startSeconds: item.isFinished ? 0 : item.resumeSeconds ?? 0
            )
        } else if isSeries && canPlay {
            let resolver = VideoContainerProgressService(loader: service.dependencies.detailLoader, mutator: nil)
            Task {
                let detail = try? await service.dependencies.detailLoader.loadEntity(id: item.id)
                if let detail, let episode = try? await resolver.loadProgressEpisode(for: detail),
                    let link = VideoProgressPlaybackRoute.link(for: episode) {
                    onNavigate(link)
                } else {
                    onNavigate(activity.detailLink)
                }
            }
        } else if canPlay || canRead {
            onNavigate(activity.resumeLink)
        } else {
            onNavigate(activity.detailLink)
        }
    }
}

#if DEBUG
    #Preview("Continue") {
        PreviewShell(signedIn: true) {
            ActivityRow(
                entry: ActivityEntry(item: PrismediaPreviewData.book, event: nil),
                service: ContinueService(loader: StatisticsPreviewLoader(), dependencies: .statisticsPreview),
                onNavigate: { _ in }, onChanged: {}
            )
        }
    }
#endif
