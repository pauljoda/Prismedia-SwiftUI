public enum AppDestinationContent: Hashable, Sendable {
    case dashboard
    case favorites
    case playbackStatistics
    case entityList(EntityListDestination)
    case administration(AdministrativeDestination)
    #if os(iOS) || os(macOS)
        case manage(ManageDestination)
        case releaseCalendar
    #endif
    #if os(iOS)
        case attention
        case photos(PhotosDestination)
    #endif
}
