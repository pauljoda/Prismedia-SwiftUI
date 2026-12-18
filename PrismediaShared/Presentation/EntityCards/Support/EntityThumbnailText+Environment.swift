import SwiftUI

extension EnvironmentValues {
    @Entry var entityThumbnailShowsText = true
    /// A dashboard shelf can grow vertically to show the complete title.
    @Entry var wrapsShelfTitles = false
    /// The compact library grid has room for a wrapping title and a single line of metadata.
    @Entry var usesLibraryGridCaption = false
}
