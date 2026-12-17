#if os(iOS)
    import Foundation

    enum AttentionAction {
        case library(UUID?)
        case jobs
        case identify(UUID?)
        case download(UUID?)
        case unorganized
        case photos(PhotoReviewList)
    }
#endif
