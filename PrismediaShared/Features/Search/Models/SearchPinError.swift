import Foundation

/// Explains why saving or reopening a private search would change its scope.
enum SearchPinError: LocalizedError {
    case dateRange, unsupportedFilter, unavailableSelection, invalidName, invalidQuery

    var errorDescription: String? {
        switch self {
        case .dateRange: "Remove date filters before pinning this search."
        case .unsupportedFilter: "This version of Prismedia can’t use all the filters in this search."
        case .unavailableSelection: "A library, person or tag in this search is no longer available."
        case .invalidName: "Enter a name between 1 and \(SearchPinRequest.nameLimit) characters."
        case .invalidQuery: "Enter at least two characters or clear the search text and choose a filter."
        }
    }
}
