import SwiftUI

/// The assistant chat: transcript, prompt, and history. Shown in a sheet on compact width and in an
/// inspector beside the page on regular width.
public struct AssistantChatView: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    let showsNsfw: Bool
    let canRequest: Bool
    let actions: AssistantChatActions
    @State private var draft = ""

    public init(
        session: AssistantSession,
        service: any AssistantServicing,
        showsNsfw: Bool,
        canRequest: Bool,
        actions: AssistantChatActions
    ) {
        self.session = session
        self.service = service
        self.showsNsfw = showsNsfw
        self.canRequest = canRequest
        self.actions = actions
    }

    public var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.large) {
                        if session.serverStatus?.modelConfigured == false {
                            Text("Dialogue search only.")
                                .font(PrismediaTypography.caption)
                                .foregroundStyle(PrismediaColor.textMuted)
                        }
                        ForEach(session.messages) { message in
                            switch message.role {
                            case .user:
                                AssistantUserMessageView(text: message.texts.joined())
                            case .assistant:
                                AssistantReplyView(
                                    message: message,
                                    isStreaming: session.phase == .streaming && message.id == session.messages.last?.id,
                                    canRequest: canRequest,
                                    requestWanted: { try await service.requestWanted(entityID: $0) },
                                    actions: actions
                                )
                            }
                        }
                        if case .failed(let message) = session.phase {
                            Text(message)
                                .font(PrismediaTypography.metadata)
                                .foregroundStyle(PrismediaColor.destructive)
                        }
                        Color.clear.frame(height: 1).id(Self.bottomID)
                    }
                    .padding(PrismediaSpacing.large)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: session.messages) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
                .onAppear { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
            }
            .safeAreaInset(edge: .bottom) {
                AssistantComposer(
                    text: $draft,
                    includesContext: $session.includesContext,
                    context: session.context,
                    isStreaming: session.phase == .streaming,
                    onSend: {
                        session.send(draft, using: service, showsNsfw: showsNsfw)
                        draft = ""
                    },
                    onStop: { session.stop(using: service) }
                )
                #if os(tvOS)
                    .background(PrismediaColor.groupedContentBackground)
                #else
                    .background(.bar)
                #endif
            }
            .navigationTitle("Assistant")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    PrismediaToolbarActionButton("Close", systemImage: "xmark", action: actions.close)
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    AssistantHistoryMenu(
                        conversations: session.conversations,
                        currentID: session.conversationID,
                        onOpen: { id in Task { await session.open(id, using: service) } },
                        onDelete: { id in Task { await session.delete(id, using: service) } }
                    )
                    PrismediaToolbarActionButton("New Conversation", systemImage: "square.and.pencil") {
                        session.startNew(using: service)
                    }
                    .disabled(session.messages.isEmpty)
                }
            }
            .prismediaScreenBackground()
        }
        .task { await session.refreshConversations(using: service) }
    }

    private static let bottomID = "assistant-bottom"
}

#if DEBUG
    #Preview("Assistant chat") {
        AssistantChatView(
            session: AssistantPreviewFixtures.session(),
            service: AssistantPreviewFixtures.Service(),
            showsNsfw: false,
            canRequest: true,
            actions: .inert
        )
        .preferredColorScheme(.dark)
    }
#endif
