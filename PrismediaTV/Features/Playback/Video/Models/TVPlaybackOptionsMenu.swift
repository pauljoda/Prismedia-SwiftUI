#if os(tvOS)
    enum TVPlaybackOptionsMenu: String, Identifiable {
        case audio
        case subtitles
        case speed
        case markers

        var id: Self { self }

        var title: String {
            switch self {
            case .audio: "Audio Tracks"
            case .subtitles: "Subtitles"
            case .speed: "Playback Speed"
            case .markers: "Markers"
            }
        }
    }
#endif
