#if os(iOS)
    import Foundation

    struct AttentionRequest: Hashable {
        let revision: Int
        let excluded: [UUID]
        let active: Bool
    }
#endif
