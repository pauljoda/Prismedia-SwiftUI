import SwiftUI

#if os(iOS) || os(macOS)
    /// Presents the assistant beside the page on regular width and as a sheet on compact width, and
    /// turns its play, open and request actions into navigation. State lives in the app-scoped
    /// `AssistantSession`, so the conversation survives the fold replacing the shell.
    struct AssistantPresentationHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(RequestWorkspaceSession.self) private var requests
        #if os(iOS)
            @State private var detent: PresentationDetent = .large
            @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        #endif
        @Bindable var session: AssistantSession
        let client: PrismediaAPIClient
        let user: UserAccount

        func body(content: Content) -> some View {
            content.inspector(isPresented: $session.isPresented) {
                AssistantChatView(
                    session: session,
                    service: PrismediaAssistantService(client: client),
                    showsNsfw: environment.allowsNsfwContent,
                    canRequest: user.isAdmin || user.canRequestContent,
                    isAdmin: user.isAdmin,
                    actions: actions
                )
                .inspectorColumnWidth(min: 320, ideal: 380, max: 520)
                #if os(iOS)
                    .presentationDetents([.medium, .large], selection: $detent)
                    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                #endif
            }
        }

        private var actions: AssistantChatActions {
            AssistantChatActions(
                play: { id, kind, seconds in
                    navigate {
                        router.openLinkedEntity(EntityLink(entityID: id, kind: kind, intent: .playback, startSeconds: seconds))
                    }
                },
                open: { id, kind in
                    navigate { router.openLinkedEntity(EntityLink(entityID: id, kind: kind)) }
                },
                requestSeason: { target in
                    guard let kind = RequestKindDefinition(rawValue: target.kind) else { return }
                    let route = RequestReviewRoute(
                        kind: kind,
                        pluginID: target.pluginId,
                        externalIdentity: AdministrativeExternalIdentity(namespace: target.namespace, value: target.value)
                    )
                    navigate { requests.reviewRoute = route }
                },
                close: { session.isPresented = false }
            )
        }

        /// On compact width the chat is a sheet, so it steps aside before the app navigates or
        /// presents; beside the page it stays open.
        private func navigate(_ action: @escaping @MainActor () -> Void) {
            #if os(iOS)
            guard horizontalSizeClass == .compact else {
                action()
                return
            }
            session.isPresented = false
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                action()
            }
            #else
                action()
            #endif
        }
    }
#endif
