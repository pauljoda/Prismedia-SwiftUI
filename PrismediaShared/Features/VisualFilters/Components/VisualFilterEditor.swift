import SwiftUI

/// The save target stays fixed while the user samples different descendants.
struct VisualFilterEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.visualFilterService) private var service
    #if os(iOS)
        @Environment(\.horizontalSizeClass) private var width
        @Environment(\.verticalSizeClass) private var height
    #endif
    let session: VisualFilterSession
    let title: String
    let scope: String
    var still: Image?
    var video: (any VideoPlaybackServicing)?
    var images: (any EntityImageSourceLoading)?
    @State private var selected: VisualFilterSource?
    @State private var picking = false
    @State private var loading = true
    @State private var player: VideoPlaybackController?
    @State private var sourceFailed = false

    var body: some View {
        NavigationStack {
            Group {
                #if os(iOS)
                    if width == .compact && height != .compact {
                        VStack(spacing: PrismediaSpacing.small) {
                            preview
                            inspector
                        }
                    } else {
                        panes
                    }
                #else
                    panes
                #endif
            }
            .navigationTitle(title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            #if !os(tvOS)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Cancel", systemImage: "xmark") { dismiss() }
                            .disabled(session.isSaving)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        PrismediaToolbarActionButton("Save for \(scope)", systemImage: "checkmark") { save() }
                            .disabled(session.isSaving || !session.changed)
                    }
                }
            #endif
        }
        .interactiveDismissDisabled(session.isSaving)
        .task {
            guard still == nil, let id = session.state?.entityId, let service else { return }
            do {
                selected = try await service.sources(for: id, search: "", offset: 0).items.first
            } catch {
                sourceFailed = true
            }
            loading = false
        }
        // Keep the controller above both layout branches. Only a new source resets playback.
        .task(id: selected?.id) {
            guard let video, let id = selected?.id else { return }
            player?.stop()
            let next = VideoPlaybackController(videoID: id, service: video, isVisualPreview: true)
            player = next
            next.visualAdjustments = session.applied
            await next.load()
            guard !Task.isCancelled else { next.stop(); return }
            if next.errorMessage == nil { next.play() }
        }
        .onChange(of: session.applied) { _, value in player?.visualAdjustments = value }
        .onDisappear { player?.stop() }
        .sheet(isPresented: $picking) {
            if let id = session.state?.entityId {
                VisualSourcePicker(parent: id, selected: $selected)
            }
        }
        #if os(macOS)
            .frame(minWidth: 840, minHeight: 520)
        #endif
    }

    private var panes: some View {
        PrismediaArrangedPanes {
            preview
        } secondary: {
            inspector
        }
    }

    private var preview: some View {
        VStack(spacing: PrismediaSpacing.small) {
            if let still {
                Color.black.aspectRatio(16.0 / 9, contentMode: .fit)
                    .overlay { still.resizable().scaledToFit().visualAdjustments(session.applied) }
            } else {
                if let selected {
                    VisualSourcePreview(
                        id: selected.id, controller: player, images: images, adjustments: session.applied
                    )
                    .id(selected.id)
                } else if loading {
                    ProgressView()
                } else {
                    Text(sourceFailed ? "Couldn’t load previews" : "No previews available")
                        .foregroundStyle(.secondary)
                }
                Button { picking = true } label: {
                    Label(selected?.label ?? "Choose Preview", systemImage: "chevron.up.chevron.down")
                        .multilineTextAlignment(.leading)
                }
                .accessibilityIdentifier("picture.sources")
                .padding(.horizontal)
            }
        }
        .frame(maxWidth: .infinity)
        .layoutPriority(1)
    }

    private var inspector: some View {
        @Bindable var session = session
        return ScrollView {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                Toggle(isOn: Binding(
                    get: { !session.showingOriginal },
                    set: { session.showingOriginal = !$0 }
                )) {
                    VStack(alignment: .leading) {
                        Text(session.showingOriginal ? "Original" : "Preview").font(.headline)
                        Text("Shared \(scope) settings").font(.caption).foregroundStyle(.secondary)
                    }
                }
                if session.restoring {
                    Text("Save to remove these settings").font(.subheadline).foregroundStyle(.secondary)
                } else if let inherited = session.state?.inherited, session.state?.own == nil {
                    Text("From \(inherited.title)").font(.subheadline).foregroundStyle(.secondary)
                }
                if selected?.hasOverride == true {
                    Text("This preview shows your draft. A more specific setting takes priority outside the editor.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                VisualAdjustmentControls(values: $session.draft)
                HStack {
                    Button("Original") { session.draft = .neutral }
                    Spacer()
                    if session.state?.own != nil {
                        Button(session.state?.inherited == nil ? "Remove Settings" : "Use Parent") {
                            session.restore()
                        }
                    }
                }
                if let failure = session.failure { Text(failure).font(.callout) }
                #if os(tvOS)
                    HStack {
                        Button("Cancel") { dismiss() }
                        Button("Save for \(scope)") { save() }.disabled(!session.changed)
                    }
                #endif
            }
            .disabled(session.isSaving)
            .padding()
        }
        .background(PrismediaColor.groupedContentBackground)
    }

    private func save() {
        Task {
            await session.save()
            if !session.isEditing { dismiss() }
        }
    }
}

#Preview {
    VisualFilterEditor(session: VisualFilterSession(), title: "After Dusk", scope: "series", still: Image(systemName: "photo"))
}

extension View {
    /// The picture workspace needs both panes available without a floating sheet over the media.
    func pictureWorkspace<Workspace: View>(
        isPresented: Binding<Bool>, session: VisualFilterSession, @ViewBuilder content: @escaping () -> Workspace
    ) -> some View {
        #if os(macOS)
            sheet(isPresented: isPresented, onDismiss: { session.cancel() }, content: content)
        #else
            fullScreenCover(isPresented: isPresented, onDismiss: { session.cancel() }, content: content)
        #endif
    }
}
