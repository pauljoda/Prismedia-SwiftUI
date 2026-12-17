#if os(tvOS)
    import SwiftUI

    /// Keep the active photo and its neighbours loaded across page boundaries.
    struct TVPhotoViewer: View {
        @Environment(\.scenePhase) private var phase
        @State private var position: Int
        @State private var playing: Bool
        @State private var showsPosition = false
        @State private var content: EntityMediaContentLoader
        @State private var exports = EntityImageExportStore()
        let store: PhotoTimelineStore

        init(store: PhotoTimelineStore, start: TVPhotoPresentation, dependencies: EntityDetailDependencies) {
            self.store = store
            _position = State(initialValue: start.position)
            _playing = State(initialValue: start.autoplay)
            _content = State(initialValue: EntityMediaContentLoader(
                detailLoader: dependencies.detailLoader,
                sourceLoader: dependencies.imageSourceLoader,
                retainedItems: []
            ))
        }

        var body: some View {
            ZStack {
                PrismediaColor.background
                if let photo = store.photo(at: position) {
                    EntityImageViewerPage(
                        item: photo, initialDetail: nil, contentLoader: content, exportStore: exports,
                        isActive: true, showsControls: false
                    )
                    .id(photo.id)
                } else if let error = store.photoError {
                    ContentUnavailableView("Couldn’t Load Photo", systemImage: "photo", description: Text(error))
                } else {
                    ProgressView()
                }
            }
            .ignoresSafeArea()
            .focusable()
            .focusEffectDisabled()
            .accessibilityLabel(store.photo(at: position)?.title ?? "Photo")
            .accessibilityValue("\(position + 1) of \(store.timeline.total)")
            .accessibilityIdentifier("tv.photos.viewer")
            .onMoveCommand { direction in
                switch direction {
                case .left: step(-1)
                case .right: step(1)
                default: break
                }
            }
            .onPlayPauseCommand { playing.toggle() }
            .onTapGesture { playing.toggle() }
            .overlay(alignment: .bottom) {
                if showsPosition {
                    Label("\(position + 1) of \(store.timeline.total)", systemImage: "pause.fill")
                        .font(.caption.monospacedDigit())
                        .padding(PrismediaSpacing.large)
                        .background(.regularMaterial, in: Capsule())
                        .padding(.bottom, PrismediaSpacing.screen)
                }
            }
            .task(id: playing ? nil : position) {
                showsPosition = !playing
                guard !playing else { return }
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                showsPosition = false
            }
            .task(id: store.need(position)) { await prepare() }
            .task(id: playing && phase == .active ? position : nil) {
                guard playing, phase == .active else { return }
                do { try await Task.sleep(for: .seconds(6)) } catch { return }
                if position + 1 < store.timeline.total { position += 1 } else { playing = false }
            }
            .onDisappear { Task { await exports.removeAll() } }
        }

        private func step(_ offset: Int) {
            playing = false
            if (0..<store.timeline.total).contains(position + offset) { position += offset }
        }

        private func prepare() async {
            store.viewedPosition = position
            let range = max(0, position - 1)..<min(position + 2, store.timeline.total)
            await store.loadPhotos(at: range)
            guard !Task.isCancelled, let photo = store.photo(at: position) else { return }
            let sequence = EntityMediaSequence(items: range.compactMap { store.photo(at: $0) })
            await content.prepare(activeEntityID: photo.id, sequence: sequence)
        }
    }
#endif
