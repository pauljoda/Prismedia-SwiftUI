/// A page that only one destination knows how to show, such as an album of photos.
public protocol PrismediaPage: Hashable {
    /// Whether the page is worked through rather than browsed, so that the sidebar steps aside for it.
    var needsWholeDisplay: Bool { get }
}
