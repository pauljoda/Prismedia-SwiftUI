#if os(iOS)
    import Foundation

    /// Kept above the shell so changing displays preserves a review in progress.
    enum AttentionPresentation: Identifiable {
        case identify(IdentifyEntryPresentation)
        case admin(title: String, path: String)

        var id: String {
            switch self {
            case .identify(let entry): entry.entityID.uuidString
            case .admin(_, let path): path
            }
        }
    }
#endif
