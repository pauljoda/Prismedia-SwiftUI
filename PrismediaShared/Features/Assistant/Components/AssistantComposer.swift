import SwiftUI
import UniformTypeIdentifiers

/// The prompt field, the context chip, and Send or Stop.
struct AssistantComposer: View {
    @Binding var text: String
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    @State private var importing = false
    let isStreaming: Bool
    let onSend: () -> Void
    let onStop: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            if !session.files.isEmpty || session.fileError != nil {
                AssistantFileTray(session: session, service: service)
            }
            if !session.pendingContext.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: PrismediaSpacing.small) {
                        ForEach(session.pendingContext, id: \.entityID) { item in
                            AssistantContextChip(context: item) { session.removeContext(item.entityID) }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            HStack(alignment: .bottom, spacing: PrismediaSpacing.small) {
                #if os(iOS) || os(macOS)
                    Menu {
                        Button("Search library", systemImage: "magnifyingglass") {
                            isFocused = false
                            session.pickerPresented = true
                        }
                        Button("Attach files", systemImage: "paperclip") {
                            isFocused = false
                            importing = true
                        }
                        PasteButton(supportedContentTypes: [.png, .jpeg], payloadAction: paste)
                    } label: {
                        Label("Add context", systemImage: "plus").labelStyle(.iconOnly)
                            .frame(minWidth: 36, minHeight: 36).contentShape(.rect)
                    }
                    .disabled(isStreaming)
                    .fileImporter(isPresented: $importing, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
                        switch result {
                        case .success(let urls): for url in urls { session.attach(url, using: service) }
                        case .failure: session.fileError = String(localized: "Could not open the selected files.")
                        }
                    }
                #endif
                TextField("Ask about your library", text: $text, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($isFocused)
                    .submitLabel(.send)
                    .onSubmit(send)
                    .prismediaTextInputStyle()
                if isStreaming {
                    PrismediaButton(String(localized: "Stop"), systemImage: "stop.fill", form: .actionIcon, action: onStop)
                } else {
                    PrismediaButton(String(localized: "Send"), systemImage: "arrow.up", variant: .prominent, form: .actionIcon, action: send)
                        .disabled(session.waitingForFiles || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(PrismediaSpacing.medium)
    }

    #if os(iOS) || os(macOS)
        private func paste(_ providers: [NSItemProvider]) {
            let current = session
            let conversation = current.conversationID
            let server = service
            for provider in providers.prefix(6) {
                let type: UTType = provider.hasItemConformingToTypeIdentifier(UTType.png.identifier) ? .png : .jpeg
                provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                    Task { @MainActor in
                        guard current.isPresented, current.conversationID == conversation else { return }
                        do {
                            guard let data, !data.isEmpty else { throw URLError(.cannotDecodeContentData) }
                            let url = FileManager.default.temporaryDirectory.appendingPathComponent("Screenshot-\(UUID().uuidString).\(type.preferredFilenameExtension ?? "png")")
                            try data.write(to: url, options: .atomic)
                            current.attach(url, temporary: true, using: server)
                        } catch {
                            current.fileError = String(localized: "Could not paste the image.")
                        }
                    }
                }
            }
        }
    #endif

    private func send() {
        guard !isStreaming else { return }
        onSend()
    }
}
