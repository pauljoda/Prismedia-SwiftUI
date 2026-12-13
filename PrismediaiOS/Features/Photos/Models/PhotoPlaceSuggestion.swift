/// Where another photo was taken at nearly the same time. It has no place when there is no such photo.
struct PhotoPlaceSuggestion: Decodable, Hashable, Sendable {
    let place: PhotoPlace?
    let minutesApart: Int?
}
