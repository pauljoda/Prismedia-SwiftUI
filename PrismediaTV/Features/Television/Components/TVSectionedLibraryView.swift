#if os(tvOS)
    import SwiftUI

    /// The remote moves up from the grid to the section picker before returning to the tab bar.
    struct TVSectionedLibraryView<Grid: View>: View {
        let title: String
        let sections: [TVAppTab]
        @Binding var section: TVAppTab
        @ViewBuilder let grid: (TVAppTab) -> Grid
        @State private var sectionFocus = TVTabFocusCoordinator()
        @FocusState private var pickerFocused: Bool

        var body: some View {
            VStack(spacing: PrismediaSpacing.large) {
                Picker(title, selection: $section) {
                    ForEach(sections) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .focused($pickerFocused)
                .padding(.horizontal, PrismediaLayout.televisionContentInset)

                grid(section)
                    .id(section.id)
                    .environment(sectionFocus)
            }
            .onChange(of: sectionFocus.requestGeneration) { _, _ in pickerFocused = true }
        }
    }

    #if DEBUG
        #Preview("Music library") {
            @Previewable @State var section = TVAppCatalog.musicSections[0]
            TVSectionedLibraryView(title: "Music library", sections: TVAppCatalog.musicSections, section: $section) { item in
                Text(item.title).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    #endif
#endif
