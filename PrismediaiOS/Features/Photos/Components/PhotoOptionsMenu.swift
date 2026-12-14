#if os(iOS)
    import SwiftUI

    /// Size and filters of the photos on a page.
    struct PhotoOptionsMenu: View {
        /// Size of the photos, or nil on a page where it cannot be changed.
        let density: Binding<PhotoDensity>?
        @Binding var filters: PhotoFilters
        let libraries: [PhotoLibrary]
        let isAdministrator: Bool
        let allowsNsfwContent: Bool

        var body: some View {
            Menu("Options", systemImage: filters == PhotoFilters() ? "ellipsis" : "line.3.horizontal.decrease") {
                if let density {
                    ControlGroup {
                        Button("Smaller", systemImage: "minus.magnifyingglass") { resize(density, \.smaller) }
                            .disabled(density.wrappedValue.smaller == nil)
                        Button("Larger", systemImage: "plus.magnifyingglass") { resize(density, \.larger) }
                            .disabled(density.wrappedValue.larger == nil)
                    }
                    .menuActionDismissBehavior(.disabled)
                }

                Section("Show") {
                    Toggle("Favorites", systemImage: "heart", isOn: flag(\.isFavorite, is: true))
                    Picker("Rating", systemImage: "star", selection: rating) {
                        Text("Any").tag(PhotoRatingFilter.any)
                        ForEach(1...5, id: \.self) { stars in
                            Text(verbatim: String(repeating: "★", count: stars) + (stars < 5 ? "+" : ""))
                                .accessibilityLabel("\(stars) stars or more")
                                .tag(PhotoRatingFilter.atLeast(stars))
                        }
                        Text("No Rating").tag(PhotoRatingFilter.unrated)
                    }
                    .pickerStyle(.menu)
                    if isAdministrator {
                        Toggle("New", systemImage: "sparkles", isOn: flag(\.isOrganized, is: false))
                    }
                    if allowsNsfwContent {
                        Toggle("NSFW", systemImage: "eye.slash", isOn: flag(\.isNsfw, is: true))
                    }
                    if libraries.count > 1 {
                        Picker("Library", systemImage: "externaldrive", selection: $filters.libraryID) {
                            Text("All").tag(UUID?.none)
                            ForEach(libraries) { library in
                                Text(library.label).tag(UUID?.some(library.id))
                            }
                        }
                        .pickerStyle(.menu)
                    }
                }
                if filters != PhotoFilters() {
                    Button("Clear Filters", systemImage: "xmark") { filters = PhotoFilters() }
                }
            }
            .accessibilityIdentifier("photos.options")
        }

        private func resize(_ density: Binding<PhotoDensity>, _ next: KeyPath<PhotoDensity, PhotoDensity?>) {
            if let next = density.wrappedValue[keyPath: next] { density.wrappedValue = next }
        }

        private func flag(_ field: WritableKeyPath<PhotoFilters, Bool?>, is value: Bool) -> Binding<Bool> {
            Binding {
                filters[keyPath: field] == value
            } set: {
                filters[keyPath: field] = $0 ? value : nil
            }
        }

        private var rating: Binding<PhotoRatingFilter> {
            Binding {
                filters.isUnrated ? .unrated : filters.ratingMinimum.map(PhotoRatingFilter.atLeast) ?? .any
            } set: { choice in
                filters.isUnrated = choice == .unrated
                filters.ratingMinimum = if case .atLeast(let stars) = choice { stars } else { nil }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Options") {
            @Previewable @State var filters = PhotoFilters()
            PhotosPreview { _ in
                Menu("Options") {
                    PhotoOptionsMenu(
                        density: .constant(.initial), filters: $filters, libraries: PhotosPreviewLibrary.libraries,
                        isAdministrator: true,
                        allowsNsfwContent: false)
                }
            }
        }
    #endif
#endif
