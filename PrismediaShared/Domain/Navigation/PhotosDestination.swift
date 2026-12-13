/// The pages of the Photos section.
public enum PhotosDestination: String, Hashable, Sendable {
    case timeline = "photo-timeline"
    case albums = "photo-albums"
    case map = "photo-map"
    case tags = "photo-tags"
    case review = "photo-review"
}
