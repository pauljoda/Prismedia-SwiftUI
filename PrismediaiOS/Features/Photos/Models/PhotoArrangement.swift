/// How a page arranges photos.
enum PhotoArrangement: String, CaseIterable, Hashable, Sendable {
    /// Every photo, under the day it was taken.
    case days
    /// Calendars with one photo for each day.
    case months
}
