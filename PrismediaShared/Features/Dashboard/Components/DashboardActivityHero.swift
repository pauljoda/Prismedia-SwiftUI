import SwiftUI

/// A wide video uses a cinematic image. Books and other portrait artwork keep the complete cover.
struct DashboardActivityHero: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let activity: DashboardActivity
    var service: ContinueService?
    var onChanged: () -> Void = {}
    let onNavigate: (EntityLink) -> Void

    var body: some View {
        if let backdrop = activity.backdrop {
            VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                Spacer(minLength: 110)
                titleBlock
                actions
            }
            .frame(maxWidth: .infinity, minHeight: 286, alignment: .bottomLeading)
            .padding(.horizontal, PrismediaSpacing.extraLarge)
            .background {
                RemotePosterImage(
                    path: backdrop,
                    fallbackSeed: activity.title,
                    systemImage: activity.symbol,
                    maxPixelSize: 1_536
                )
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: PrismediaColor.background.opacity(0.12), location: 0),
                            .init(color: PrismediaColor.background.opacity(0.2), location: 0.32),
                            .init(color: PrismediaColor.background.opacity(0.84), location: 0.73),
                            .init(color: PrismediaColor.background, location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                }
                .accessibilityHidden(true)
            }
        } else {
            VStack(alignment: .leading, spacing: PrismediaSpacing.extraLarge) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.medium))
                    : AnyLayout(HStackLayout(spacing: PrismediaSpacing.large))
                layout {
                    DashboardActivityArtwork(item: activity.item, height: 168)
                    titleBlock
                }
                actions
            }
            .padding(.horizontal, PrismediaSpacing.extraLarge)
            .padding(.top, PrismediaSpacing.section)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if let cover = activity.item.bestCoverPath {
                    RemotePosterImage(path: cover, maxPixelSize: 120)
                        .blur(radius: 44)
                        .opacity(0.22)
                        .mask(LinearGradient(colors: [.clear, PrismediaColor.onMedia, .clear], startPoint: .top, endPoint: .bottom))
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            Text(activity.verb.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1.6)
            Button {
                onNavigate(activity.detailLink)
            } label: {
                Text(activity.title)
                    .font(activity.backdrop == nil ? .title.bold() : .largeTitle.bold())
                    .multilineTextAlignment(.leading)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Show Details")
            if !activity.subtitle.isEmpty {
                Text(activity.subtitle)
                    .font(.body)
                    .foregroundStyle(PrismediaColor.onMedia.opacity(0.85))
            }
            DashboardActivityMeter(activity: activity)
                .padding(.top, PrismediaSpacing.extraSmall)
                .padding(.trailing, activity.backdrop == nil ? 0 : PrismediaSpacing.screen)
        }
        .foregroundStyle(PrismediaColor.onMedia)
        .shadow(color: PrismediaColor.background.opacity(0.6), radius: 4)
    }

    private var actions: some View {
        HStack(spacing: PrismediaSpacing.medium) {
            PrismediaButton(
                activity.buttonTitle,
                systemImage: activity.symbol,
                variant: .prominent,
                primaryTint: PrismediaColor.onMedia
            ) {
                onNavigate(activity.resumeLink)
            }
            .font(.headline)
            .controlSize(.large)
            .accessibilityIdentifier("dashboard.hero.play")

            if let service {
                ContinueMenu(item: activity.item, dismissed: false, service: service, onChanged: onChanged) {
                    onNavigate(activity.detailLink)
                }
            } else if activity.intent != .detail {
                Menu {
                    Button("Show Details", systemImage: "info.circle") { onNavigate(activity.detailLink) }
                } label: {
                    Label("More Actions", systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                        .font(.headline)
                        .frame(minWidth: PrismediaLayout.minimumHitTarget, minHeight: PrismediaLayout.minimumHitTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#if DEBUG
    #Preview("Featured book") {
        PreviewShell(signedIn: true) {
            DashboardActivityHero(activity: DashboardActivity(item: PrismediaPreviewData.book), onNavigate: { _ in })
        }
    }
#endif
