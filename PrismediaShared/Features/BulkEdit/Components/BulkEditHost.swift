#if os(iOS) || os(macOS)
    import SwiftUI

    /// Own the session above the compact and regular shells, scoped to the signed-in administrator.
    struct BulkEditHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var editor = BulkEditSession()

        func body(content: Content) -> some View {
            let enabled = environment.session?.user.isAdmin == true
            content
                .environment(enabled ? editor : nil)
                .onChange(of: environment.session) { old, new in
                    if old?.user.id != new?.user.id || old?.serverURL != new?.serverURL
                        || old?.accessToken != new?.accessToken || !enabled {
                        editor = BulkEditSession()
                    }
                }
                .sheet(item: $editor.presentation) { presentation in
                    if enabled, let client = environment.client {
                        BulkEditSheet(
                            editor: editor, items: presentation.items,
                            service: BulkEditService(client: client),
                            tags: SearchHubService(loader: PrismediaSearchHubLoader(client: client)),
                            onMutation: environment.entityDidMutate
                        )
                    }
                }
        }
    }
#endif
