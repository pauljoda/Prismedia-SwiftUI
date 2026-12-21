import SwiftUI

#if os(iOS) || os(macOS)
    /// Presents the assistant beside the page on regular width and as a sheet on compact width, or
    /// across the whole window when the person expands it, and turns its play, open and request
    /// actions into navigation. State lives in the app-scoped `AssistantSession`, so the
    /// conversation and draft survive folding the device and switching between the panel
    /// and the full page.
    struct AssistantPresentationHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(RequestWorkspaceSession.self) private var requests
        #if os(iOS)
            @State private var detent: PresentationDetent = .large
            @Environment(\.horizontalSizeClass) private var horizontalSizeClass
        #endif
        /// What is on screen. Follows the session's wish, passing through hidden when one
        /// presentation has to finish leaving before the other can arrive.
        @State private var shown = AssistantPresentationMode.hidden
        @State private var lifetime = AssistantHostLifetime()
        @Bindable var session: AssistantSession
        let client: PrismediaAPIClient
        let user: UserAccount

        func body(content: Content) -> some View {
            content
                .task(id: wanted) { await follow(wanted) }
                .onAppear { lifetime.isActive = true }
                .onDisappear { lifetime.isActive = false }
                .inspector(isPresented: presentation(.besidePage)) {
                    chat(showsHistoryMenu: true)
                        .inspectorColumnWidth(min: 320, ideal: 380, max: 520)
                }
            #if os(iOS)
                .sheet(isPresented: presentation(.sheet)) {
                    chat(showsHistoryMenu: true)
                        .presentationDetents([.medium, .large], selection: $detent)
                        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                }
                .fullScreenCover(isPresented: presentation(.fullPage)) {
                    AssistantFullPage(session: session, service: service) { showsHistoryMenu in
                        chat(showsHistoryMenu: showsHistoryMenu)
                    }
                }
            #endif
        }

        private var service: PrismediaAssistantService { PrismediaAssistantService(client: client) }

        private func chat(showsHistoryMenu: Bool) -> AssistantChatView {
            AssistantChatView(
                session: session,
                service: service,
                showsNsfw: environment.allowsNsfwContent,
                canRequest: user.isAdmin || user.canRequestContent,
                isAdmin: user.isAdmin,
                showsHistoryMenu: showsHistoryMenu,
                actions: actions
            )
        }

        private var wanted: AssistantPresentationMode {
            guard session.isPresented else { return .hidden }
            #if os(iOS)
                if session.isFullPage { return .fullPage }
                return horizontalSizeClass == .compact ? .sheet : .besidePage
            #else
                return .besidePage
            #endif
        }

        /// A compact sheet must be gone before the full-screen cover can present, and the other way
        /// round. Beside a regular-width page the panel is part of the layout and swaps at once.
        private func follow(_ target: AssistantPresentationMode) async {
            guard shown != target else { return }
            #if os(iOS)
                let swapsPresentation = shown != .hidden && target != .hidden
                    && (shown != .besidePage || target == .sheet)
                if swapsPresentation {
                    shown = .hidden
                    try? await Task.sleep(for: .milliseconds(450))
                    guard !Task.isCancelled else { return }
                }
            #endif
            shown = target
        }

        private func presentation(_ mode: AssistantPresentationMode) -> Binding<Bool> {
            Binding(get: { shown == mode }, set: { if !$0 { dismissed(mode) } })
        }

        /// SwiftUI can dismiss the inspector before delivering the new size class.
        /// Only close the conversation if the same presentation is still wanted.
        private func dismissed(_ mode: AssistantPresentationMode) {
            guard shown == mode else { return }
            shown = .hidden
            let lifetime = lifetime
            let session = session
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                guard lifetime.isActive, wanted == mode, shown == .hidden else { return }
                session.isPresented = false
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
                close: { session.isPresented = false },
                openSettings: settingsAction
            )
        }

        /// Assistant models are configured in server Settings, which only administrators can open.
        private var settingsAction: (() -> Void)? {
            guard user.isAdmin, let settings = ModeCatalog.operate.destination(id: "settings") else { return nil }
            return { navigate { router.select(mode: ModeCatalog.operate, destination: settings) } }
        }

        /// The page has to be visible before the app navigates or presents. On compact width the chat
        /// steps aside; on regular width the full page returns to the panel beside the page, which
        /// stays open.
        private func navigate(_ action: @escaping @MainActor () -> Void) {
            #if os(iOS)
                if horizontalSizeClass == .compact {
                    session.isPresented = false
                } else if session.isFullPage {
                    session.isFullPage = false
                } else {
                    action()
                    return
                }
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
