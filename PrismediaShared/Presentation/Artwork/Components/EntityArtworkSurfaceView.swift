import SwiftUI

/// Applies the definition-owned background and padding around original Entity artwork.
public struct EntityArtworkSurfaceView<Content: View>: View {
    private let showsPlate: Bool
    private let content: Content

    /// - Parameter hasArtwork: Off when the content is the paper standing in for missing artwork,
    ///   which fills the frame instead of sitting on a plate.
    public init(
        surface: EntityArtworkSurface,
        hasArtwork: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        showsPlate = surface == .brandPlate && hasArtwork
        self.content = content()
    }

    public var body: some View {
        ZStack {
            if showsPlate {
                PrismediaPaper.neutral.bright
            }

            content
                .padding(showsPlate ? PrismediaSpacing.medium : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
