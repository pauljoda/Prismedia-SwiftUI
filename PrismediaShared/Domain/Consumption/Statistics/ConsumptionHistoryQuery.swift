import Foundation

/// History has no implicit time limit. Chart selections supply one local calendar day.
struct ConsumptionHistoryQuery: Sendable {
    let search: String
    let kind: EntityKind?
    let event: ConsumptionEventKind?
    let window: DateInterval?
    let offset: Int
    let limit: Int

    var queryItems: [URLQueryItem] {
        var items = [
            URLQueryItem(name: "offset", value: String(offset)),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        if !search.isEmpty { items.append(URLQueryItem(name: "q", value: search)) }
        if let kind { items.append(URLQueryItem(name: "kind", value: kind.rawValue)) }
        if let event { items.append(URLQueryItem(name: "eventKind", value: event.rawValue)) }
        if let window {
            items.append(URLQueryItem(name: "from", value: window.start.ISO8601Format()))
            items.append(URLQueryItem(name: "to", value: window.end.ISO8601Format()))
        }
        return items
    }
}
