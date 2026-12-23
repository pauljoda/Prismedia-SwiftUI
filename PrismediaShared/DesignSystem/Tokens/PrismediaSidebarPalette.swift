import SwiftUI

/// The paper each navigation destination takes. A destination for one kind of media wears that
/// kind's paper; everything else stays neutral.
enum PrismediaSidebarPalette {
    static func paper(for destination: AppDestination) -> PrismediaPaper {
        switch destination.content {
        case .entityList(let list): list.query.kind.map(PrismediaPaper.paper(for:)) ?? .neutral
        #if os(iOS)
            case .photos: .paper(for: .image)
        #endif
        default: .neutral
        }
    }

    /// A section takes the paper of the first kind it holds, unless it is the mixed overview.
    static func paper(for mode: AppMode) -> PrismediaPaper {
        guard mode.id != ModeCatalog.overview.id else { return .neutral }
        return mode.destinations.lazy.map(paper(for:)).first { $0.name != nil } ?? .neutral
    }

    static func accent(for mode: AppMode) -> Color {
        paper(for: mode).bright
    }

    static func accent(for item: AppSidebarItem, in modes: [AppMode] = ModeCatalog.all) -> Color {
        guard case .destination(let modeID, let destinationID) = item.selection,
            let destination = modes.first(where: { $0.id == modeID })?.destination(id: destinationID)
        else { return PrismediaPaper.neutral.bright }
        return paper(for: destination).bright
    }

    static func accent(for sectionID: String, fallbackIndex: Int) -> Color {
        ModeCatalog.all.first { $0.id == sectionID }.map(accent(for:)) ?? PrismediaPaper.neutral.bright
    }
}
