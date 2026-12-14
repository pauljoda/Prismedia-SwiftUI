import SwiftUI

/// Two columns where there is room for them, one on each side of a fold, and one column elsewhere.
struct PhotoPairGrid<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var width: CGFloat = 0
    @State private var bookFold: CGRect?
    /// The narrowest a column may get.
    let minimumWidth: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        LazyVGrid(columns: columns, spacing: PrismediaSpacing.large) { content }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            .onBookFoldChange { bookFold = $0 }
    }

    private var columns: [GridItem] {
        guard width >= minimumWidth * 2 + PrismediaSpacing.large, !dynamicTypeSize.isAccessibilitySize else {
            return [GridItem(.flexible(), alignment: .top)]
        }
        if let bookFold, bookFold.minX >= minimumWidth, width - bookFold.maxX >= minimumWidth {
            return [
                GridItem(.fixed(bookFold.minX), spacing: bookFold.width, alignment: .top),
                GridItem(.fixed(width - bookFold.maxX), alignment: .top),
            ]
        }
        return Array(repeating: GridItem(.flexible(), spacing: PrismediaSpacing.large, alignment: .top), count: 2)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Pair Grid") {
        PhotosPreview { _ in
            PhotoPairGrid(minimumWidth: 300) {
                ForEach(0..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: PrismediaRadius.card).frame(height: 120)
                }
            }
        }
    }
#endif
