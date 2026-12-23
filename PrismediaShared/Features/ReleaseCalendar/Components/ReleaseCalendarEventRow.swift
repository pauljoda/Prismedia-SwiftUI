import SwiftUI

#if os(iOS) || os(macOS)
    struct ReleaseCalendarEventRow: View {
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        let event: ReleaseCalendarEvent
        let onOpen: () -> Void
        var onRequest: (() -> Void)?
        var onMonitor: (() -> Void)?
        var isResuming = false

        var body: some View {
            HStack(alignment: .center, spacing: PrismediaSpacing.small) {
                Button(action: onOpen) {
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.medium))
                        : AnyLayout(HStackLayout(spacing: PrismediaSpacing.medium))
                    layout {
                        RemotePosterImage(
                            path: event.posterURL, fallbackSeed: event.title,
                            systemImage: event.kind.thumbnailFallbackSystemImage,
                            contentMode: .fit, imageCornerRadius: PrismediaRadius.compact, maxPixelSize: 600
                        )
                        .environment(\.prismediaPaper, .paper(for: event.kind))
                        .frame(width: 56, height: 84)
                        .accessibilityHidden(true)
                        ReleaseCalendarEventSummary(event: event)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens title details")
                if onRequest != nil || onMonitor != nil {
                    PrismediaButton("Release actions", systemImage: "ellipsis", form: .actionIcon, menuContent: {
                        Button("Open Title", systemImage: "arrow.up.forward.square", action: onOpen)
                        if let onRequest {
                            Button("Request Details", systemImage: "paperplane", action: onRequest)
                        }
                        if let onMonitor {
                            Button(isResuming ? "Resume Monitoring" : "Monitor", systemImage: "bell", action: onMonitor)
                        }
                    })
                }
            }
            .padding(PrismediaSpacing.medium)
            .background(PrismediaColor.elevatedContentBackground, in: .rect(cornerRadius: PrismediaRadius.control))
        }
    }

    #if DEBUG
        #Preview("Release Calendar Event") {
            PreviewShell {
                ReleaseCalendarEventRow(event: ReleaseCalendarPreviewFixtures.events[0], onOpen: {}, onRequest: {})
                    .padding()
            }
        }

        #Preview("Release Calendar Event · Largest Text") {
            PreviewShell {
                ReleaseCalendarEventRow(event: ReleaseCalendarPreviewFixtures.longTitleEvent, onOpen: {})
            }
            .environment(\.dynamicTypeSize, .accessibility5)
        }
    #endif
#endif
