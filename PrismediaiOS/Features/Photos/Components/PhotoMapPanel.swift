#if os(iOS)
    import SwiftUI

    /// The photos of one place or trip beside the map. On phones they are a strip below it.
    struct PhotoMapPanel: View {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @Environment(PhotosPresenter.self) private var presenter
        @State private var store: PhotoTimelineStore
        let title: String
        let days: PhotoDayRange?
        let filters: PhotoFilters
        let photos: PhotosDependencies
        let isWide: Bool
        /// Changes the title, or nil if it cannot be changed.
        let rename: PhotoRenameButton?
        /// Opens the same photos as a page of their own.
        let open: () -> Void
        let close: () -> Void

        private static let stripHeight: CGFloat = 104
        private static let gap: CGFloat = 3

        init(
            title: String, days: PhotoDayRange?, filters: PhotoFilters, photos: PhotosDependencies, isWide: Bool,
            rename: PhotoRenameButton?, open: @escaping () -> Void, close: @escaping () -> Void
        ) {
            self.title = title
            self.days = days
            self.filters = filters
            self.photos = photos
            self.isWide = isWide
            self.rename = rename
            self.open = open
            self.close = close
            _store = State(initialValue: PhotoTimelineStore(service: photos.service))
        }

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                header
                if case .failed(let message) = store.phase {
                    PrismediaRetryView(title: String(localized: "Couldn’t Load Photos"), message: message) {
                        Task { await store.reload() }
                    }
                    .padding([.horizontal, .bottom], PrismediaSpacing.large)
                } else if isWide {
                    grid
                } else {
                    strip
                }
            }
            .padding(.top, PrismediaSpacing.medium)
            .task(id: environment.contentRevision) { await store.load(filters) }
            .accessibilityIdentifier("photos.map.panel")
        }

        private var header: some View {
            HStack(spacing: PrismediaSpacing.small) {
                Button(action: open) {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                        HStack(spacing: PrismediaSpacing.extraSmall) {
                            Text(title).font(.headline).lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(PrismediaColor.textSecondary)
                        }
                        ViewThatFits(in: .horizontal) {
                            Text(facts.joined(separator: " · "))
                            VStack(alignment: .leading) {
                                ForEach(facts, id: \.self) { Text($0) }
                            }
                        }
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                        .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                rename
                Button("Close", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .foregroundStyle(PrismediaColor.textSecondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .buttonStyle(.plain)
            }
            .padding(.leading, PrismediaSpacing.large)
            .padding(.trailing, PrismediaSpacing.small)
        }

        private var facts: [String] {
            let count = store.phase == .ready ? store.timeline.total.formatted() : "…"
            return [days.map(PhotoDateText.days), count].compactMap(\.self)
        }

        private var strip: some View {
            ScrollView(.horizontal) {
                LazyHStack(spacing: Self.gap) {
                    ForEach(0..<store.timeline.total, id: \.self) { position in
                        photo(at: position, size: CGSize(width: Self.stripHeight, height: Self.stripHeight))
                    }
                }
            }
            .frame(height: Self.stripHeight)
            .contentMargins(.horizontal, PrismediaSpacing.large, for: .scrollContent)
            .scrollIndicators(.hidden)
            .padding(.bottom, PrismediaSpacing.large)
        }

        private var grid: some View {
            GeometryReader { geometry in
                let columns = max(2, Int(geometry.size.width / 120))
                let side = ((geometry.size.width - Self.gap * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
                ScrollView {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.fixed(side), spacing: Self.gap), count: columns),
                        spacing: Self.gap
                    ) {
                        ForEach(0..<store.timeline.total, id: \.self) { position in
                            photo(at: position, size: CGSize(width: side, height: side))
                        }
                    }
                }
            }
        }

        private func photo(at position: Int, size: CGSize) -> some View {
            Button {
                presenter.open(position, of: store, photos: photos)
            } label: {
                PhotoTile(photo: store.photo(at: position), size: size)
            }
            .buttonStyle(.plain)
            .photoTile(at: position, of: store)
            .task(id: store.need(position)) { await store.loadPhotos(at: position..<position + 1) }
        }
    }

    #if DEBUG
        #Preview("Photo Map Panel") {
            PhotosPreview { photos in
                PhotoMapPanel(
                    title: "Portugal", days: PhotosPreviewLibrary.trips[0].days, filters: PhotoFilters(),
                    photos: photos, isWide: false,
                    rename: PhotoRenameButton(title: "Rename Trip", name: "Portugal", isRenamed: false) { _ in },
                    open: {}, close: {})
            }
        }
    #endif
#endif
