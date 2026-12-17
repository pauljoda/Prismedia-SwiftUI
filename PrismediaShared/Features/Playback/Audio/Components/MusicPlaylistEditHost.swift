#if os(iOS) || os(macOS)
    import SwiftUI

    extension EnvironmentValues {
        @Entry var musicPlaylistEditor: Binding<MusicPlaylistEditRequest?>? = nil
    }

    /// Keep the sheet and outstanding edits alive while switching between tabs and the sidebar.
    struct MusicPlaylistEditHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var request: MusicPlaylistEditRequest?

        func body(content: Content) -> some View {
            content
                .environment(\.musicPlaylistEditor, $request)
                .onChange(of: environment.session) { _, _ in request = nil }
                .sheet(item: $request) { playlist in
                    if let client = environment.client {
                        MusicPlaylistEditSheet(collectionID: playlist.id, tracks: playlist.tracks, editor: client)
                            .environment(environment)
                    }
                }
        }
    }
#endif
