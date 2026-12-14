#if os(iOS)
    import SwiftUI

    /// Arranges a photo under review on a large screen. The photo gets all the space its controls do not need.
    struct PhotoReviewWorkspace<Media: View, Panel: View>: View {
        @State private var size = CGSize.zero
        @State private var bookFold: CGRect?
        @State private var tabletopFold: CGRect?
        @ViewBuilder let media: Media
        /// - Parameter isTall: Whether the panel stands next to the photo instead of lying below it.
        @ViewBuilder let panel: (_ isTall: Bool) -> Panel

        /// Enough for five stars and a heart, or three buttons, without taking more from the photo.
        private static var panelWidth: CGFloat { 312 }

        var body: some View {
            let isWide = size.width > size.height
            let margin = PrismediaSpacing.medium
            // Half closed, the photo keeps to one side of the fold and the controls to the other.
            let layout =
                isWide
                ? AnyLayout(HStackLayout(spacing: bookFold?.width ?? 0))
                : AnyLayout(VStackLayout(spacing: tabletopFold?.height ?? margin))
            layout {
                media
                    .frame(
                        width: isWide ? bookFold?.minX : nil,
                        height: isWide ? nil : tabletopFold.map { $0.minY - margin }
                    )
                    .frame(
                        maxWidth: isWide && bookFold != nil ? nil : .infinity,
                        maxHeight: isWide || tabletopFold == nil ? .infinity : nil)
                panel(isWide)
                    .frame(
                        maxWidth: isWide && bookFold == nil ? Self.panelWidth : .infinity,
                        maxHeight: isWide || tabletopFold != nil ? .infinity : nil
                    )
                    .padding(isWide ? .trailing : .horizontal, margin)
            }
            .padding(.vertical, margin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
            .onBookFoldChange { bookFold = $0 }
            .onTabletopFoldChange { tabletopFold = $0 }
        }
    }

    #if DEBUG
        #Preview("Photo Review Workspace") {
            PhotosPreview { _ in
                PhotoReviewWorkspace {
                    Color.gray
                } panel: { _ in
                    Color.blue.frame(minHeight: 200)
                }
            }
        }
    #endif
#endif
