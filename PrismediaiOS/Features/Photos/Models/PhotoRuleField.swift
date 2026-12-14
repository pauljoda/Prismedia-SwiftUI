import Foundation

/// What a rule of a smart album looks at, the most used first.
enum PhotoRuleField: CaseIterable, Hashable, Sendable {
    case tags, takenAt, favorite, rating, people, camera, title, library, organized, added, nsfw
    case width, height, fileSize, format

    /// The control that enters what a field is compared with.
    enum Input: Hashable, Sendable {
        case tags, people, library, text, day, stars, flag
        /// - Parameter size: How much of what the server stores makes up one unit.
        case number(unit: String, size: Double)
    }

    private typealias Codes = PrismediaContractCodes.CollectionRuleField

    var code: String {
        switch self {
        case .tags: Codes.tags
        case .takenAt: Codes.takenAt
        case .favorite: Codes.favorite
        case .rating: Codes.rating
        case .people: Codes.performers
        case .camera: Codes.camera
        case .title: Codes.title
        case .library: Codes.libraryRootId
        case .organized: Codes.organized
        case .added: Codes.createdAt
        case .nsfw: Codes.isNsfw
        case .width: Codes.width
        case .height: Codes.height
        case .fileSize: Codes.fileSize
        case .format: Codes.format
        }
    }

    init?(code: String) {
        guard let match = Self.allCases.first(where: { $0.code == code }) else { return nil }
        self = match
    }

    var input: Input {
        switch self {
        case .tags: .tags
        case .people: .people
        case .library: .library
        case .takenAt, .added: .day
        case .rating: .stars
        case .favorite, .organized, .nsfw: .flag
        case .camera, .title, .format: .text
        case .width, .height: .number(unit: "px", size: 1)
        case .fileSize: .number(unit: "MB", size: 1_048_576)
        }
    }

    /// Comparisons that make sense, the first of which a new rule starts with.
    var operators: [PhotoRuleOperator] {
        switch self {
        case .tags, .people: [.isAny, .isNone]
        case .takenAt: [.between, .above, .below, .equals, .isSet, .isMissing]
        case .added: [.above, .below, .between]
        case .rating: [.atLeast, .atMost, .equals, .differs, .above, .below, .between, .isSet, .isMissing]
        case .favorite, .organized, .nsfw: [.isOn, .isOff]
        case .camera: [.contains, .lacks, .isSet, .isMissing]
        case .title: [.contains, .lacks, .equals, .differs]
        case .format: [.equals, .differs, .isAny, .isNone]
        case .library: [.equals, .differs]
        case .width, .height, .fileSize: [.above, .below, .between]
        }
    }

    var title: String {
        switch self {
        case .tags: String(localized: "Tags")
        case .takenAt: String(localized: "Date Taken")
        case .favorite: String(localized: "Favorite")
        case .rating: String(localized: "Rating")
        case .people: String(localized: "People")
        case .camera: String(localized: "Camera")
        case .title: String(localized: "Title")
        case .library: String(localized: "Library")
        case .organized: String(localized: "Organized")
        case .added: String(localized: "Date Added")
        case .nsfw: String(localized: "NSFW")
        case .width: String(localized: "Width")
        case .height: String(localized: "Height")
        case .fileSize: String(localized: "File Size")
        case .format: String(localized: "Format")
        }
    }

    var symbol: String {
        switch self {
        case .tags: "tag"
        case .takenAt: "calendar"
        case .favorite: "heart"
        case .rating: "star"
        case .people: "person.2"
        case .camera: "camera"
        case .title: "textformat"
        case .library: "folder"
        case .organized: "checkmark.seal"
        case .added: "calendar.badge.plus"
        case .nsfw: "eye.slash"
        case .width: "arrow.left.and.right"
        case .height: "arrow.up.and.down"
        case .fileSize: "internaldrive"
        case .format: "doc"
        }
    }
}
