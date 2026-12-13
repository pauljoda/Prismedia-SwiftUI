struct PhotoTimelineResponse: Decodable, Sendable {
    struct Day: Decodable, Sendable {
        let date: LocalDay?
        let shapes: [Int]
    }

    let days: [Day]
}
