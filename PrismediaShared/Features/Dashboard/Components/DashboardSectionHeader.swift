import SwiftUI

struct DashboardSectionHeader: View {
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 28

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

    private var compact: Bool {
        #if os(iOS)
            horizontalSizeClass == .compact
        #else
            false
        #endif
    }

    private var row: some View {
        HStack(spacing: PrismediaSpacing.small) {
            if compact {
                Image(systemName: systemImage)
                    .symbolVariant(.none)
                    .font(.title3)
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: systemImage)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(PrismediaColor.onMedia)
                    .frame(width: iconSize, height: iconSize)
                    .background(
                        LinearGradient(
                            colors: colorRole.colors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: .circle
                    )
                    .accessibilityHidden(true)
            }

            Text(title)
                .font(compact ? .title2.bold() : PrismediaTypography.subsectionTitle)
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
    #Preview("Dashboard Section Header · Rainbow") {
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
