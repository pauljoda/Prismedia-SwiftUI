#if os(tvOS)
    /// A single presentation owns both manual navigation and timed playback.
    struct TVPhotoPresentation: Identifiable {
        let position: Int
        let autoplay: Bool
        var id: Int { position }
    }
#endif
