import SwiftUI

struct DashboardActivityMeter: View {
    let activity: DashboardActivity

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
            if activity.item.progressSeparate {
                meter("Read", value: activity.item.progress ?? 0)
                meter("Listened", value: activity.item.listeningProgress ?? 0)
            } else {
                meter(nil, value: activity.fraction)
            }
        }
    }

    private func meter(_ label: String?, value: Double) -> some View {
        HStack(spacing: PrismediaSpacing.small) {
            if let label {
                Text(label).font(.caption)
            }
            ProgressView(value: min(1, max(0, value)))
                .progressViewStyle(.linear)
                .tint(PrismediaColor.onMedia)
                .accessibilityLabel(label ?? "Progress")
        }
    }
}

#if DEBUG
    #Preview("Continue progress") {
        DashboardActivityMeter(activity: DashboardActivity(item: PrismediaPreviewData.book))
            .padding()
            .preferredColorScheme(.dark)
    }
#endif
