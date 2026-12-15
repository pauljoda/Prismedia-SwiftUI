import SwiftUI

struct DashboardActivityRow: View {
    let activity: DashboardActivity
    let onNavigate: (EntityLink) -> Void

    var body: some View {
        Button {
            onNavigate(activity.resumeLink)
        } label: {
            HStack(spacing: PrismediaSpacing.medium) {
                DashboardActivityArtwork(item: activity.item, height: 76)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(activity.title)
                        .font(.headline)
                        .foregroundStyle(PrismediaColor.textPrimary)
                    if !activity.subtitle.isEmpty {
                        Text(activity.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(PrismediaColor.textSecondary)
                    }
                    DashboardActivityMeter(activity: activity)
                        .padding(.top, PrismediaSpacing.extraSmall)
                        .padding(.trailing, PrismediaSpacing.screen)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: activity.symbol)
                    .font(.title3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, PrismediaSpacing.extraLarge)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(activity.buttonTitle)
        .contextMenu {
            Button("Show Details", systemImage: "info.circle") { onNavigate(activity.detailLink) }
        }
        .accessibilityAction(named: "Show Details") { onNavigate(activity.detailLink) }
    }
}

#if DEBUG
    #Preview("Activity row") {
        PreviewShell(signedIn: true) {
            DashboardActivityRow(activity: DashboardActivity(item: PrismediaPreviewData.book), onNavigate: { _ in })
        }
    }
#endif
