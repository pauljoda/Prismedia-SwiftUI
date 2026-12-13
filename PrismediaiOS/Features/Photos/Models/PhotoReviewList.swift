/// The lists that help to sort photos, in display order.
enum PhotoReviewList: CaseIterable, Hashable, Identifiable, Sendable {
    case new, untagged, noDate, noPlace, similar, duplicates, screenshots, blurry

    var id: Self { self }

    var code: String {
        switch self {
        case .new: PrismediaContractCodes.PhotoReviewList.new
        case .untagged: PrismediaContractCodes.PhotoReviewList.untagged
        case .noDate: PrismediaContractCodes.PhotoReviewList.noDate
        case .noPlace: PrismediaContractCodes.PhotoReviewList.noPlace
        case .similar: PrismediaContractCodes.PhotoReviewList.similar
        case .duplicates: PrismediaContractCodes.PhotoReviewList.duplicates
        case .screenshots: PrismediaContractCodes.PhotoReviewList.screenshots
        case .blurry: PrismediaContractCodes.PhotoReviewList.blurry
        }
    }

    /// Whether the list compares photos with each other instead of showing them one at a time.
    var isGrouped: Bool { self == .similar || self == .duplicates }
}
