import SwiftUI

#if os(iOS) || os(macOS)
    /// A single day or an imprecise release window in the agenda.
    struct ReleaseCalendarDayPane: View {
        @Environment(\.dynamicTypeSize) private var typeSize
        let title: String
        let events: [ReleaseCalendarEvent]
        let onOpen: (ReleaseCalendarEvent) -> Void
        var onRequest: ((UUID) -> Void)?
        var monitorStates: [UUID: EntityMonitorState] = [:]
        var onMonitor: ((EntityMonitorState) -> Void)?

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                Text(title)
                    .font(.title3.bold())
                    .foregroundStyle(PrismediaColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("release-calendar.day.title")
                if events.isEmpty {
                    Text("No releases on this day.")
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .accessibilityIdentifier("release-calendar.day.empty")
                } else {
                    LazyVGrid(
                        columns: [GridItem(typeSize.isAccessibilitySize ? .flexible() : .adaptive(minimum: 320),
                                           spacing: PrismediaSpacing.medium)],
                        spacing: PrismediaSpacing.small
                    ) {
                        ForEach(events) { event in
                            let state = monitorStates[event.entityID]
                            ReleaseCalendarEventRow(
                                event: event,
                                onOpen: { onOpen(event) },
                                onRequest: requestAction(event),
                                onMonitor: monitorAction(state),
                                isResuming: state?.monitor != nil
                            )
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private func requestAction(_ event: ReleaseCalendarEvent) -> (() -> Void)? {
            guard let onRequest, let id = event.acquisitionID else { return nil }
            return { onRequest(id) }
        }

        private func monitorAction(_ state: EntityMonitorState?) -> (() -> Void)? {
            guard let onMonitor, let state else { return nil }
            let presentation = EntityMonitorPresentation(state: state, isMutating: false, pendingValue: nil)
            guard presentation.isOn == false, presentation.isEnabled else { return nil }
            return { onMonitor(state) }
        }
    }

    #if DEBUG
        #Preview("Release Day Pane") {
            PreviewShell {
                ReleaseCalendarDayPane(
                    title: ReleaseCalendarPreviewFixtures.day.formatted(date: .complete, time: .omitted),
                    events: ReleaseCalendarPreviewFixtures.events,
                    onOpen: { _ in }
                )
                .prismediaScreenBackground()
            }
        }
    #endif
#endif
