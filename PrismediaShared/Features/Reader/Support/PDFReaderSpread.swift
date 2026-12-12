import Foundation

/// How a PDF's pages pair into two-page spreads, a left and a right page like an open
/// book. With a cover, the first page stands alone and pages pair as 2–3, 4–5 and so on;
/// without one they pair from the first as 1–2, 3–4. Indexes are zero-based page indexes.
struct PDFReaderSpread: Equatable, Sendable {
    let pageCount: Int
    let firstPageIsCover: Bool

    /// Whether a blank side sits before the first page, so the cover lies alone on the
    /// side a book opens from.
    var hasLeadingBlank: Bool {
        firstPageIsCover && pageCount > 0
    }

    /// Whether a blank side follows the last page, so a lone last page keeps to its own
    /// side of the gutter.
    var hasTrailingBlank: Bool {
        !(pageCount + (hasLeadingBlank ? 1 : 0)).isMultiple(of: 2)
    }

    /// The first page of the spread that shows `index`.
    func firstPage(showing index: Int) -> Int {
        guard hasLeadingBlank else { return max(0, index - index % 2) }
        guard index > 0 else { return 0 }
        return index.isMultiple(of: 2) ? index - 1 : index
    }

    func nextPage(from index: Int) -> Int {
        let first = firstPage(showing: index)
        let next = first + (hasLeadingBlank && first == 0 ? 1 : 2)
        return next < pageCount ? next : first
    }

    func previousPage(from index: Int) -> Int {
        let first = firstPage(showing: index)
        return first > 0 ? firstPage(showing: first - 1) : 0
    }

    /// Whether a later spread exists after the one showing `index`.
    func hasNextPage(from index: Int) -> Bool {
        nextPage(from: index) != firstPage(showing: index)
    }
}
