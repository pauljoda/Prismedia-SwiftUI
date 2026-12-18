import SwiftUI

struct AccountSessionRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let session: AccountSession
    let isWorking: Bool
    let onRevoke: () -> Void

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.small))
            : AnyLayout(HStackLayout(spacing: PrismediaSpacing.medium))
        layout {
            HStack(alignment: .top, spacing: PrismediaSpacing.medium) {
                Image(systemName: session.isCurrent ? "checkmark.circle" : "display")
                    .foregroundStyle(session.isCurrent ? PrismediaColor.accent : PrismediaColor.textSecondary)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(title).font(.subheadline.weight(.semibold))
                    if session.isCurrent { Text("This device").font(.caption.bold()) }
                    Text("Active \(session.lastSeenAt, format: .relative(presentation: .named))")
                        .font(.caption).foregroundStyle(.secondary)
                    if let version = session.applicationVersion {
                        Text("Version \(version)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(session.isCurrent ? "Sign Out" : "Revoke", role: .destructive, action: onRevoke)
                .buttonStyle(.glass)
                .disabled(isWorking)
                .accessibilityHint(Text(title))
        }
    }

    private var title: String {
        [session.client, session.deviceName].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
            .nilIfEmpty ?? "Unknown device"
    }
}


#if DEBUG
    #Preview {
        AccountSessionRow(
            session: AccountSession(
                id: UUID(),
                client: "Prismedia for iOS",
                deviceName: "Preview iPhone",
                applicationVersion: "1.0",
                createdAt: .now.addingTimeInterval(-86_400),
                lastSeenAt: .now,
                isCurrent: true
            ),
            isWorking: false,
            onRevoke: {}
        )
        .padding()
    }
#endif
