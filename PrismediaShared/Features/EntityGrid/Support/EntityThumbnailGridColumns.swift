import SwiftUI

/// Common sizing for entity grids and feeds that identify cells by activity event.
enum EntityThumbnailGridColumns {
    static let standardWidth: CGFloat = 150

    static func make(for dynamicTypeSize: DynamicTypeSize, minimumWidth: CGFloat = standardWidth) -> [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible(), spacing: PrismediaSpacing.large, alignment: .top)]
        }

        return [
            GridItem(
                .adaptive(minimum: minimumWidth),
                spacing: PrismediaSpacing.large,
                alignment: .top
            )
        ]
    }
}
