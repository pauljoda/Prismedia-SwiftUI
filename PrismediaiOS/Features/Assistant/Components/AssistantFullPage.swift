import SwiftUI

/// The assistant across the whole window. Regular width keeps saved conversations in a sidebar
/// beside the chat; compact width shows the chat alone.
struct AssistantFullPage<Chat: View>: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    /// The chat, told whether it still needs its own history menu.
    @ViewBuilder let chat: (Bool) -> Chat
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        if horizontalSizeClass == .regular {
            NavigationSplitView {
                AssistantConversationList(session: session, service: service)
            } detail: {
                chat(false)
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            chat(true)
        }
    }
}

#if DEBUG
    #Preview("Full page") {
        let session = AssistantPreviewFixtures.session()
        AssistantFullPage(session: session, service: AssistantPreviewFixtures.Service()) { history in
            AssistantChatView(
                session: session, service: AssistantPreviewFixtures.Service(), showsNsfw: false, canRequest: true,
                showsHistoryMenu: history, actions: .inert
            )
        }
        .preferredColorScheme(.dark)
    }
#endif
