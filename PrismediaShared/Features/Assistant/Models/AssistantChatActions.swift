import Foundation

/// What the chat asks the app to do. The shell supplies these so the feature never reaches into navigation.
@MainActor
public struct AssistantChatActions {
    /// Plays a video, optionally from a time in seconds.
    public var play: (UUID, EntityKind, Double?) -> Void
    /// Opens an Entity's page.
    public var open: (UUID, EntityKind) -> Void
    /// Opens a provider season in the request review.
    public var requestSeason: (AssistantProviderRequestTarget) -> Void
    /// Closes the chat.
    public var close: () -> Void
    /// Opens server Settings, where assistant models are added. Nil when the person cannot.
    public var openSettings: (() -> Void)?

    public init(
        play: @escaping (UUID, EntityKind, Double?) -> Void,
        open: @escaping (UUID, EntityKind) -> Void,
        requestSeason: @escaping (AssistantProviderRequestTarget) -> Void,
        close: @escaping () -> Void,
        openSettings: (() -> Void)? = nil
    ) {
        self.play = play
        self.open = open
        self.requestSeason = requestSeason
        self.close = close
        self.openSettings = openSettings
    }

    /// Does nothing; for previews.
    public static let inert = AssistantChatActions(play: { _, _, _ in }, open: { _, _ in }, requestSeason: { _ in }, close: {})
}
