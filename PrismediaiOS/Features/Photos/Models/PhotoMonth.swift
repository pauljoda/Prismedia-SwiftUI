/// Days that share a calendar month.
struct PhotoMonth: Hashable, Identifiable, Sendable {
    let month: LocalMonth
    var days: [PhotoDay]
    var count: Int

    var id: LocalMonth { month }

    /// Groups dated days by month, keeping their order.
    static func grouping(_ days: [PhotoDay]) -> [PhotoMonth] {
        days.reduce(into: []) { months, day in
            guard let month = day.date?.localMonth else { return }
            if months.last?.month == month {
                months[months.count - 1].days.append(day)
                months[months.count - 1].count += day.shapes.count
            } else {
                months.append(PhotoMonth(month: month, days: [day], count: day.shapes.count))
            }
        }
    }
}
