#if os(iOS)
    import SwiftUI

    /// Owned by the shell so replacing the detail hierarchy during an unfold keeps the draft alive.
    struct VisualFilterPresentation: Identifiable {
        let id = UUID()
        let session: VisualFilterSession
        let title: String
        let scope: String
        let video: (any VideoPlaybackServicing)?
        let images: (any EntityImageSourceLoading)?
    }

    extension EnvironmentValues {
        @Entry var visualFilterPresentation: Binding<VisualFilterPresentation?>?
    }
#endif
