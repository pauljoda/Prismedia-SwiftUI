import SwiftUI

/// Saved conversations as a sidebar, for the full-page assistant on regular width.
struct AssistantConversationList: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing

    var body: some View {
        List(selection: selection) {
            ForEach(session.conversations) { conversation in
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                    Text(conversation.title)
                        .font(PrismediaTypography.body)
                        .lineLimit(2)
                    Text(conversation.updatedAt, format: .relative(presentation: .named))
                        .font(PrismediaTypography.caption)
                        .foregroundStyle(PrismediaColor.textMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
                .tag(conversation.id)
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        Task { await session.delete(conversation.id, using: service) }
                    }
                }
                .contextMenu {
                    Button("Delete Conversation", systemImage: "trash", role: .destructive) {
                        Task { await session.delete(conversation.id, using: service) }
                    }
                }
            }
        }
        .overlay {
            if session.conversations.isEmpty {
                Text("No conversations")
                    .font(PrismediaTypography.metadata)
                    .foregroundStyle(PrismediaColor.textMuted)
            }
        }
        .navigationTitle("Conversations")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                PrismediaToolbarActionButton("New Conversation", systemImage: "square.and.pencil") {
                    session.startNew(using: service)
                }
                .disabled(session.messages.isEmpty)
            }
        }
        .refreshable { await session.refreshConversations(using: service) }
    }

    private var selection: Binding<UUID?> {
        Binding(
            get: { session.conversationID },
            set: { id in
                guard let id, id != session.conversationID else { return }
                Task { await session.open(id, using: service) }
            }
        )
    }
}

#if DEBUG
    #Preview("Conversations") {
        NavigationStack {
            AssistantConversationList(session: AssistantPreviewFixtures.session(), service: AssistantPreviewFixtures.Service())
        }
        .preferredColorScheme(.dark)
    }
#endif
