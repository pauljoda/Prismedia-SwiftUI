#if os(iOS)
    import SwiftUI

    /// Goes through the photos of a list one at a time.
    struct PhotoReviewDeckView: View {
        @Environment(PrismediaAppRouter.self) private var router
        @Environment(PhotosPresenter.self) private var presenter
        @State private var session: PhotoReviewSession
        @State private var confirmsKeepingAll = false
        let photos: PhotosDependencies

        init(list: PhotoReviewList, photos: PhotosDependencies) {
            self.photos = photos
            _session = State(
                initialValue: photos.continuity.state(of: list)
                    ?? PhotoReviewSession(list: list, photos: photos))
        }

        var body: some View {
            VStack(spacing: PrismediaSpacing.medium) {
                if let loadError = session.loadError {
                    PrismediaRetryView(title: String(localized: "Couldn’t Load Photos"), message: loadError) {
                        Task { await session.loadMore() }
                    }
                    .padding(.horizontal, PrismediaSpacing.large)
                }
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .prismediaScreenBackground()
            .navigationTitle(session.list.title)
            .prismediaInlineNavigationTitle()
            .toolbar { toolbar }
            .toolbarVisibility(.hidden, for: .tabBar)
            .task { await session.load() }
            .task(id: session.next.map(\.id)) {
                guard !session.next.isEmpty else { return }
                async let quickTags: Void = facts.loadQuickTags()
                for photo in session.next {
                    await facts.load(photo, suggestsPlace: session.list == .noPlace)
                }
                await quickTags
            }
            .carried(session, as: session.list, in: photos)
            .onDisappear { if session.history.hasChanges { photos.detail.onEntityMutated() } }
            .saveAlert(for: session.history)
            .alert("Keep All \(session.left) New Photos?", isPresented: $confirmsKeepingAll) {
                Button("Cancel", role: .cancel) {}
                Button("Keep All") { Task { await session.keepAll() } }
            } message: {
                Text("This cannot be undone.")
            }
        }

        @ViewBuilder
        private var content: some View {
            if let photo = session.photo {
                if photos.isCompact {
                    VStack(spacing: PrismediaSpacing.medium) {
                        stage(photo)
                        PhotoReviewControls(subject: subject(photo)) { perform($0, on: photo) }
                    }
                    .padding(.bottom, PrismediaSpacing.small)
                } else {
                    PhotoReviewWorkspace {
                        VStack(spacing: PrismediaSpacing.medium) {
                            stage(photo)
                            PhotoReviewStrip(entries: session.entries, index: session.index) { session.goTo($0) }
                        }
                    } panel: { isTall in
                        PhotoReviewPanel(subject: subject(photo), isTall: isTall) { perform($0, on: photo) }
                    }
                }
            } else if session.isFinished {
                finished
            } else if session.loadError == nil {
                PrismediaLoadingView("Loading Photos")
            } else {
                Spacer()
            }
        }

        private func stage(_ photo: EntityThumbnail) -> some View {
            PhotoReviewStage(
                photo: photo, sourceLoader: photos.detail.imageSourceLoader, canKeep: canKeep, keep: keep,
                trash: { decide { await session.moveToTrash() } }
            ) {
                presenter.showCover(PhotoPreviewView([photo], opening: 0, photos: photos))
            }
            .id(photo.id)
            .transition(.opacity)
        }

        private func subject(_ photo: EntityThumbnail) -> PhotoReviewSubject {
            PhotoReviewSubject(
                photo: photo, detail: facts.details[photo.id], tags: tags, quickTags: facts.quickTags,
                repeatedTags: session.draft.lastTags, setsDate: session.list == .noDate, date: date,
                setsPlace: session.list == .noPlace, place: place,
                isPlaceSuggested: session.draft.place == nil && place != nil, minutesApart: minutesApart,
                canKeep: canKeep)
        }

        private func perform(_ action: PhotoReviewAction, on photo: EntityThumbnail) {
            switch action {
            case .keep: keep()
            case .skip: decide { await session.skip() }
            case .trash: decide { await session.moveToTrash() }
            case .favorite: toggleFavorite(photo)
            case .rate(let rating): rate(photo, rating)
            case .tag(let added, let removed): changeTags(adding: added, removing: removed)
            case .addTag:
                pick(PhotoTagPicker(service: photos.service, excluded: Set(tags ?? [])) { changeTags(adding: [$0]) })
            case .date(let date): session.draft.date = date
            case .choosePlace: pick(PhotoPlacePicker(service: photos.service) { session.draft.place = $0 })
            }
        }

        private var finished: some View {
            let (kept, trashed, skipped) = (session.count(.kept), session.count(.trashed), session.count(.skipped))
            let results = [
                kept > 0 ? String(localized: "\(kept) Kept") : nil,
                trashed > 0 ? String(localized: "\(trashed) in Trash") : nil,
                skipped > 0 ? String(localized: "\(skipped) Skipped") : nil,
            ].compactMap(\.self)
            return ContentUnavailableView {
                Label(
                    results.isEmpty ? String(localized: "Nothing to Review") : results.formatted(.list(type: .and)),
                    systemImage: "checkmark")
            } actions: {
                HStack(spacing: PrismediaSpacing.medium) {
                    if skipped > 0 {
                        PrismediaButton(String(localized: "Start Again")) { Task { await session.restart() } }
                    }
                    if trashed > 0 {
                        PrismediaButton(String(localized: "Open Trash")) {
                            router.open(page: PhotosRoute.reviewPage(.trash))
                        }
                    }
                }
                .padding(.top, PrismediaSpacing.medium)
            }
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            ToolbarItem(placement: .principal) {
                PhotoReviewTitle(list: session.list, left: session.left)
            }
            ToolbarItemGroup(placement: .primaryAction) {
                PrismediaToolbarActionButton("Undo", systemImage: "arrow.uturn.backward") {
                    session.draft.clear()
                    Task { await session.history.undo() }
                }
                .disabled(!session.history.canUndo)
                .accessibilityIdentifier("photos.review.undo")
                if session.list == .new, session.left > 1 {
                    Menu("More", systemImage: "ellipsis") {
                        Button("Keep All", systemImage: "checkmark.circle") { confirmsKeepingAll = true }
                    }
                }
            }
        }

        private func pick(_ picker: some View) {
            presenter.showSheet(
                NavigationStack {
                    picker.toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            PrismediaToolbarActionButton("Cancel", systemImage: "xmark", action: presenter.closeSheet)
                        }
                    }
                })
        }

        // MARK: - What the photo gets

        private var facts: PhotoReviewFacts { session.facts }

        private var tags: [String]? { session.photo.flatMap { facts.tags[$0.id] } }

        /// Starts with the date of the file, then with the one that was given last.
        private var date: LocalDateTime {
            let recorded = session.photo.flatMap { facts.details[$0.id] }?
                .capability(EntityPhotoMetadataCapability.self)?.takenAt
            return session.draft.date ?? recorded ?? session.draft.lastDate ?? .now()
        }

        private var suggestion: PhotoPlaceSuggestion? { session.photo.flatMap { facts.suggestions[$0.id] } }

        /// The last place is only offered once it is known that no other photo gives a better hint.
        private var place: PhotoPlace? {
            session.draft.place ?? suggestion.flatMap { $0.place ?? session.draft.lastPlace }
        }

        private var minutesApart: Int? { session.draft.place == nil ? suggestion?.minutesApart : nil }

        private var canKeep: Bool { session.list != .noPlace || place != nil }

        private func keep() {
            guard canKeep else { return }
            switch session.list {
            case .noDate:
                let date = date
                session.draft.lastDate = date
                decide { await session.keep(takenAt: date) }
            case .noPlace:
                guard let place else { return }
                session.draft.lastPlace = place
                decide { await session.keep(place: place) }
            default:
                decide { await session.keep() }
            }
        }

        private func decide(_ decision: @escaping () async -> Void) {
            if let tags, !tags.isEmpty { session.draft.lastTags = tags }
            session.draft.clear()
            Task { await decision() }
        }

        // MARK: - Changes

        private func toggleFavorite(_ photo: EntityThumbnail) {
            let isFavorite = !photo.isFavorite
            change(photo, \.isFavorite, to: isFavorite) {
                try await photos.service.setFavorite(isFavorite, photoIDs: [photo.id])
            }
        }

        private func rate(_ photo: EntityThumbnail, _ rating: Int?) {
            change(photo, \.rating, to: rating) { try await photos.service.rate([photo.id], rating) }
        }

        /// Shows a change at once and takes it back if it could not be saved.
        private func change<Value>(
            _ photo: EntityThumbnail, _ field: WritableKeyPath<EntityThumbnail, Value>, to value: Value,
            save: @escaping PhotoReviewHistory.Step
        ) {
            session.update(photo.id) { $0[keyPath: field] = value }
            Task {
                if await !session.history.attempt(save) {
                    session.update(photo.id) { $0[keyPath: field] = photo[keyPath: field] }
                }
            }
        }

        private func changeTags(adding added: [String], removing removed: [String] = []) {
            guard let photo = session.photo else { return }
            Task {
                await session.history.attempt {
                    try await facts.changeTags(of: photo.id, adding: added, removing: removed)
                }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Review") {
            PhotosPreview { PhotoReviewDeckView(list: .new, photos: $0) }
        }

        #Preview("Photo Review, Empty") {
            PhotosPreview(.empty) { PhotoReviewDeckView(list: .new, photos: $0) }
        }

        #Preview("Photo Review, Error") {
            PhotosPreview(.failure) { PhotoReviewDeckView(list: .new, photos: $0) }
        }

        #Preview("Photo Review, No Date") {
            PhotosPreview { PhotoReviewDeckView(list: .noDate, photos: $0) }
        }
    #endif
#endif
