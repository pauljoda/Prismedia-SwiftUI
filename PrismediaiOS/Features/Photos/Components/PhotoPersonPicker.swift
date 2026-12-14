#if os(iOS)
    import SwiftUI

    /// Finds someone who is in the library.
    struct PhotoPersonPicker: View {
        @Environment(\.dismiss) private var dismiss
        @State private var people: [String]?
        @State private var query = ""
        let service: any PhotoAlbumServicing
        /// Names that are not offered.
        let excluded: Set<String>
        let add: (String) -> Void

        var body: some View {
            List(shown, id: \.self) { name in
                Button {
                    add(name)
                    dismiss()
                } label: {
                    Text(name).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .overlay {
                if people == nil {
                    ProgressView()
                } else if shown.isEmpty {
                    ContentUnavailableView("No People", systemImage: "person.2")
                }
            }
            .navigationTitle("Add Person")
            .prismediaInlineNavigationTitle()
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name")
            .autocorrectionDisabled()
            .task(id: query) {
                if people != nil { try? await Task.sleep(for: .milliseconds(200)) }
                guard !Task.isCancelled else { return }
                let found = (try? await service.people(matching: query)) ?? []
                if !Task.isCancelled { people = found }
            }
        }

        private var shown: [String] { (people ?? []).filter { !excluded.contains($0) } }
    }

    #if DEBUG
        #Preview("Photo Person Picker") {
            PhotosPreview { PhotoPersonPicker(service: $0.service, excluded: ["Ana"]) { _ in } }
        }
    #endif
#endif
