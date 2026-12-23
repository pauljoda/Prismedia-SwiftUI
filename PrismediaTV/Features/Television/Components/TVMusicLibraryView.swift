#if os(tvOS)
    import SwiftUI

    /// The remote moves up from the grid to the music sections before returning to the tab bar.
    struct TVMusicLibraryView<Grid: View>: View {
        @Binding var section: TVAppTab
        @ViewBuilder let grid: (TVAppTab) -> Grid
        @State private var sectionFocus = TVTabFocusCoordinator()
        @FocusState private var pickerFocused: Bool

        var body: some View {
            VStack(spacing: PrismediaSpacing.large) {
                Picker("Music library", selection: $section) {
                    ForEach(TVAppCatalog.musicSections) { item in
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
            .background { PrismediaBackdrop() }
            .onChange(of: sectionFocus.requestGeneration) { _, _ in pickerFocused = true }
        }
    }

    #if DEBUG
        #Preview("Music library") {
            @Previewable @State var section = TVAppCatalog.musicSections[0]
            TVMusicLibraryView(section: $section) { item in
                Text(item.title).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    #endif
#endif
