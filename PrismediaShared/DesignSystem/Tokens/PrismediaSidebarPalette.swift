import SwiftUI

/// Navigation groups keep the same hue regardless of account permissions or mode order.
enum PrismediaSidebarPalette {
    static func accent(for mode: AppMode) -> Color {
        accent(for: mode.id, fallbackIndex: ModeCatalog.all.firstIndex { $0.id == mode.id } ?? 0)
    }

    static func accent(for sectionID: String, fallbackIndex: Int) -> Color {
        switch sectionID {
        case "overview": PrismediaColor.materialSpectrumRed
        case "video": PrismediaColor.materialSpectrumOrange
        case "images", "photos": PrismediaColor.materialSpectrumYellow
        case "audio": PrismediaColor.materialSpectrumGreen
        case "books": PrismediaColor.materialSpectrumCyan
        case "browse": PrismediaColor.materialSpectrumBlue
        case "operate", "manage", "member-management", "request-management", "library-management":
            PrismediaColor.materialSpectrumViolet
        default: PrismediaColor.materialSpectrumColor(at: fallbackIndex)
        }
    }
}
