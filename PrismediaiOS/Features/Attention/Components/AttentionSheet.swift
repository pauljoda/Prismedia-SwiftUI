#if os(iOS)
    import SwiftUI

    struct AttentionSheet: View {
        @Environment(\.dismiss) private var dismiss
        let presentation: AttentionPresentation
        let session: AuthSession

        var body: some View {
            switch presentation {
            case .identify(let entry):
                EntityIdentifyFlowView(
                    session: entry.session, entityID: entry.entityID, createIfMissing: false,
                    onIdentified: {}
                )
            case .admin(let title, let path):
                NavigationStack {
                    EmbeddedAdminContentView(session: session, path: path)
                        .navigationTitle(title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                PrismediaToolbarActionButton("Done", systemImage: "checkmark") { dismiss() }
                            }
                        }
                }
            }
        }
    }
#endif
