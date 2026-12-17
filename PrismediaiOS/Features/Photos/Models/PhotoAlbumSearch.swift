import Foundation
import Observation

/// The albums query stays with its navigation destination across changes of display.
@MainActor
@Observable
final class PhotoAlbumSearch {
    var query = ""

    var text: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// A search may span fields and words may appear in any order.
    private func matching<Item>(_ items: [Item], fields: (Item) -> [String]) -> [Item] {
        let terms = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !terms.isEmpty else { return items }
        return items.filter { item in
            let values = fields(item)
            return terms.allSatisfy { term in values.contains { $0.localizedStandardContains(term) } }
        }
    }

    func albums(in albums: [PhotoAlbum]) -> [PhotoAlbum] {
        matching(albums) { [$0.title, $0.location ?? ""] }
    }

    func trips(in trips: [PhotoTrip]) -> [PhotoTrip] {
        matching(trips) { trip in
            [trip.name, trip.firstDay.wireValue, trip.lastDay.wireValue] + trip.stops.compactMap(\.name)
        }
    }
}
