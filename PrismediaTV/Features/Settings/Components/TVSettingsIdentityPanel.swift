import SwiftUI

#if os(tvOS)
    struct TVSettingsIdentityPanel: View {
        let title: String
        let description: String

        var body: some View {
            VStack(spacing: PrismediaSpacing.extraExtraLarge) {
                PrismediaPaperFan(paper: .neutral, pivot: 0.46)
                    .overlay(alignment: .leading) {
                        PrismediaBrandView(markSize: 170)
                            .padding(.leading, PrismediaSpacing.screen)
                    }
                    .aspectRatio(1.6, contentMode: .fit)
                    .frame(maxWidth: 560)
                    .clipShape(.rect(cornerRadius: PrismediaRadius.panel))
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 8)

                VStack(spacing: PrismediaSpacing.medium) {
                    Text(title)
                        .font(.title.bold())
                        .foregroundStyle(PrismediaColor.textPrimary)

                    Text(description)
                        .font(.headline)
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .frame(maxWidth: 520)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(PrismediaSpacing.extraExtraLarge)
            .accessibilityElement(children: .combine)
        }
    }

    #if DEBUG
        #Preview("TV Settings Identity") {
            TVSettingsIdentityPanel(
                title: "Settings",
                description: "Choose how Prismedia looks, plays, and connects on this Apple TV."
            )
            .frame(width: 760, height: 900)
            .background { PrismediaBackdrop() }
        }
    #endif
#endif
