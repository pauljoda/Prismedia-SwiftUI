import SwiftUI

struct DashboardSectionHeader: View {
    let title: String
    let systemImage: String
    let colorRole: DashboardSectionColorRole
    let onSelect: (() -> Void)?

    var body: some View {
        if let onSelect {
            Button(action: onSelect) {
                row
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens \(title)")
            .accessibilityIdentifier("dashboard.section.\(title.lowercased())")
        } else {
            row
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var iconColor: Color {
        switch colorRole {
        case .entity(let kind): PrismediaColor.entityAccent(for: kind)
        case .recent, .continueWatching: PrismediaColor.textSecondary
        }
    }

    private var row: some View {
        HStack(spacing: PrismediaSpacing.small) {
            Image(systemName: systemImage)
                .font(PrismediaTypography.sectionTitle)
                .foregroundStyle(iconColor)
                .accessibilityHidden(true)

            Text(title)
                .font(PrismediaTypography.sectionTitle)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(PrismediaColor.textPrimary)

            if onSelect != nil {
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(PrismediaColor.textMuted)
                    .accessibilityHidden(true)
            }

            Spacer(minLength: PrismediaSpacing.small)
        }
        .frame(
            maxWidth: .infinity,
            minHeight: PrismediaLayout.minimumHitTarget,
            alignment: .leading
        )
        .contentShape(Rectangle())
    }
}

#if DEBUG
    #Preview("Dashboard Section Header · Media") {
        VStack(spacing: PrismediaSpacing.small) {
            DashboardSectionHeader(
                title: "Movies",
                systemImage: "movieclapper",
                colorRole: .entity(.movie),
                onSelect: {}
            )
            DashboardSectionHeader(
                title: "Series",
                systemImage: "rectangle.stack",
                colorRole: .entity(.videoSeries),
                onSelect: {}
            )
        }
        .padding()
        .background(PrismediaBackdrop())
        .preferredColorScheme(.dark)
    }
#endif
