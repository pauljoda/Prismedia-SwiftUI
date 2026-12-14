#if DEBUG
    import Foundation

    /// The photos that previews of the Photos section show.
    enum PhotosPreviewLibrary {
        static let userID = id(9_000)

        static let timeline = PhotoTimeline(
            PhotoTimelineResponse(
                days: [
                    ("2026-12-12", 7), ("2026-12-11", 2), ("2026-12-10", 1), ("2026-12-06", 12), ("2026-11-20", 3),
                    ("2026-10-03", 16), ("2025-08-14", 9), ("2025-08-12", 14), ("2024-05-01", 6), (nil, 4),
                ].map { day, count in
                    PhotoTimelineResponse.Day(
                        date: day.flatMap { LocalDay($0) },
                        shapes: (0..<count).map { shapes[($0 + count) % shapes.count] })
                }))

        static let photos = timeline.days.flatMap { day in
            zip(day.positions, day.shapes).map { photo($0, shape: $1, day: day.date) }
        }

        static let libraries = [
            PhotoLibrary(id: id(8_001), label: "Family Photos", isNsfw: false, scanImages: true),
            PhotoLibrary(id: id(8_002), label: "Scans", isNsfw: false, scanImages: true),
        ]

        static let albums = [
            PhotoAlbum(
                id: id(7_001), title: "Birthdays", kind: .album, canEdit: true, photoCount: 40, covers: covers(3)),
            PhotoAlbum(id: id(7_002), title: "Coast", kind: .smart, canEdit: true, photoCount: 120, covers: covers(9)),
            PhotoAlbum(id: id(7_003), title: "For Later", kind: .album, canEdit: true, photoCount: 0),
            PhotoAlbum(
                id: id(7_004), title: "iPhone", kind: .device, location: "Family Photos/iPhone",
                lastBackupAt: Date(timeIntervalSince1970: 1_797_000_000), photoCount: 1_280, covers: covers(14)),
        ]

        static let tags = [
            ("hiking", 185), ("people", 64), ("mountain", 48), ("night", 21), ("rain", 9), ("forest", 4),
        ]
        .enumerated().map { PhotoTag(id: id(6_001 + $0.offset), name: $0.element.0, count: $0.element.1) }

        static let towns = [
            PhotoPlace(name: "Lisbon", area: "Lisboa, Portugal", latitude: 38.72, longitude: -9.14),
            PhotoPlace(name: "Porto", area: "Porto, Portugal", latitude: 41.15, longitude: -8.61),
            PhotoPlace(name: "Reykjavík", area: "Capital Region, Iceland", latitude: 64.15, longitude: -21.94),
        ]

        static let places = zip(towns, [86, 31, 42]).enumerated().map { index, entry in
            PhotoMapPlace(
                name: entry.0.name, latitude: entry.0.latitude, longitude: entry.0.longitude,
                area: area(around: entry.0), count: entry.1, firstDay: LocalDay(year: 2025, month: 8, day: 12),
                lastDay: LocalDay(year: 2025, month: 8, day: 14), cover: photos[index * 5],
                town: PhotoTown(name: entry.0.name ?? "", region: nil, country: entry.0.area, isRenamed: index == 1))
        }

        static let trips = [
            trip(
                "Portugal", LocalDay(year: 2025, month: 8, day: 12), LocalDay(year: 2025, month: 8, day: 14), [0, 1], 41
            ),
            trip("Iceland", LocalDay(year: 2024, month: 5, day: 1), LocalDay(year: 2024, month: 5, day: 1), [2], 2),
        ]

        static let groups = [group([3, 4, 5]), group([20, 21]), group([30, 31, 32, 33])]

        static let counts = PhotoReviewCounts([
            .new: 58, .untagged: 701, .noDate: 127, .noPlace: 312, .similar: 4, .duplicates: 23, .screenshots: 3,
        ])

        static let overview = PhotoMapOverview(
            area: PhotoArea(west: -22, south: 38, east: -8, north: 65), placedCount: 159, unplacedCount: 312,
            days: (1...12).map { .init(date: LocalDay(year: 2025, month: $0, day: 12), count: $0 * 7) })

        static func detail(of photo: EntityThumbnail) throws -> EntityDetail {
            let object: [String: Any] = [
                "id": photo.id.uuidString, "kind": EntityKind.image.rawValue, "title": photo.title,
                "hasSourceMedia": true, "childrenByKind": [], "relationships": [],
                "capabilities": [
                    [
                        "kind": PrismediaContractCodes.CapabilityKind.photoMetadata, "takenAt": "2025-08-14T18:42:00",
                        "utcOffsetMinutes": 60, "cameraMake": "Apple", "cameraModel": "iPhone 17 Pro",
                        "lensModel": "Main Camera", "aperture": 1.8, "exposureSeconds": 0.008, "iso": 64,
                        "focalLengthMm": 6.8, "focalLength35Mm": 24, "latitude": 38.72, "longitude": -9.14,
                        "placeName": "Lisbon, Portugal",
                    ] as [String: Any]
                ],
            ]
            return try PrismediaJSON.decoder().decode(
                EntityDetail.self, from: JSONSerialization.data(withJSONObject: object))
        }

        /// What a review knows about a photo.
        static func subject(setsDate: Bool = false, setsPlace: Bool = false) -> PhotoReviewSubject {
            PhotoReviewSubject(
                photo: photos[4], detail: try? detail(of: photos[4]), tags: ["hiking", "mountain"],
                quickTags: tags.map(\.name), repeatedTags: ["night", "rain"], setsDate: setsDate,
                date: LocalDateTime("2025-08-14T18:42:00") ?? LocalDateTime(date: .now), setsPlace: setsPlace,
                place: towns[0], isPlaceSuggested: true, minutesApart: 12, canKeep: true)
        }

        // MARK: - Making photos

        /// Widths as a percentage of the height.
        private static let shapes = [150, 133, 75, 178, 100, 133, 67]

        private static func id(_ number: Int) -> UUID {
            UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", number)) ?? UUID()
        }

        private static func photo(_ position: Int, shape: Int, day: LocalDay?) -> EntityThumbnail {
            let path = PhotosPreviewArtwork.path(position, shape: shape)
            return EntityThumbnail(
                id: id(position), kind: .image, title: "IMG_\(1_000 + position)", coverURL: path, coverThumbURL: path,
                coverThumb2xURL: path, rating: position % 6 == 0 ? 4 : nil, isFavorite: position % 5 == 0,
                isOrganized: position > 20, hasSourceMedia: true)
        }

        private static func covers(_ first: Int) -> [EntityThumbnail] { Array(photos[first..<first + 4]) }

        private static func area(around town: PhotoPlace) -> PhotoArea {
            PhotoArea(
                west: town.longitude - 1, south: town.latitude - 1, east: town.longitude + 1, north: town.latitude + 1)
        }

        private static func trip(
            _ name: String, _ first: LocalDay, _ last: LocalDay, _ stops: [Int], _ cover: Int
        ) -> PhotoTrip {
            PhotoTrip(
                firstDay: first, lastDay: last, name: name, count: 33, area: area(around: towns[stops[0]]),
                stops: stops.map {
                    .init(name: towns[$0].name, latitude: towns[$0].latitude, longitude: towns[$0].longitude, count: 16)
                }, covers: covers(cover), albumId: nil, isDismissed: false, isRenamed: false)
        }

        private static func group(_ positions: [Int]) -> PhotoReviewGroup {
            PhotoReviewGroup(
                members: positions.enumerated().map { rank, position in
                    PhotoGroupMember(
                        photo: photos[position], takenAt: LocalDateTime("2026-12-06T10:15:0\(rank)"),
                        width: rank == 0 ? 4_032 : 2_016, height: rank == 0 ? 3_024 : 1_512,
                        sizeBytes: Int64(4_200_000 / (rank + 1)), folder: rank == 0 ? "Phone/2026" : "Downloads",
                        sharpness: 80 - rank * 25, hasPlace: rank == 0, tagCount: rank == 0 ? 2 : 0)
                })
        }
    }
#endif
