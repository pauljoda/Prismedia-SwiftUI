import Foundation

public struct EntityThumbnail: Identifiable, Decodable, Hashable, Sendable {
    public let id: UUID
    public let kind: EntityKind
    public let title: String
    public let subtitle: String?
    public let summary: String?
    public let parentEntityID: UUID?
    public let parentKind: EntityKind?
    public let sortOrder: Int?
    public let coverURL: String?
    public let coverThumbURL: String?
    public let coverThumb2xURL: String?
    public let hoverKind: EntityThumbnailHoverKind
    public let hoverURL: String?
    public let hoverImages: [EntityThumbnailHoverImage]
    public let meta: [EntityThumbnailMeta]
    public var rating: Int?
    public var isFavorite: Bool
    public var isNsfw: Bool
    public let isOrganized: Bool
    public let isWanted: Bool
    /// Older library responses omit availability. Keep that distinct from a
    /// confirmed missing source when deciding whether to queue a song.
    let sourceMediaAvailability: Bool?
    public var hasSourceMedia: Bool { sourceMediaAvailability ?? false }
    public let latestAcquisitionStatus: AcquisitionStatus?
    public let acquisitionStatuses: [AcquisitionStatus]
    public let wantedStatus: AcquisitionStatus?
    public let createdAt: Date?
    /// Fraction (0...1) watched or read. For a Book with ``progressSeparate`` it is reading alone.
    public let progress: Double?
    /// Whether an unfinished Book keeps reading and listening Separate, so its thumbnail draws
    /// ``progress`` for reading and ``listeningProgress`` for listening instead of one meter.
    public let progressSeparate: Bool
    /// Fraction (0...1) of the audio listened, for a Book with ``progressSeparate``.
    public let listeningProgress: Double?
    public let resumeSeconds: Double?
    public let accessCount: Int?
    /// Length of a video. Photo lists include it; most others leave it out.
    public let durationSeconds: Double?
    public let genres: [String]
    public let referenceCounts: [EntityKindCount]
    public let sharedSourceEpisodes: [EntitySharedSourceEpisode]

    /// Whether the viewer has started this item: watched or read any of it, or listened to a Book that
    /// keeps reading and listening Separate (whose ``progress`` measures reading alone).
    public var hasStartedProgress: Bool {
        (progress ?? 0) > 0 || (progressSeparate && (listeningProgress ?? 0) > 0)
    }

    /// Whether the item is finished. The server marks a Book Separate only while it is unfinished, so
    /// a Separate Book that has read to the end is still in progress.
    public var isFinished: Bool {
        !progressSeparate && (progress ?? 0) >= 1
    }

    /// Whether the item is started but not finished, so it belongs on in-progress shelves and resumes
    /// rather than starts.
    public var isInProgress: Bool {
        hasStartedProgress && !isFinished
    }

    public var bestCoverPath: String? {
        if thumbnailArtworkPresentation.usesBrandPlate {
            return coverURL ?? coverThumb2xURL ?? coverThumbURL
        }
        return coverThumb2xURL ?? coverThumbURL ?? coverURL
    }

    /// Hero artwork must remain an image. `hoverURL` is a preview descriptor
    /// such as an M3U8 or VTT playlist and must never enter an image pipeline.
    public var bestHeroPath: String? {
        hoverImages.first?.path ?? bestCoverPath
    }

    public var trickplayPlaylistPath: String? {
        guard hoverKind == .sprite || hoverKind == .trickplay,
            let hoverURL,
            !hoverURL.isEmpty
        else { return nil }
        return hoverURL
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case kind
        case title
        case subtitle
        case summary
        case description
        case overview
        case parentEntityID = "parentEntityId"
        case parentKind
        case sortOrder
        case coverURL = "coverUrl"
        case coverThumbURL = "coverThumbUrl"
        case coverThumb2xURL = "coverThumb2xUrl"
        case hoverKind
        case hoverURL = "hoverUrl"
        case hoverImages
        case meta
        case rating
        case isFavorite
        case isNsfw
        case isOrganized
        case isWanted
        case hasSourceMedia
        case latestAcquisitionStatus
        case acquisitionStatuses
        case wantedStatus
        case createdAt
        case progress
        case progressSeparate
        case listeningProgress
        case resumeSeconds
        case accessCount
        case durationSeconds
        case genres
        case referenceCounts
        case sharedSourceEpisodes
    }

    public init(
        id: UUID,
        kind: EntityKind,
        title: String,
        subtitle: String? = nil,
        summary: String? = nil,
        parentEntityID: UUID? = nil,
        parentKind: EntityKind? = nil,
        sortOrder: Int? = nil,
        coverURL: String? = nil,
        coverThumbURL: String? = nil,
        coverThumb2xURL: String? = nil,
        hoverKind: EntityThumbnailHoverKind = .none,
        hoverURL: String? = nil,
        hoverImages: [EntityThumbnailHoverImage] = [],
        meta: [EntityThumbnailMeta] = [],
        rating: Int? = nil,
        isFavorite: Bool = false,
        isNsfw: Bool = false,
        isOrganized: Bool = false,
        isWanted: Bool = false,
        hasSourceMedia: Bool? = nil,
        latestAcquisitionStatus: AcquisitionStatus? = nil,
        acquisitionStatuses: [AcquisitionStatus] = [],
        wantedStatus: AcquisitionStatus? = nil,
        createdAt: Date? = nil,
        progress: Double? = nil,
        progressSeparate: Bool = false,
        listeningProgress: Double? = nil,
        resumeSeconds: Double? = nil,
        accessCount: Int? = nil,
        durationSeconds: Double? = nil,
        genres: [String] = [],
        referenceCounts: [EntityKindCount] = [],
        sharedSourceEpisodes: [EntitySharedSourceEpisode] = []
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.summary = summary
        self.parentEntityID = parentEntityID
        self.parentKind = parentKind
        self.sortOrder = sortOrder
        self.coverURL = coverURL
        self.coverThumbURL = coverThumbURL
        self.coverThumb2xURL = coverThumb2xURL
        self.hoverKind = hoverKind
        self.hoverURL = hoverURL
        self.hoverImages = hoverImages
        self.meta = meta
        self.rating = rating
        self.isFavorite = isFavorite
        self.isNsfw = isNsfw
        self.isOrganized = isOrganized
        self.isWanted = isWanted
        sourceMediaAvailability = hasSourceMedia
        self.latestAcquisitionStatus = latestAcquisitionStatus
        self.acquisitionStatuses = acquisitionStatuses
        self.wantedStatus = wantedStatus
        self.createdAt = createdAt
        self.progress = progress
        self.progressSeparate = progressSeparate
        self.listeningProgress = listeningProgress
        self.resumeSeconds = resumeSeconds
        self.accessCount = accessCount
        self.durationSeconds = durationSeconds
        self.genres = genres
        self.referenceCounts = referenceCounts
        self.sharedSourceEpisodes = sharedSourceEpisodes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        kind = try container.decode(EntityKind.self, forKey: .kind)
        title = try container.decode(String.self, forKey: .title)
        subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle)
        summary =
            try container.decodeIfPresent(String.self, forKey: .summary)
            ?? container.decodeIfPresent(String.self, forKey: .description)
            ?? container.decodeIfPresent(String.self, forKey: .overview)
        parentEntityID = try container.decodeIfPresent(UUID.self, forKey: .parentEntityID)
        parentKind = try container.decodeIfPresent(EntityKind.self, forKey: .parentKind)
        sortOrder = try container.decodeFlexibleIntIfPresent(forKey: .sortOrder)
        coverURL = try container.decodeIfPresent(String.self, forKey: .coverURL)
        coverThumbURL = try container.decodeIfPresent(String.self, forKey: .coverThumbURL)
        coverThumb2xURL = try container.decodeIfPresent(String.self, forKey: .coverThumb2xURL)
        hoverKind =
            try container.decodeIfPresent(EntityThumbnailHoverKind.self, forKey: .hoverKind)
            ?? .none
        hoverURL = try container.decodeIfPresent(String.self, forKey: .hoverURL)
        hoverImages = try container.decodeIfPresent([EntityThumbnailHoverImage].self, forKey: .hoverImages) ?? []
        meta = try container.decodeIfPresent([EntityThumbnailMeta].self, forKey: .meta) ?? []
        rating = try container.decodeFlexibleIntIfPresent(forKey: .rating)
        isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        isNsfw = try container.decodeIfPresent(Bool.self, forKey: .isNsfw) ?? false
        isOrganized = try container.decodeIfPresent(Bool.self, forKey: .isOrganized) ?? false
        isWanted = try container.decodeIfPresent(Bool.self, forKey: .isWanted) ?? false
        sourceMediaAvailability = try container.decodeIfPresent(Bool.self, forKey: .hasSourceMedia)
        latestAcquisitionStatus = try container.decodeIfPresent(
            AcquisitionStatus.self, forKey: .latestAcquisitionStatus)
        acquisitionStatuses =
            try container.decodeIfPresent([AcquisitionStatus].self, forKey: .acquisitionStatuses) ?? []
        wantedStatus = try container.decodeIfPresent(AcquisitionStatus.self, forKey: .wantedStatus)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt)
        progress = try container.decodeFlexibleDoubleIfPresent(forKey: .progress)
        progressSeparate = try container.decodeIfPresent(Bool.self, forKey: .progressSeparate) ?? false
        listeningProgress = try container.decodeFlexibleDoubleIfPresent(forKey: .listeningProgress)
        resumeSeconds = try container.decodeFlexibleDoubleIfPresent(forKey: .resumeSeconds)
        accessCount = try container.decodeFlexibleIntIfPresent(forKey: .accessCount)
        durationSeconds = try container.decodeFlexibleDoubleIfPresent(forKey: .durationSeconds)
        genres = try container.decodeIfPresent([String].self, forKey: .genres) ?? []
        referenceCounts = try container.decodeIfPresent([EntityKindCount].self, forKey: .referenceCounts) ?? []
        sharedSourceEpisodes = try container.decodeIfPresent(
            [EntitySharedSourceEpisode].self,
            forKey: .sharedSourceEpisodes
        ) ?? []
    }
}
