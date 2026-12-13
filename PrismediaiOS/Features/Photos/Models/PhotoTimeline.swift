/// Every day that has photos, newest first, with the shape of each photo. Photos without a date come last.
struct PhotoTimeline: Hashable, Sendable {
    let days: [PhotoDay]
    let total: Int

    init(_ response: PhotoTimelineResponse) {
        var start = 0
        days = response.days.map { day in
            defer { start += day.shapes.count }
            return PhotoDay(date: day.date, start: start, shapes: day.shapes)
        }
        total = start
    }
}
