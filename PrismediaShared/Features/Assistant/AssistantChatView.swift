import SwiftUI

/// The assistant chat: transcript, prompt, and history. Shown in a sheet on compact width and in an
/// inspector beside the page on regular width.
public struct AssistantChatView: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    let showsNsfw: Bool
    let canRequest: Bool
    let isAdmin: Bool
    let actions: AssistantChatActions

    public init(
        session: AssistantSession,
        service: any AssistantServicing,
        showsNsfw: Bool,
        canRequest: Bool,
        isAdmin: Bool = false,
        actions: AssistantChatActions
    ) {
        self.session = session
        self.service = service
        self.showsNsfw = showsNsfw
        self.isAdmin = isAdmin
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
                        if session.messages.isEmpty && session.serverStatus?.modelConfigured == true && session.draft.isEmpty {
                            AssistantStarters(session: session)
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
                                    actions: actions,
                                    decide: { decision, id in
                                        let result = try await service.decide(decision, proposalID: id)
                                        session.record(result)
                                    }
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
                    guard !session.messages.isEmpty else { return }
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
                .onAppear {
                    if !session.messages.isEmpty { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if session.isPaused {
                    Button("Manage paused task") { session.controlsPresented = true }.padding()
                } else {
                    AssistantComposer(
                        text: $session.draft,
                        session: session,
                        service: service,
                        isStreaming: session.phase == .streaming,
                        onSend: {
                            session.send(session.draft, using: service, showsNsfw: showsNsfw)
                        },
                        onStop: { session.stop(using: service) }
                    )
                    #if os(tvOS)
                        .background(PrismediaColor.groupedContentBackground)
                    #else
                        .background(.bar)
                    #endif
                }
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
                    PrismediaToolbarActionButton("Models and Tasks", systemImage: "slider.horizontal.3") {
                        session.controlsPresented = true
                    }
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
        #if os(iOS)
        .fullScreenCover(isPresented: $session.pickerPresented) {
            AssistantContextPicker(session: session, service: service, showsNsfw: showsNsfw)
        }
        #elseif os(macOS)
        .sheet(isPresented: $session.pickerPresented) {
            AssistantContextPicker(session: session, service: service, showsNsfw: showsNsfw)
                .frame(minWidth: 640, minHeight: 440)
        }
        #endif
        .sheet(isPresented: $session.controlsPresented) {
            AssistantControls(session: session, service: service, isAdmin: isAdmin, showsNsfw: showsNsfw)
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
