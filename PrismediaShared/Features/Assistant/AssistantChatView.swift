import SwiftUI

/// The assistant chat: transcript, prompt, and history. Shown in a sheet on compact width, in an
/// inspector beside the page on regular width, or across the window when expanded.
public struct AssistantChatView: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    let showsNsfw: Bool
    let canRequest: Bool
    let isAdmin: Bool
    /// False when a conversation sidebar already sits beside the chat.
    let showsHistoryMenu: Bool
    let actions: AssistantChatActions
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    public init(
        session: AssistantSession,
        service: any AssistantServicing,
        showsNsfw: Bool,
        canRequest: Bool,
        isAdmin: Bool = false,
        showsHistoryMenu: Bool = true,
        actions: AssistantChatActions
    ) {
        self.showsHistoryMenu = showsHistoryMenu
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
                        if session.messages.isEmpty, session.serverStatus != nil {
                            AssistantWelcome(session: session, openSettings: actions.openSettings)
                                .transition(.opacity)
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
                                    service: service,
                                    earlier: session.earlierTitles,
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
                    .frame(maxWidth: PrismediaLayout.readableContentWidth)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                #if os(iOS)
                    // The inspector scrolls under floating controls above the top safe area.
                    .mask {
                        VStack(spacing: 0) {
                            if horizontalSizeClass == .regular && !session.isFullPage {
                                LinearGradient(colors: [.clear, PrismediaColor.background], startPoint: .top, endPoint: .bottom)
                                    .frame(height: PrismediaSpacing.medium)
                            }
                            PrismediaColor.background
                        }
                    }
                #endif
                .onChange(of: session.messages) { _, _ in
                    guard !session.messages.isEmpty else { return }
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
                .onAppear {
                    if !session.messages.isEmpty { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
            }
            .safeAreaBar(edge: .bottom) {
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
                    .frame(maxWidth: PrismediaLayout.readableContentWidth)
                    .frame(maxWidth: .infinity)
                    #if os(tvOS)
                        .background(PrismediaColor.groupedContentBackground)
                    #else
                        .background {
                            // The transcript fades out under the composer instead of showing
                            // through around it.
                            Rectangle()
                                .fill(.regularMaterial)
                                .mask {
                                    LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.45)],
                                                   startPoint: .top, endPoint: .bottom)
                                }
                                .ignoresSafeArea(edges: [.bottom, .horizontal])
                                .allowsHitTesting(false)
                        }
                    #endif
                }
            }
            .navigationTitle("Assistant")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                // The panel beside the page has no room for a title between its controls.
                .toolbar(removing: horizontalSizeClass == .regular && !session.isFullPage ? .title : nil)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    PrismediaToolbarActionButton("Close", systemImage: "xmark", action: actions.close)
                }
                #if os(iOS)
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            withAnimation(.snappy) { session.isFullPage.toggle() }
                        } label: {
                            Label(
                                session.isFullPage ? "Show Beside Page" : "Full Page",
                                systemImage: session.isFullPage
                                    ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
                            )
                        }
                    }
                #endif
                ToolbarItemGroup(placement: .primaryAction) {
                    PrismediaToolbarActionButton("Models and Tasks", systemImage: "slider.horizontal.3") {
                        session.controlsPresented = true
                    }
                    if showsHistoryMenu {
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
