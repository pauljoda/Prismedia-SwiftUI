import SwiftUI

#if os(tvOS)
#elseif canImport(UIKit)
    import UIKit
#elseif canImport(AppKit)
    import AppKit
#endif

/// Semantic color roles for Prismedia's intentionally dark app chrome.
///
/// Feature views consume roles rather than choosing literal values. Immersive
/// media and document content can still own purpose-built presentation colors.
public enum PrismediaColor {
    /// Pure black, for the stage behind media and for shades over artwork.
    public static let background = Color.black
    /// The dark sheet every page lies on.
    public static let room = Color(hex: 0x0E0E10)
    public static let groupedContentBackground = platformSurface1
    public static let elevatedContentBackground = platformSurface2
    public static let controlFill = platformSurface3
    public static let strongControlFill = platformSurface4
    public static let separator = platformSeparator

    public static let accent = assetColor(named: "PrismediaAccent")

    /// The bright side of the papers in prism order, for color that does not name one kind.
    public static let materialSpectrumRed = PrismediaPaper.coral.bright
    public static let materialSpectrumOrange = PrismediaPaper.amber.bright
    public static let materialSpectrumYellow = PrismediaPaper.butter.bright
    public static let materialSpectrumGreen = PrismediaPaper.green.bright
    public static let materialSpectrumCyan = PrismediaPaper.sky.bright
    public static let materialSpectrumBlue = PrismediaPaper.blue.bright
    public static let materialSpectrumViolet = PrismediaPaper.violet.bright
    public static let materialSpectrumMagenta = PrismediaPaper.pink.bright

    public static let materialSpectrum = [
        materialSpectrumRed,
        materialSpectrumOrange,
        materialSpectrumYellow,
        materialSpectrumGreen,
        materialSpectrumCyan,
        materialSpectrumBlue,
        materialSpectrumViolet,
        materialSpectrumMagenta,
    ]

    public static func materialSpectrumColor(at index: Int) -> Color {
        materialSpectrum[wrappedMaterialSpectrumIndex(index)]
    }

    /// The bright side of the paper that names a kind across browse, search, request and identify.
    public static func entityAccent(for kind: EntityKind) -> Color {
        PrismediaPaper.paper(for: kind).bright
    }

    public static let destructive = Color.red
    public static let warning = PrismediaPaper.amber.bright
    public static let success = PrismediaPaper.green.bright
    public static let info = PrismediaPaper.sky.bright
    public static let mediaOverlayGlassTint = Color.black.opacity(0.58)
    public static let onAccent = Color.black
    public static let onMedia = Color.white

    public static let textPrimary = Color.primary
    public static let textSecondary = Color.secondary
    public static let textMuted = platformTertiaryLabel
    public static let border = separator
    public static let borderSubtle = separator.opacity(0.62)

    #if os(tvOS)
        // tvOS presents media in a consistently dark system environment and does
        // not expose the iOS system-background color family.
        private static let platformSurface1 = Color(hex: 0x19191C)
        private static let platformSurface2 = Color(hex: 0x1F1F23)
        private static let platformSurface3 = Color(hex: 0x27272C)
        private static let platformSurface4 = Color(hex: 0x313137)
        private static let platformTertiaryLabel = Color.secondary
        private static let platformSeparator = Color.white.opacity(0.2)
    #elseif canImport(UIKit)
        private static let platformSurface1 = Color(uiColor: .secondarySystemBackground)
        private static let platformSurface2 = Color(uiColor: .tertiarySystemBackground)
        private static let platformSurface3 = Color(uiColor: .secondarySystemFill)
        private static let platformSurface4 = Color(uiColor: .tertiarySystemFill)
        private static let platformTertiaryLabel = Color(uiColor: .tertiaryLabel)
        private static let platformSeparator = Color(uiColor: .separator)
    #elseif canImport(AppKit)
        private static let platformSurface1 = Color(nsColor: .underPageBackgroundColor)
        private static let platformSurface2 = Color(nsColor: .controlBackgroundColor)
        private static let platformSurface3 = Color(nsColor: .unemphasizedSelectedContentBackgroundColor)
        private static let platformSurface4 = Color(nsColor: .selectedContentBackgroundColor).opacity(0.22)
        private static let platformTertiaryLabel = Color(nsColor: .tertiaryLabelColor)
        private static let platformSeparator = Color(nsColor: .separatorColor)
    #else
        private static let platformSurface1 = Color.primary.opacity(0.04)
        private static let platformSurface2 = Color.primary.opacity(0.07)
        private static let platformSurface3 = Color.primary.opacity(0.1)
        private static let platformSurface4 = Color.primary.opacity(0.14)
        private static let platformTertiaryLabel = Color.secondary
        private static let platformSeparator = Color.primary.opacity(0.16)
    #endif

    private static func assetColor(named name: String) -> Color {
        #if SWIFT_PACKAGE
            Color(name, bundle: .module)
        #else
            Color(name)
        #endif
    }

    private static func wrappedMaterialSpectrumIndex(_ index: Int) -> Int {
        let remainder = index % materialSpectrum.count
        return remainder >= 0 ? remainder : remainder + materialSpectrum.count
    }
}
