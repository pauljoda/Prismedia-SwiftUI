import SwiftUI

#if os(iOS)
    struct AdministrativeHealthRows: View {
        let report: AdministrativeHealthReport
        let date: Date

        var body: some View {
            Section {
                row("API", report.apiStatus(at: date), report.api.checkedAt,
                    report.api.value?.serverVersion.map { "Prismedia \($0.description)" })
                row("Worker", report.workerStatus(at: date), report.worker.checkedAt,
                    report.worker.value.map { worker in
                        let heartbeat = worker.lastSeenAt.map { timestamp($0) } ?? "Never"
                        return "\(worker.status.capitalized) · Last heartbeat \(heartbeat)"
                    })
                row("Database Restore", report.restoreStatus(at: date), report.restore.checkedAt,
                    report.restore.value.map { value in
                        value.restoreFailed ? "Restore failed" : value.restorePending ? "Restore pending" : "No pending restore"
                    })
                row("Database Backups", report.backupStatus(at: date), report.backups.checkedAt,
                    report.backups.value.map { catalog in
                        guard let latest = catalog.backups.max(by: { $0.createdAt < $1.createdAt }) else {
                            return "No backups recorded"
                        }
                        if latest.status == PrismediaContractCodes.DatabaseBackupStatus.failed,
                           let success = catalog.backups.filter({ $0.status == PrismediaContractCodes.DatabaseBackupStatus.completed })
                            .max(by: { $0.createdAt < $1.createdAt }) {
                            return "Latest failed · Last completed \(timestamp(success.completedAt ?? success.createdAt))"
                        }
                        return "\(latest.status.capitalized) · \(timestamp(latest.completedAt ?? latest.createdAt))"
                    })
            } header: {
                HStack {
                    Text("Server Health")
                    Spacer()
                    if let checkedAt = [report.api.checkedAt, report.worker.checkedAt,
                                        report.restore.checkedAt, report.backups.checkedAt].compactMap({ $0 }).max() {
                        Text("Checked \(checkedAt.formatted(date: .omitted, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                DisclosureGroup("Runtime Details") {
                    LabeledContent("Runtime", value: report.api.value?.runtime ?? "Unknown")
                    LabeledContent("Worker ID", value: report.worker.value?.workerID ?? "Unknown")
                    if let seconds = report.worker.value?.staleAfterSeconds {
                        LabeledContent("Heartbeat threshold", value: "\(seconds) seconds")
                    }
                    if let catalog = report.backups.value {
                        LabeledContent("Backup records", value: catalog.backups.count.formatted())
                        LabeledContent("Retention", value: "\(catalog.automaticRetentionDays) days")
                        Text(catalog.backupDirectory).font(.footnote.monospaced()).textSelection(.enabled)
                    }
                    if let issue = report.restore.value?.error { Text(issue).textSelection(.enabled) }
                }
                if report.api.checkedAt != nil || report.worker.checkedAt != nil ||
                    report.restore.checkedAt != nil || report.backups.checkedAt != nil {
                    ShareLink(item: report.supportSummary(at: date)) {
                        FullWidthButtonLabel { Label("Share Summary", systemImage: "square.and.arrow.up") }
                    }
                }
            } footer: {
                Text("The summary includes version, check status and backup count. Paths, identifiers and error details stay private.")
            }
        }

        private func timestamp(_ value: Date) -> String {
            value.formatted(date: Calendar.current.isDate(value, inSameDayAs: date) ? .omitted : .abbreviated, time: .shortened)
        }

        private func row(_ title: String, _ status: AdministrativeHealthStatus, _ checkedAt: Date?, _ detail: String?) -> some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                        Text(title).font(.headline).fixedSize()
                        Spacer(minLength: PrismediaSpacing.small)
                        stateLabel(status).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                        Text(title).font(.headline)
                        stateLabel(status)
                    }
                }
                if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                if status == .stale, let checkedAt {
                    Text("Last checked \(timestamp(checkedAt))").font(.caption).foregroundStyle(.secondary)
                } else if status == .unavailable {
                    Text("Refresh to try again.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, PrismediaSpacing.extraSmall)
        }

        private func stateLabel(_ status: AdministrativeHealthStatus) -> some View {
            HStack(spacing: PrismediaSpacing.extraSmall) {
                Image(systemName: status.symbol).foregroundStyle(status.color)
                Text(status.rawValue).foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.medium))
        }
    }
#endif
