import Foundation

/// How one PDF reads, kept for that book: whether its first page is a cover that stands
/// alone in a two-page layout, and which way its pages turn.
public struct PDFReaderBookLayout: Codable, Equatable, Sendable {
    public var firstPageIsCover: Bool
    public var readingDirection: ComicReadingDirection

    public init(firstPageIsCover: Bool = true, readingDirection: ComicReadingDirection = .automatic) {
        self.firstPageIsCover = firstPageIsCover
        self.readingDirection = readingDirection
    }
}
