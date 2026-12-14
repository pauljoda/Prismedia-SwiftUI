import Foundation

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

    var title: String {
        switch self {
        case .new: String(localized: "New Photos")
        case .untagged: String(localized: "Untagged")
        case .noDate: String(localized: "No Date")
        case .noPlace: String(localized: "No Place")
        case .similar: String(localized: "Similar")
        case .duplicates: String(localized: "Duplicates")
        case .screenshots: String(localized: "Screenshots")
        case .blurry: String(localized: "Blurry")
        }
    }

    var symbol: String {
        switch self {
        case .new: "photo.badge.plus"
        case .untagged: "tag.slash"
        case .noDate: "calendar.badge.exclamationmark"
        case .noPlace: "mappin.slash"
        case .similar: "square.stack.3d.down.right"
        case .duplicates: "plus.square.on.square"
        case .screenshots: "iphone"
        case .blurry: "camera.metering.unknown"
        }
    }

    /// Whether the list compares photos with each other instead of showing them one at a time.
    var isGrouped: Bool { self == .similar || self == .duplicates }
}
