import SwiftUI

/// One coloured paper in the shared web and native palette. A paper names a kind of media;
/// app state stays neutral or cream.
public struct PrismediaPaper: Hashable, Sendable {
    // MARK: - Static Variables

    public static let coral = PrismediaPaper(.coral, bright: 0xE76556, mid: 0x814941, deep: 0x512E29)
    public static let amber = PrismediaPaper(.amber, bright: 0xEB8F52, mid: 0x7D4E2F, deep: 0x4E311F)
    public static let butter = PrismediaPaper(.butter, bright: 0xF4C358, mid: 0x6F5721, deep: 0x44371D)
    public static let moss = PrismediaPaper(.moss, bright: 0xBDC66C, mid: 0x5A6028, deep: 0x393C20)
    public static let green = PrismediaPaper(.green, bright: 0x7AC085, mid: 0x3A6741, deep: 0x26412A)
    public static let teal = PrismediaPaper(.teal, bright: 0x5ABDB0, mid: 0x126960, deep: 0x11423C)
    public static let sky = PrismediaPaper(.sky, bright: 0x56AED9, mid: 0x24627F, deep: 0x193E50)
    public static let blue = PrismediaPaper(.blue, bright: 0x5F8DD9, mid: 0x415B87, deep: 0x293954)
    public static let periwinkle = PrismediaPaper(.periwinkle, bright: 0x8D84D6, mid: 0x595384, deep: 0x383553)
    public static let violet = PrismediaPaper(.violet, bright: 0xB27CCD, mid: 0x6B4D79, deep: 0x43314C)
    public static let pink = PrismediaPaper(.pink, bright: 0xDA7EB9, mid: 0x794967, deep: 0x4C2E41)
    public static let rose = PrismediaPaper(.rose, bright: 0xE3738B, mid: 0x804752, deep: 0x502D34)
    public static let peach = PrismediaPaper(.peach, bright: 0xE9A397, mid: 0x814940, deep: 0x512F29)

    /// The sheet for anything that is not one kind of media.
    public static let neutral = PrismediaPaper(nil, bright: 0xD3CFC5, mid: 0x313137, deep: 0x1F1F23)

    public static let all = [
        coral, amber, butter, moss, green, teal, sky, blue, periwinkle, violet, pink, rose, peach,
    ]

    /// The five equal slices of the Play prism, front to back.
    public static let prism = [coral, butter, green, sky, violet]

    /// The mark while NSFW content is visible: the same prism in warm papers only.
    public static let prismWithNsfw = [coral, rose, pink, peach, amber]

    // MARK: - Variables

    /// The backend's name for this paper, or nil for the neutral sheet.
    public let name: EntityPaper?
    /// Icons, meters and the front slip of a fan.
    public let bright: Color
    /// A lifted fold.
    public let mid: Color
    /// The large sheet behind text.
    public let deep: Color

    // MARK: - Initializers

    private init(_ name: EntityPaper?, bright: UInt32, mid: UInt32, deep: UInt32) {
        self.name = name
        self.bright = Color(hex: bright)
        self.mid = Color(hex: mid)
        self.deep = Color(hex: deep)
    }

    // MARK: - Actions - Lookup

    /// The paper the backend assigned to a kind. Kinds and papers this build does not know stay neutral.
    public static func paper(for kind: EntityKind) -> PrismediaPaper {
        let name = kind.definition?.presentation.paper
        return all.first { $0.name == name } ?? neutral
    }
}

extension EnvironmentValues {
    /// The paper naming the current page or card, inherited by backdrops and missing artwork.
    @Entry public var prismediaPaper = PrismediaPaper.neutral
}
