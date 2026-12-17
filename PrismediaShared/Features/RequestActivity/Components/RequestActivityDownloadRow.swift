import SwiftUI

#if os(iOS) || os(macOS)
    struct RequestActivityDownloadRow: View {
        let item: RequestActivityDownload
        let isActing: Bool
        let imageURL: URL?
        let onPrimaryAction: (RequestActivityDownload) -> Void
        let onManage: (RequestActivityDownload) -> Void
        let onOpenEntity: (RequestActivityDownload) -> Void
        let onRemove: (RequestActivityDownload) -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                    Button {
                        onManage(item)
                    } label: {
                        HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                            artwork
                            VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
                                heading
                                status
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .disabled(isActing || isLocked)
                    .accessibilityHint("Manage this download")
                    if !isLocked { actions }
                }
                progress
                telemetry
                if item.status == .failed || item.status == .manualImportRequired {
                    PrismediaButton("Review Recovery", systemImage: "arrow.clockwise.circle") {
                        onManage(item)
                    }
                    .disabled(isActing)
                } else if let primary, primary != .view {
                    PrismediaButton(primary.title, systemImage: primary.systemImage) {
                        onPrimaryAction(item)
                    }
                    .disabled(isActing)
                    .accessibilityIdentifier("request-activity.download.primary")
                }
            }
            .padding(.vertical, PrismediaSpacing.extraSmall)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("request-activity.download.\(item.id.uuidString)")
        }

        private var artwork: some View {
            AsyncImage(url: imageURL) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    Image(systemName: item.kind.thumbnailFallbackSystemImage)
                        .resizable()
                        .scaledToFit()
                        .padding(PrismediaSpacing.medium)
                        .foregroundStyle(PrismediaColor.entityAccent(for: item.kind))
                }
            }
            .frame(width: 58, height: item.kind.prefersWideThumbnail ? 42 : 78)
            .background(PrismediaColor.controlFill)
            .compositingGroup()
            .clipShape(.rect(cornerRadius: PrismediaRadius.compact))
            .accessibilityHidden(true)
        }

        private var heading: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(PrismediaColor.textPrimary)
                Text([item.kind.displayLabel, subtitle].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(PrismediaColor.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }

        private var status: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                Label(
                    RequestActivityStatusPolicy.label(for: item.status),
                    systemImage: RequestActivityStatusPolicy.systemImage(for: item.status)
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(RequestActivityStatusPolicy.tone(for: item.status).foregroundStyle)
                if let description = RequestActivityStatusPolicy.description(
                    for: item.status,
                    message: item.statusMessage
                ) {
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
            }
        }

        @ViewBuilder
        private var progress: some View {
            if RequestActivityStatusPolicy.showsDeterminateProgress(item.status), let value = item.progress {
                let fraction = min(max(value, 0), 1)
                HStack(spacing: PrismediaSpacing.medium) {
                    ProgressView(value: fraction).accessibilityLabel("Download progress")
                    Text(fraction, format: .percent.precision(.fractionLength(0)))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .accessibilityHidden(true)
                }
            } else if RequestActivityStatusPolicy.shouldPoll(item.status) {
                ProgressView().controlSize(.small).accessibilityLabel("Activity in progress")
            }
        }

        @ViewBuilder
        private var telemetry: some View {
            let parts = [item.clientName].compactMap { $0 } + telemetryParts
            if !parts.isEmpty {
                Text(parts.joined(separator: " · "))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        private var isLocked: Bool {
            RequestActivityStatusPolicy.isTransitionLocked(item.status)
        }

        private var primary: RequestActivityPrimaryAction? {
            RequestActivityStatusPolicy.primaryAction(for: item.status, hasEntity: item.entityID != nil)
        }

        private var actions: some View {
            PrismediaButton("Download Options", systemImage: "ellipsis", form: .compactIcon) {
                Button("Manage Download", systemImage: "slider.horizontal.3") { onManage(item) }
                if item.entityID != nil {
                    Button("Open in Library", systemImage: "arrow.up.right.square") { onOpenEntity(item) }
                }
                Button("Remove", systemImage: "trash", role: .destructive) { onRemove(item) }
            }
            .disabled(isActing)
        }

        private var subtitle: String? {
            let creator =
                item.kind == .video || item.kind == .videoSeason || item.kind == .videoSeries
                ? item.series ?? item.author
                : item.author ?? item.series
            guard let year = item.year else { return creator }
            return creator.map { "\($0) (\(year))" } ?? "(\(year))"
        }

        private var telemetryParts: [String] {
            var parts: [String] = []
            if let speed = item.downloadSpeedBytesPerSecond, speed > 0 {
                parts.append(RequestActivityFormatting.speed(speed))
            }
            if let total = item.totalSizeBytes, total > 0 {
                if let progress = item.progress {
                    parts.append(
                        "\(RequestActivityFormatting.bytes(Int64(Double(total) * min(max(progress, 0), 1)))) / \(RequestActivityFormatting.bytes(total))"
                    )
                } else {
                    parts.append(RequestActivityFormatting.bytes(total))
                }
            }
            if let eta = item.etaSeconds, eta > 0 {
                parts.append("ETA \(RequestActivityFormatting.eta(eta))")
            }
            if !RequestActivityStatusPolicy.showsDeterminateProgress(item.status), let state = item.transferState {
                parts.append(state)
            }
            return parts
        }
    }

    #if DEBUG
        #Preview("Request Activity Download") {
            RequestActivityDownloadRow(
                item: RequestActivityPreviewFixtures.download,
                isActing: false,
                imageURL: nil,
                onPrimaryAction: { _ in },
                onManage: { _ in },
                onOpenEntity: { _ in },
                onRemove: { _ in }
            )
            .padding()
        }
    #endif
#endif
