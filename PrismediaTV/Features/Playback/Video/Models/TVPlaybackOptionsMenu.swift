#if os(tvOS)
    enum TVPlaybackOptionsMenu: String, Identifiable {
        case audio
        case subtitles
        case speed
        case filters
        case markers

        var id: Self { self }

        var title: String {
            switch self {
            case .audio: "Audio Tracks"
            case .subtitles: "Subtitles"
            case .speed: "Playback Speed"
            case .filters: "Picture Settings"
            case .markers: "Markers"
            }
        }
    }
#endif
