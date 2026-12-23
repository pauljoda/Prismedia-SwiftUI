#if os(iOS)
    import SwiftUI

    /// How a mini player opens Now Playing: the action, and the zoom the cover grows out of.
    struct MusicNowPlayingLink {
        let transitionID: String
        let transitionNamespace: Namespace.ID
        let present: () -> Void
    }

    extension EnvironmentValues {
        @Entry var musicNowPlayingLink: MusicNowPlayingLink? = nil
    }
#endif
