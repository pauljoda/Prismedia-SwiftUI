#if os(iOS)
    import SwiftUI

    /// Finds a town by name. Towns are looked up on the person's own server, never elsewhere.
    struct PhotoPlacePicker: View {
        @Environment(\.dismiss) private var dismiss
        @State private var query = ""
        @FocusState private var isSearching: Bool
        @State private var places: [PhotoPlace] = []
        /// The text that ``places`` were found for.
        @State private var found = ""
        @State private var errorMessage: String?
        let service: any PhotoEditing
        var selected: PhotoPlace?
        let choose: (PhotoPlace?) -> Void

        var body: some View {
            List {
                if let selected, text.isEmpty {
                    row(selected) { Image(systemName: "checkmark").foregroundStyle(PrismediaColor.accent) }
                    Button("Remove", systemImage: "xmark") {
                        choose(nil)
                        dismiss()
                    }
                }
                ForEach(text.isEmpty ? [] : places, id: \.self) { place in row(place) { EmptyView() } }
            }
            .overlay { status }
            .navigationTitle("Place")
            .prismediaInlineNavigationTitle()
            .searchable(
                text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Town"
            )
            .searchFocused($isSearching)
            .onAppear { isSearching = true }
            .autocorrectionDisabled()
            .task(id: text) { await search() }
        }

        private var text: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

        @ViewBuilder
        private var status: some View {
            if let errorMessage {
                PrismediaRetryView(title: String(localized: "Couldn’t Search Places"), message: errorMessage) {
                    Task { await search() }
                }
                .padding(PrismediaSpacing.extraLarge)
            } else if !text.isEmpty, found != text, places.isEmpty {
                ProgressView()
            } else if !text.isEmpty, places.isEmpty {
                ContentUnavailableView.search(text: text)
            }
        }

        private func row(_ place: PhotoPlace, @ViewBuilder trailing: () -> some View) -> some View {
            Button {
                choose(place)
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraExtraSmall) {
                        Text(place.name ?? place.area).foregroundStyle(PrismediaColor.textPrimary)
                        if place.name != nil {
                            Text(place.area).font(.footnote).foregroundStyle(PrismediaColor.textSecondary)
                        }
                    }
                    Spacer()
                    trailing()
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }

        private func search() async {
            let text = text
            errorMessage = nil
            guard !text.isEmpty else {
                places = []
                return
            }
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            do {
                let places = try await service.places(matching: text)
                guard !Task.isCancelled else { return }
                self.places = places
                found = text
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }
    }

    #if DEBUG
        #Preview("Photo Place Picker") {
            PhotosPreview { PhotoPlacePicker(service: $0.service, selected: PhotosPreviewLibrary.towns[0]) { _ in } }
        }
    #endif
#endif
