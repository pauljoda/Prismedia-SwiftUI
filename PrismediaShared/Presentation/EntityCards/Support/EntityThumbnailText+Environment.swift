import SwiftUI

extension EnvironmentValues {
    /// Keep artwork badges clear of the thumbnail’s action menu.
    @Entry var thumbnailHasMenu = false
    @Entry var entityThumbnailShowsText = true
    /// A dashboard shelf can grow vertically to show the complete title.
    @Entry var wrapsShelfTitles = false
    /// The compact library grid has room for a wrapping title and a single line of metadata.
    @Entry var usesLibraryGridCaption = false
}
