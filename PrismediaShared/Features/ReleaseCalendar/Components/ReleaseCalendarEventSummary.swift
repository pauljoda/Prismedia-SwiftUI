import SwiftUI

#if os(iOS) || os(macOS)
    struct ReleaseCalendarEventSummary: View {
        let event: ReleaseCalendarEvent

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.extraSmall) {
                    Image(systemName: SearchHubKindCatalog.systemImage(for: event.kind))
                        .foregroundStyle(PrismediaColor.entityAccent(for: event.kind))
                        .accessibilityLabel(event.kind.displayLabel)
                    Text(event.dateType.displayName)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(PrismediaColor.textSecondary)
                Text(ReleaseCalendarPresentationPolicy.title(for: event))
                    .font(.headline)
                    .foregroundStyle(PrismediaColor.textPrimary)
                status
                    .font(.caption.weight(.medium))
                    .foregroundStyle(PrismediaColor.textSecondary)
                if event.showsSearchGate {
                    Label(searchGateLabel, systemImage: "magnifyingglass")
                        .font(.caption)
                        .foregroundStyle(event.isSearchEligible == true ? PrismediaColor.success : PrismediaColor.warning)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }

        @ViewBuilder
        private var status: some View {
            if event.hasSourceMedia == true {
                Label("In Library", systemImage: "checkmark.circle")
                    .foregroundStyle(PrismediaColor.success)
            } else if let value = event.acquisitionStatus {
                let presentation = AcquisitionStatusPresentationPolicy.presentation(for: value)
                HStack(spacing: PrismediaSpacing.extraSmall) {
                    Label(presentation.label, systemImage: presentation.systemImage)
                    if event.monitorID != nil && event.awaitingSearch {
                        Image(systemName: "bell").accessibilityLabel("Monitored")
                    }
                }
            } else if event.monitorID != nil {
                Label("Monitored", systemImage: "bell")
            } else {
                Label("Requested", systemImage: "paperplane")
            }
        }

        private var searchGateLabel: String {
            if event.isSearchEligible == true { return "Search ready" }
            if let searchNotBefore = event.searchNotBefore,
                let date = ReleaseCalendarDatePolicy.date(from: searchNotBefore)
            {
                return "Search from \(date.formatted(date: .abbreviated, time: .omitted))"
            }
            return "Search date pending"
        }
    }
#endif

#if DEBUG && (os(iOS) || os(macOS))
    #Preview("Release Summary · Long Title") {
        ReleaseCalendarEventSummary(event: ReleaseCalendarPreviewFixtures.longTitleEvent)
            .padding()
            .environment(\.dynamicTypeSize, .accessibility5)
    }
#endif
