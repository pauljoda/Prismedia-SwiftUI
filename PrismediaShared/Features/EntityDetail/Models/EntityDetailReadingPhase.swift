import Foundation

enum EntityDetailReadingPhase: Hashable, Sendable {
    case idle
    case loading
    case comicContainer(ComicReadingTarget)
    case content(BookReaderManifest)
    case singleFile(EntityDetail)
    case failure(String)
}
