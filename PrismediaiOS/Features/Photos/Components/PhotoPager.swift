#if os(iOS)
    import SwiftUI

    /// Photos next to each other, each as large as the whole display, below its bars as well.
    struct PhotoPager<Page: View>: View {
        let positions: Range<Int>
        /// The photo on screen.
        @Binding var position: Int?
        /// Called when swiping came to rest.
        var onSettle: () -> Void = {}
        @ViewBuilder let page: (Int) -> Page

        var body: some View {
            GeometryReader { geometry in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(positions, id: \.self) { position in
                            page(position).frame(width: geometry.size.width, height: geometry.size.height)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $position)
                .scrollEdgeEffectHidden()
                .onScrollPhaseChange { _, phase in
                    if phase == .idle { onSettle() }
                }
            }
            .ignoresSafeArea()
            .background { Color.black.ignoresSafeArea() }
        }
    }

    #if DEBUG
        #Preview("Photo Pager") {
            @Previewable @State var position: Int? = 3
            PhotosPreview { _ in
                PhotoPager(positions: 0..<9, position: $position) {
                    Text($0, format: .number).foregroundStyle(PrismediaColor.onMedia)
                }
            }
        }
    #endif
#endif
