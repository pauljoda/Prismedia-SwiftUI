import CoreGraphics

public enum PrismediaLayout {
    /// Keep side-by-side text controls level with an icon and headline primary action.
    public static let splitLabelHeight: CGFloat = 24
    /// Square label inside the native circular glass bezel, aligned with the neighboring action.
    #if os(macOS)
        public static let actionIconLabelSide: CGFloat = 16
    #else
        public static let actionIconLabelSide: CGFloat = 30
    #endif
    public static let hairline: CGFloat = 1
    public static let focusRing: CGFloat = 3
    public static let selectionBorder: CGFloat = 2

    #if os(tvOS)
        public static let minimumHitTarget: CGFloat = 66
        public static let loadingAnimationHeight: CGFloat = 220
        public static let loadingPrismMark: CGFloat = 148
        /// The folded paper that opens a page of one kind.
        public static let paperHeaderHeight: CGFloat = 330
        public static let paperHeaderPivot: CGFloat = 0.62
    #elseif os(macOS)
        public static let minimumHitTarget: CGFloat = 28
        public static let loadingAnimationHeight: CGFloat = 128
        public static let loadingPrismMark: CGFloat = 72
        public static let paperHeaderHeight: CGFloat = 150
        public static let paperHeaderPivot: CGFloat = 0.62
    #else
        public static let minimumHitTarget: CGFloat = 44
        public static let loadingAnimationHeight: CGFloat = 168
        public static let loadingPrismMark: CGFloat = 104
        public static let paperHeaderHeight: CGFloat = 168
        public static let paperHeaderPivot: CGFloat = 0.52
    #endif
    /// Minimum width for each column in a library list.
    public static let listColumnMinimumWidth: CGFloat = 280
    public static let readableContentWidth: CGFloat = 760
    /// The narrowest page that splits into two scrolling panes, so each still
    /// has phone-like room. The detail column beside the sidebar on the open
    /// iPhone Duo (about 630 pt) stays one column; the whole display splits.
    public static let paneSplitMinimumWidth: CGFloat = 800
    /// Minimum artwork-choice width before Dynamic Type scaling; captions remain below the image.
    public static let artworkChoiceMinimumWidth: CGFloat = 112
    public static let mediaContentWidth: CGFloat = 1_280
    public static let brandMark: CGFloat = 104
    public static let compactBrandMark: CGFloat = 72
    /// The mark alone in its own pane, beside sign-in on a wide display.
    public static let paneBrandMark: CGFloat = 160
    public static let televisionBrandMark: CGFloat = 300
    public static let televisionContentInset: CGFloat = 72
    public static let televisionGridMinimumWidth: CGFloat = 270
    /// Reserves an aligned summary band above a television detail page's browsing rail.
    public static let televisionDetailSummaryMinimumHeight: CGFloat = 320
}
