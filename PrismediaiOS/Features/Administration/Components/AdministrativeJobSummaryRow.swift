import SwiftUI

#if os(iOS)
    struct AdministrativeJobSummaryRow: View {
        let job: AdministrativeJobRun
        var unread = false
        var showsChevron = true

        var body: some View {
            HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                Image(systemName: symbol)
                    .foregroundStyle(failed ? PrismediaColor.warning : PrismediaColor.textSecondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                    Text(job.targetLabel ?? job.jobTitle)
                        .font(.headline)
                    if job.targetLabel != nil {
                        Text(job.jobTitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if let message = job.message, !message.isEmpty {
                        Text(message).font(.subheadline)
                            .foregroundStyle(failed ? PrismediaColor.warning : PrismediaColor.textSecondary)
                    }
                    HStack {
                        Text(job.status.capitalized)
                        if let end = job.finishedAt {
                            let seconds = max(0, end.timeIntervalSince(job.startedAt ?? job.createdAt))
                            Text(Duration.seconds(seconds).formatted(.time(pattern: .hourMinuteSecond)))
                        } else if job.isCancellable {
                            Text(job.startedAt ?? job.createdAt, style: .timer)
                        }
                        Spacer(minLength: 0)
                        if AdministrativeJobFilter.active.matches(job) { Text("\(job.progress)%") }
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    if AdministrativeJobFilter.active.matches(job) {
                        ProgressView(value: min(1, max(0, Double(job.progress) / 100)))
                            .accessibilityLabel("Progress")
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsChevron {
                    Image(systemName: unread ? "circle.fill" : "chevron.right")
                        .font(.caption).foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, PrismediaSpacing.small)
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
        }

        private var failed: Bool { AdministrativeJobFilter.failed.matches(job) }

        private var symbol: String {
            if failed { return "exclamationmark.triangle" }
            if AdministrativeJobFilter.active.matches(job) { return "arrow.triangle.2.circlepath" }
            if job.isCancellable { return "clock" }
            return job.status == PrismediaContractCodes.JobRunStatus.completed ? "checkmark.circle" : "minus.circle"
        }
    }
#endif
