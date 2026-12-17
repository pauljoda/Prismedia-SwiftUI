import SwiftUI

#if os(iOS) || os(macOS)
    struct RequestActivityDownloadFilters: View {
        @Binding var status: RequestActivityStatusFilter
        @Binding var kind: EntityKind?
        @Binding var sort: RequestActivitySort

        let availableKinds: [EntityKind]

        var items: [RequestActivityDownload] = []

        var body: some View {
            HStack(spacing: PrismediaSpacing.medium) {
                Menu {
                    Picker("Status", selection: $status) {
                        ForEach(RequestActivityStatusFilter.allCases) { filter in
                            let count = items.count { filter.matches($0.status) }
                            Text("\(filter.title) (\(count))").tag(filter)
                        }
                    }
                    Picker("Media Type", selection: $kind) {
                        Text("All Types").tag(nil as EntityKind?)
                        ForEach(availableKinds) { option in
                            Text(option.displayLabel).tag(option as EntityKind?)
                        }
                    }
                    if kind != nil || status != .all {
                        Button("Clear Filters", systemImage: "xmark.circle") {
                            kind = nil
                            status = .all
                        }
                    }
                } label: {
                    Label(summary, systemImage: "line.3.horizontal.decrease")
                        .frame(maxWidth: .infinity, minHeight: PrismediaLayout.minimumHitTarget, alignment: .leading)
                        .contentShape(.rect)
                }

                Menu {
                    Picker("Sort by", selection: $sort) {
                        ForEach(RequestActivitySort.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                } label: {
                    Label(sort.title, systemImage: "arrow.up.arrow.down")
                        .frame(minHeight: PrismediaLayout.minimumHitTarget)
                }
            }
            .buttonStyle(.plain)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(PrismediaColor.textSecondary)
            .accessibilityIdentifier("request-activity.filters")
        }

        private var summary: String {
            let filtered = items.filter { status.matches($0.status) && (kind == nil || $0.kind == kind) }
            return [kind?.displayLabel, status.title, filtered.count.formatted()]
                .compactMap { $0 }.joined(separator: " · ")
        }
    }

    #if DEBUG
        #Preview("Request Activity Download Filters") {
            List {
                RequestActivityDownloadFilters(
                    status: .constant(.all),
                    kind: .constant(nil),
                    sort: .constant(.updatedNewest),
                    availableKinds: [.book, .movie, .audioTrack]
                )
            }
        }
    #endif
#endif
