struct PhotoDayCovers: Decodable, Sendable {
    struct Cover: Decodable, Sendable {
        let date: LocalDay
        let photo: EntityThumbnail
    }

    let covers: [Cover]
}
