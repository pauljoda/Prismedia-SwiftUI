public struct VideoPlaybackBadge: Equatable, Sendable {
    public enum Tone: Equatable, Sendable { case direct, transcode, neutral, premium }

    public let label: String
    public let systemImage: String?
    public let tone: Tone

    /// Show the actual portrait dimensions instead of inferring a landscape quality tier from height.
    static func resolutionLabel(width: Int, height: Int) -> String {
        if height > width { return "\(width) × \(height)" }
        if width >= 3_800 || height >= 2_100 { return "4K" }
        if width >= 1_900 || height >= 1_050 { return "1080p" }
        if height >= 700 { return "720p" }
        return "\(height)p"
    }

    public init(label: String, systemImage: String? = nil, tone: Tone) {
        self.label = label
        self.systemImage = systemImage
        self.tone = tone
    }
}
