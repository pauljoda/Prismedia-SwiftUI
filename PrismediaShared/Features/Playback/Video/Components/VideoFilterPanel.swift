import SwiftUI

/// The inspector owns its pane. Keep comparison and transport in reach even
/// when the adjustment list scrolls on a short display.
struct VideoFilterPanel: View {
    let controller: VideoPlaybackController
    @Bindable var session: VisualFilterSession

    var body: some View {
        VStack(spacing: 0) {
            header
            if let failure = session.failure {
                Text(failure).font(.caption)
            }
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                    if session.restoring {
                        Text("Save to remove these settings").font(.caption)
                    } else if let source = session.state?.effective {
                        Text(session.state?.own == nil ? "Inherited from \(source.title)" : source.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    VisualAdjustmentControls(values: $session.draft)
                    HStack {
                        Button("Reset") { session.draft = .neutral }
                        Spacer()
                        if session.state?.own != nil {
                            Button(session.state?.inherited == nil ? "Remove Settings" : "Use Parent") {
                                session.restore()
                            }
                        }
                    }
                }
                .disabled(session.isSaving)
                .padding(.vertical, PrismediaSpacing.medium)
                .padding(.horizontal, PrismediaSpacing.extraSmall)
            }
            .scrollBounceBehavior(.basedOnSize)
            Divider()
            playback
                .padding(.top, PrismediaSpacing.small)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .buttonStyle(.glass)
        .padding(PrismediaSpacing.large)
        .background(PrismediaColor.groupedContentBackground)
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("video-player.filter-editor")
    }

    private var header: some View {
        HStack(spacing: PrismediaSpacing.medium) {
            PrismediaToolbarActionButton("Cancel", systemImage: "xmark", action: session.cancel)
            Spacer(minLength: 0)
            Toggle("Picture", isOn: Binding(
                get: { !session.showingOriginal },
                set: { session.showingOriginal = !$0 }
            ))
            .toggleStyle(.switch)
            .font(.headline)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityLabel("Apply Picture Settings")
            .accessibilityHint("Turn off to compare with the original.")
            Spacer(minLength: 0)
            if session.isSaving {
                ProgressView()
            } else {
                PrismediaToolbarActionButton("Save", systemImage: "checkmark") {
                    Task { await session.save() }
                }
                .buttonStyle(.glassProminent)
                .disabled(!session.changed)
            }
        }
        .disabled(session.isSaving)
        .labelStyle(.titleOnly)
        .padding(.bottom, PrismediaSpacing.medium)
    }

    private var playback: some View {
        HStack(spacing: PrismediaSpacing.medium) {
            #if os(tvOS)
                Button("Back 10 Seconds", systemImage: "gobackward.10") { controller.skip(by: -10) }
            #endif
            Button(
                controller.isPlaying ? "Pause" : "Play",
                systemImage: controller.isPlaying ? "pause.fill" : "play.fill",
                action: controller.togglePlayback
            )
            #if os(tvOS)
                Button("Forward 10 Seconds", systemImage: "goforward.10") { controller.skip(by: 10) }
                Spacer(minLength: 0)
            #else
                VideoPlaybackTimeline(controller: controller)
            #endif
            Text(VideoPlaybackPresentation.clockTime(controller.currentTime))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .labelStyle(.iconOnly)
    }
}

#if DEBUG
    #Preview("Player picture settings") {
        let controller = VideoPlaybackController(videoID: UUID(), service: VideoPlaybackPreviewService())
        VideoFilterPanel(controller: controller, session: controller.visualFilter)
    }
#endif
