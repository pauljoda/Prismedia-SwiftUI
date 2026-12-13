#if os(iOS)
    import SwiftUI

    /// Size and filters of the photos on a page.
    struct PhotoOptionsMenu: View {
        @Binding var density: PhotoDensity
        @Binding var filters: PhotoFilters
        let libraries: [PhotoLibrary]
        let isAdministrator: Bool
        let allowsNsfwContent: Bool

        var body: some View {
            Menu("Options", systemImage: filters == PhotoFilters() ? "ellipsis" : "line.3.horizontal.decrease") {
                ControlGroup {
                    Button("Smaller", systemImage: "minus.magnifyingglass") { density = density.smaller ?? density }
                        .disabled(density.smaller == nil)
                    Button("Larger", systemImage: "plus.magnifyingglass") { density = density.larger ?? density }
                        .disabled(density.larger == nil)
                }
                .menuActionDismissBehavior(.disabled)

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
#endif
