import SwiftUI

struct ActivityThumbnail: View {
    @Environment(MusicPlayerController.self) private var player
    @State private var pending = false
    @State private var failed = false
    @State private var confirming = false
    let entry: ActivityEntry
    let service: ContinueService
    var dismissed = false
    var layout: EntityThumbnailLayout = .grid
    var preferredWidth: CGFloat?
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
        if let event = entry.event, !canPlay && !canRead {
            EntityThumbnailNavigationSurface(
                item: item, layout: layout, preferredWidth: preferredWidth,
                previewSubtitle: eventLabel(event), subtitleLineLimit: nil,
                actionHint: actionHint, onPrimaryAction: { _ in open() }
            )
        } else {
            EntityThumbnailNavigationSurface(
                item: item, layout: layout, preferredWidth: preferredWidth,
                previewSubtitle: entry.event.map(eventLabel), subtitleLineLimit: nil,
                actionHint: actionHint, onPrimaryAction: { _ in open() }
            ) {
                Button("Show Details", systemImage: "info.circle") { onNavigate(activity.detailLink) }
                if entry.event == nil {
                    if !dismissed && service.canComplete(item) {
                        Button("Mark Complete", systemImage: "checkmark.circle") { confirming = true }
                    }
                    Button(
                        dismissed ? "Restore to Continue" : "Dismiss from Continue",
                        systemImage: dismissed ? "arrow.uturn.backward" : "minus.circle"
                    ) { update(complete: false) }
                }
            }
            .disabled(pending)
            .confirmationDialog("Mark “\(item.title)” complete?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Mark Complete") { update(complete: true) }
            }
            .alert("Couldn’t Update Continue", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Check your connection or open the title to review its progress.")
            }
        }
    }

    private func update(complete: Bool) {
        guard !pending else { return }
        pending = true
        Task {
            defer { pending = false }
            do {
                if complete {
                    try await service.complete(item)
                } else {
                    try await service.loader.setDismissed(!dismissed, id: item.id)
                }
                onChanged()
                service.dependencies.onEntityMutated()
            } catch {
                failed = true
            }
        }
    }

    private var canRead: Bool {
        !entry.detailOnly && activity.intent == .resumeBook && !item.isWanted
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
        let time = event.occurredAt.formatted(date: .omitted, time: .shortened)
        let verb = "\(time) · \(event.kind == .skipped ? "Skipped" : label)"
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
            ActivityThumbnail(
                entry: ActivityEntry(item: PrismediaPreviewData.book, event: nil),
                service: ContinueService(loader: StatisticsPreviewLoader(), dependencies: .statisticsPreview),
                onNavigate: { _ in }, onChanged: {}
            )
        }
    }
#endif
