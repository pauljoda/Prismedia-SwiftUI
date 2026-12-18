import SwiftUI

#if os(iOS)
    struct AdministrativeHealthOverview: View {
        @Environment(\.dynamicTypeSize) private var typeSize
        let report: AdministrativeHealthReport
        let open: () -> Void

        var body: some View {
            TimelineView(.periodic(from: .now, by: 10)) { context in
                let now = context.date
                Button(action: open) {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                        HStack(alignment: .firstTextBaseline) {
                            Label("Server Health", systemImage: "waveform.path.ecg")
                                .font(.title3.bold())
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        if typeSize.isAccessibilitySize {
                            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                                indicators(at: now)
                            }
                        } else {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: PrismediaSpacing.large) { indicators(at: now) }
                                    .fixedSize(horizontal: true, vertical: false)
                                Grid(alignment: .leading, horizontalSpacing: PrismediaSpacing.large,
                                     verticalSpacing: PrismediaSpacing.small) {
                                    GridRow {
                                        indicator("API", report.apiStatus(at: now))
                                        indicator("Worker", report.workerStatus(at: now))
                                    }
                                    GridRow {
                                        indicator("Restore", report.restoreStatus(at: now))
                                        indicator("Backups", report.backupStatus(at: now))
                                    }
                                }
                            }
                        }
                        if report.statuses(at: now).contains(.stale) {
                            Text("Open to refresh server health").font(.caption).foregroundStyle(.secondary)
                        } else if let version = report.api.value?.serverVersion {
                            Text("Prismedia \(version.description) · View diagnostics")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(PrismediaSpacing.large)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .prismediaPanel()
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("administration.settings.section.diagnostics")
            }
        }

        @ViewBuilder private func indicators(at now: Date) -> some View {
            indicator("API", report.apiStatus(at: now))
            indicator("Worker", report.workerStatus(at: now))
            indicator("Restore", report.restoreStatus(at: now))
            indicator("Backups", report.backupStatus(at: now))
        }

        private func indicator(_ title: String, _ status: AdministrativeHealthStatus) -> some View {
            Label {
                Text(title)
            } icon: {
                Image(systemName: status.symbol).foregroundStyle(status.color)
            }
            .font(.subheadline.weight(.medium))
            .accessibilityLabel("\(title), \(status.rawValue)")
        }
    }
#endif
