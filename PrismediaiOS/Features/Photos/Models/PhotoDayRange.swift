/// Days from the first through the last.
struct PhotoDayRange: Hashable, Sendable {
    let first: LocalDay
    let last: LocalDay

    func contains(_ day: LocalDay) -> Bool { first <= day && day <= last }
}
