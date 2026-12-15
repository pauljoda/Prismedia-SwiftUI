import Foundation

extension SearchHubFilterState {
    var kindSummary: String {
        if selectedKinds == SearchHubKindCatalog.allKinds { return "All Types" }
        if selectedKinds.count > 2 { return "\(selectedKinds.count) Types" }
        return SearchHubKindCatalog.kinds.filter(selectedKinds.contains)
            .map { SearchHubKindCatalog.label(for: $0) }.joined(separator: ", ")
    }

    var progressLabels: (new: String, finished: String) {
        if selectedKinds == [.book] { return ("Unread", "Read") }
        if selectedKinds == [.movie] { return ("Unwatched", "Watched") }
        return ("Not Started", "Completed")
    }

    var summary: String {
        var parts: [String] = []
        if selectedKinds != SearchHubKindCatalog.allKinds { parts.append(kindSummary) }
        switch status {
        case PrismediaContractCodes.EntityListStatus.unwatched: parts.append(progressLabels.new)
        case PrismediaContractCodes.EntityListStatus.watched: parts.append(progressLabels.finished)
        case PrismediaContractCodes.EntityListStatus.inProgress: parts.append("In Progress")
        default: break
        }
        if favorite { parts.append("Favorites") }
        if let hasFile { parts.append(hasFile ? "On disk" : "No file") }
        if let organized { parts.append(organized ? "Organized" : "Unorganized") }
        if let durationMaxSeconds { parts.append("Up to \(Self.durationLabel(seconds: durationMaxSeconds))") }
        if let minimumRating { parts.append("\(minimumRating)+ stars") }
        if let libraryRoot { parts.append(libraryRoot.label) }
        parts.append(contentsOf: relations.map(\.title))
        if let dateFrom { parts.append("From \(dateFrom.formatted(date: .abbreviated, time: .omitted))") }
        if let dateTo { parts.append("Through \(dateTo.formatted(date: .abbreviated, time: .omitted))") }
        return parts.joined(separator: " · ")
    }

    static func durationLabel(seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}
