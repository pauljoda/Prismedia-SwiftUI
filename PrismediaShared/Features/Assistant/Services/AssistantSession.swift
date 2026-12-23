import Foundation
import Observation

/// The signed-in person's assistant chat. App-scoped so a conversation survives navigation, the
/// fold, and closing the panel; replaced when the account or adult-content setting changes.
@MainActor @Observable
public final class AssistantSession {
    /// Whether the chat panel or sheet is showing.
    public var isPresented = false
    /// Whether the chat fills the window instead of sitting beside the page. Kept while closed, so
    /// it reopens the way it was left.
    public var isFullPage = false
    /// Whether the server offers the assistant. Nil until checked.
    public private(set) var isAvailable: Bool?
    public private(set) var serverStatus: AssistantServerStatus?
    public private(set) var messages: [AssistantMessage] = []
    /// Titles earlier replies in this chat looked up, so a follow-up can link them without another lookup.
    private(set) var earlierTitles: [UUID: AssistantTitleReference] = [:]
    public private(set) var conversationID: UUID?
    public private(set) var conversations: [AssistantConversationSummary] = []
    public private(set) var phase = AssistantChatPhase.idle
    /// What the person was viewing when they opened the chat.
    public private(set) var context: AssistantContext?
    /// Whether to send `context` with the next message.
    private var includesContext = true
    static let contextLimit = 8
    private var selected: [AssistantContext] = []
    var draft = ""
    var pickerPresented = false
    var searchTerm = ""

    var pendingContext: [AssistantContext] {
        guard includesContext, let context,
              selected.count < Self.contextLimit || selected.contains(where: { $0.entityID == context.entityID })
        else { return selected }
        return [context] + selected.filter { $0.entityID != context.entityID }
    }

    func addContext(_ item: EntityThumbnail) {
        guard pendingContext.count < Self.contextLimit,
              !pendingContext.contains(where: { $0.entityID == item.id }) else { return }
        if context?.entityID == item.id { includesContext = true }
        selected.append(AssistantContext(entityID: item.id, title: item.title, kind: item.kind))
    }

    func removeContext(_ id: UUID) {
        if id == context?.entityID { includesContext = false }
        selected.removeAll { $0.entityID == id }
    }

    private func clearDraft(discard: Bool = true) {
        if discard { files.forEach { $0.discard() } }
        files = []
        fileError = nil
        selected = []
        draft = ""
        pickerPresented = false
        searchTerm = ""
    }
    public var choice: AssistantModelChoice? {
        didSet { if oldValue != choice { files.forEach { $0.consent = nil } } }
    }
    private(set) var files: [AssistantDraftFile] = []
    var fileError: String?
    var waitingForFiles: Bool { files.contains { $0.uploaded == nil } }

    func attach(_ url: URL, temporary: Bool = false, using service: any AssistantServicing) {
        guard files.count < 6 else {
            if temporary { try? FileManager.default.removeItem(at: url) }
            fileError = String(localized: "Attach up to six files per message.")
            return
        }
        fileError = nil
        files.append(AssistantDraftFile(url: url, temporary: temporary, service: service))
    }

    func removeFile(_ file: AssistantDraftFile) {
        file.discard()
        files.removeAll { $0.id == file.id }
        fileError = nil
    }

    func resetForPrivacyChange() {
        resetThread()
        context = nil
        controlsPresented = false
        conversations = []
        isPresented = false
    }
    public var extended = false
    public var controlsPresented = false
    var spend: AssistantChatSpend {
        messages.compactMap(\.runInfo).reduce(into: AssistantChatSpend()) { $0.include($1) }
    }

    var isPaused: Bool {
        let status = messages.last?.runInfo?.status
        return status == PrismediaContractCodes.AssistantRunStatus.paused || status == PrismediaContractCodes.AssistantRunStatus.pausing
    }
    private var loadID = UUID()

    /// Replace only the proposal that the server has just decided.
    func record(_ proposal: AssistantProposal) {
        for index in messages.indices {
            if let slot = messages[index].parts.firstIndex(where: { $0.sameDataSlot(as: .proposal(proposal)) }) {
                messages[index].parts[slot] = .proposal(proposal)
            }
        }
    }

    private var streamTask: Task<Void, Never>?
    private var activeRunID: UUID?

    public init() {}

    /// Opens the chat, remembering what was on screen.
    public func present(context: AssistantContext?) {
        if phase != .streaming { self.context = context }
        includesContext = context != nil
        isPresented = true
    }

    /// Refresh on foreground so a new server or a model added in Settings appears without signing out.
    public func checkAvailability(using service: some AssistantServicing) async {
        do {
            let status = try await service.status()
            guard !Task.isCancelled else { return }
            serverStatus = status
            isAvailable = true
        } catch {
            guard !Task.isCancelled else { return }
            // A missing route means Assistant was disabled or the server predates it.
            // Preserve an open chat through temporary network and server failures.
            if let failure = error as? PrismediaAPIError, failure.isMissingRoute {
                serverStatus = nil
                isAvailable = false
                resetForPrivacyChange()
            } else if isAvailable == nil {
                isAvailable = false
            }
        }
    }

    /// Sends `text` and streams the reply into the transcript.
    public func send(_ text: String, using service: some AssistantServicing, showsNsfw: Bool) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !waitingForFiles, phase != .streaming, !isPaused else { return }
        messages.append(AssistantMessage(id: UUID().uuidString, role: .user, parts: [.text(id: "user", text: trimmed)]))
        let context = pendingContext
        let attachments = files.compactMap { $0.attachment(for: choice) }
        clearDraft(discard: false)
        let conversationID = conversationID
        let model = choice
        let investigation = extended
        extended = false
        loadID = UUID()
        run(using: service) {
            try await service.send(conversationID: conversationID, text: trimmed, context: context, showsNsfw: showsNsfw,
                                   model: model, extended: investigation, attachments: attachments)
        }
    }

    /// Stops the reply and the server run behind it.
    public func stop(using service: some AssistantServicing) {
        let runID = activeRunID
        detach()
        if let runID { Task { try? await service.cancel(runID: runID) } }
    }

    /// Leaving the thread detaches this stream without terminating a persistent task.
    private func detach() {
        streamTask?.cancel()
        streamTask = nil
        activeRunID = nil
        phase = .idle
    }

    /// Clears the transcript to start a new conversation.
    public func startNew(using service: some AssistantServicing) {
        resetThread()
    }

    private func resetThread() {
        detach()
        clearDraft()
        loadID = UUID()
        choice = nil
        extended = false
        messages = []
        earlierTitles = [:]
        conversationID = nil
    }

    /// Loads the history list.
    public func refreshConversations(using service: some AssistantServicing) async {
        conversations = (try? await service.conversations()) ?? conversations
    }

    /// Opens a saved conversation, resuming its last reply if it is still running.
    public func open(_ id: UUID, using service: some AssistantServicing) async {
        detach()
        let ticket = UUID()
        loadID = ticket
        do {
            let detail = try await service.conversation(id: id)
            guard loadID == ticket else { return }
            if conversationID != id { clearDraft() }
            choice = detail.model
            extended = false
            messages = AssistantHistoryDecoder.messages(from: detail)
            rememberTitles()
            conversationID = id
            phase = .idle
            if let last = messages.last, last.role == .assistant, last.runInfo?.isActive == true, let runID = last.runID {
                messages.removeLast()
                run(using: service) { try await service.resume(runID: runID) }
            }
        } catch {
            guard loadID == ticket else { return }
            phase = .failed(String(localized: "Could not open the conversation."))
        }
    }

    /// Deletes a saved conversation; clears the transcript when it is the open one.
    public func delete(_ id: UUID, using service: some AssistantServicing) async {
        do {
            try await service.deleteConversation(id: id)
            conversations.removeAll { $0.id == id }
            if conversationID == id { startNew(using: service) }
        } catch {
            phase = .failed(String(localized: "Could not delete the conversation."))
        }
    }

    private func run(
        using service: some AssistantServicing,
        _ open: @escaping @MainActor () async throws -> AsyncThrowingStream<AssistantStreamChunk, Error>
    ) {
        phase = .streaming
        rememberTitles()
        let replyID = UUID().uuidString
        messages.append(AssistantMessage(id: replyID, role: .assistant))
        let index = messages.count - 1
        streamTask = Task { [weak self] in
            var reply = AssistantMessage(id: replyID, role: .assistant)
            var failure: String?
            do {
                for try await chunk in try await open() {
                    guard let self, !Task.isCancelled else { return }
                    if case .start(_, let conversation, let run) = chunk {
                        if let conversation { self.conversationID = conversation }
                        self.activeRunID = run
                    }
                    if let message = reply.apply(chunk) { failure = message }
                    if self.messages.indices.contains(index) { self.messages[index] = reply }
                }
            } catch is CancellationError {
                return
            } catch {
                failure = Self.message(for: error)
            }
            guard let self, !Task.isCancelled else { return }
            self.activeRunID = nil
            self.streamTask = nil
            if let failure, reply.runInfo?.status != PrismediaContractCodes.AssistantRunStatus.failed {
                self.phase = .failed(failure)
            } else {
                self.phase = .idle
            }
            await self.refreshConversations(using: service)
        }
    }

    /// Collected once per reply rather than on every streamed word.
    private func rememberTitles() {
        earlierTitles = messages.reduce(into: [:]) { $0.merge($1.namedTitles) { $1 } }
    }

    private static func message(for error: Error) -> String {
        if case PrismediaAPIError.httpStatus(_, let problem?) = error { return problem.message }
        if (error as? URLError)?.code == .notConnectedToInternet { return String(localized: "You are offline.") }
        return String(localized: "The assistant could not be reached.")
    }
}
