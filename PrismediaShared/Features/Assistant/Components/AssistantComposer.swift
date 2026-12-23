import SwiftUI
import UniformTypeIdentifiers

/// The prompt field with Add on its leading side and Send or Stop inside its trailing edge. All three
/// share a vertical center as the prompt grows.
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
            row
        }
        .padding(.horizontal, PrismediaSpacing.medium)
        .padding(.vertical, PrismediaSpacing.small)
    }

    private var row: some View {
        #if os(tvOS)
            HStack(spacing: PrismediaSpacing.small) {
                TextField("Ask about your library", text: $text)
                    .onSubmit(send)
                sendButton
            }
        #else
            GlassEffectContainer(spacing: PrismediaSpacing.small) {
                HStack(alignment: .center, spacing: PrismediaSpacing.small) {
                    addMenu
                    TextField("Ask about your library", text: $text, axis: .vertical)
                        .textFieldStyle(.plain)
                        .lineLimit(1...6)
                        .focused($isFocused)
                        .submitLabel(.send)
                        .onSubmit(send)
                        .padding(.leading, PrismediaSpacing.large)
                        .padding(.trailing, Self.sendSide + Self.sendInset + PrismediaSpacing.extraSmall)
                        .padding(.vertical, Self.fieldVerticalInset)
                        .frame(maxWidth: .infinity, minHeight: Self.height, alignment: .leading)
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: Self.height / 2))
                }
            }
            // Outside the glass container, so Send keeps its solid contrast.
            .overlay(alignment: .trailing) {
                sendButton
            }
        #endif
    }

    #if !os(tvOS)
        private var addMenu: some View {
            Menu {
                Button("Search library", systemImage: "magnifyingglass") {
                    isFocused = false
                    session.pickerPresented = true
                }
                Button("Attach files", systemImage: "paperclip") {
                    isFocused = false
                    importing = true
                }
                #if os(iOS) || os(macOS)
                    PasteButton(supportedContentTypes: [.png, .jpeg], payloadAction: paste)
                #endif
            } label: {
                Label("Add context", systemImage: "plus")
                    .labelStyle(.iconOnly)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(PrismediaColor.textPrimary)
                    .frame(width: Self.height, height: Self.height)
                    .contentShape(.circle)
            }
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .disabled(isStreaming)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.data], allowsMultipleSelection: true) { result in
                switch result {
                case .success(let urls): for url in urls { session.attach(url, using: service) }
                case .failure: session.fileError = String(localized: "Could not open the selected files.")
                }
            }
        }
    #endif

    /// Send, or Stop while a reply streams. A solid disc inside the field, so glass never sits on glass.
    private var sendButton: some View {
        Button(action: isStreaming ? onStop : send) {
            Label(isStreaming ? "Stop" : "Send", systemImage: isStreaming ? "stop.fill" : "arrow.up")
                .labelStyle(.iconOnly)
                .font(isStreaming ? .caption.weight(.bold) : .body.weight(.bold))
                .foregroundStyle(canSend || isStreaming ? PrismediaColor.background : PrismediaColor.textSecondary)
                .frame(width: Self.sendSide, height: Self.sendSide)
                .background(canSend || isStreaming ? PrismediaColor.textPrimary : PrismediaColor.elevatedContentBackground, in: .circle)
                .overlay {
                    Circle().strokeBorder(Self.spectrum, lineWidth: 2)
                        .opacity(canSend || isStreaming ? 1 : 0.8)
                }
                .frame(width: Self.height, height: Self.height)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(!isStreaming && !canSend)
        .animation(.snappy(duration: 0.2), value: canSend)
    }

    private var canSend: Bool {
        !session.waitingForFiles && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Add, the field's single line, and Send's touch area share this height.
    private static let height = PrismediaLayout.minimumHitTarget
    private static let spectrum = AngularGradient(colors: [
        PrismediaColor.materialSpectrumMagenta, PrismediaColor.materialSpectrumViolet, PrismediaColor.materialSpectrumBlue,
        PrismediaColor.materialSpectrumCyan, PrismediaColor.materialSpectrumGreen, PrismediaColor.materialSpectrumYellow,
        PrismediaColor.materialSpectrumOrange, PrismediaColor.materialSpectrumRed, PrismediaColor.materialSpectrumMagenta,
    ], center: .center)
    private static let sendInset: CGFloat = 5
    private static let sendSide = height - sendInset * 2
    private static let fieldVerticalInset: CGFloat = 11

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
