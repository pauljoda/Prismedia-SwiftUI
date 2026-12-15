import Foundation

enum EntityDetailReadingMutationOutcome: Hashable, Sendable {
    case comicContainer(ComicReadingTarget)
    case content(BookReaderManifest)
    case singleFile(EntityDetail)
    case failure(String)
    case cancelled
    case unavailable
}
