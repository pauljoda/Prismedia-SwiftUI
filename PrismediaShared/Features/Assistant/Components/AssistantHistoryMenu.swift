import SwiftUI

/// Saved conversations, to reopen or delete.
struct AssistantHistoryMenu: View {
    let conversations: [AssistantConversationSummary]
    let currentID: UUID?
    let onOpen: (UUID) -> Void
    let onDelete: (UUID) -> Void

    var body: some View {
        Menu {
            if conversations.isEmpty {
                Text("No conversations")
            }
            ForEach(conversations) { conversation in
                Button { onOpen(conversation.id) } label: {
                    Label(conversation.title, systemImage: conversation.id == currentID ? "checkmark" : "bubble.left")
                }
            }
            if let currentID {
                Divider()
                Button("Delete Conversation", systemImage: "trash", role: .destructive) { onDelete(currentID) }
            }
        } label: {
            Label("History", systemImage: "clock.arrow.circlepath")
        }
    }
}
