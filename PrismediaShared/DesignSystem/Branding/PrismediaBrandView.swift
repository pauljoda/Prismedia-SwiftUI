import SwiftUI

/// Prismedia's in-app prism mark, presented as content rather than interface
/// chrome. Screens decide its size.
public struct PrismediaBrandView: View {
    private let markSize: CGFloat
    private let isDecorative: Bool
    private let usesNsfwMark: Bool

    public init(
        markSize: CGFloat = PrismediaLayout.brandMark,
        isDecorative: Bool = false,
        usesNsfwMark: Bool = false
    ) {
        self.markSize = markSize
        self.isDecorative = isDecorative
        self.usesNsfwMark = usesNsfwMark
    }

    public var body: some View {
        PrismediaMark(papers: usesNsfwMark ? PrismediaPaper.prismWithNsfw : PrismediaPaper.prism)
            .frame(width: markSize, height: markSize)
            .accessibilityElement()
            .accessibilityLabel(usesNsfwMark ? "Prismedia, NSFW content visible" : "Prismedia")
            .accessibilityHidden(isDecorative)
            .accessibilityIdentifier(usesNsfwMark ? "auth.brand.logo.nsfw" : "auth.brand.logo")
    }
}

#if DEBUG
    #Preview("Brand Mark") {
        ZStack {
            PrismediaBackdrop()
            PrismediaBrandView()
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Brand Mark · Compact") {
        ZStack {
            PrismediaBackdrop()
            PrismediaBrandView(markSize: PrismediaLayout.compactBrandMark)
        }
        .frame(width: 220, height: 180)
        .preferredColorScheme(.dark)
    }

    #Preview("Brand Mark · NSFW") {
        ZStack {
            PrismediaBackdrop()
            PrismediaBrandView(usesNsfwMark: true)
        }
        .preferredColorScheme(.dark)
    }
#endif
