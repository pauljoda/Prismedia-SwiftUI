import Foundation

/// Goes through photos to decide what to keep. Only for administrators.
protocol PhotoReviewing: Sendable {
    /// - Parameter excluded: Photos to treat as gone, such as those waiting in the trash.
    func reviewCounts(excluding excluded: [UUID]) async throws -> PhotoReviewCounts
    /// The next photos of a list, newest first.
    func photosToReview(_ list: PhotoReviewList, excluding excluded: [UUID], limit: Int) async throws -> PhotoPage
    /// Groups of photos to compare. The photo most worth keeping comes first in each.
    func groupsToReview(
        _ list: PhotoReviewList, excluding excluded: [UUID], limit: Int
    ) async throws -> PhotoGroupsResponse
    /// Records that photos were looked at and kept, which also organizes them, or takes only that record back.
    func setKept(_ isKept: Bool, photoIDs: [UUID]) async throws
    /// Records that photos were compared with each other, or takes that back.
    func setCompared(_ isCompared: Bool, photoIDs: [UUID]) async throws
    /// Marks every new photo as organized.
    func organizeNewPhotos(excluding excluded: [UUID]) async throws
}
