import Foundation

/// When, where, and how a photo was taken, as its file or a person recorded it.
public struct EntityPhotoMetadataCapability: Decodable, Hashable, Sendable {
    /// Local time where the photo was taken.
    public let takenAt: LocalDateTime?
    public let utcOffsetMinutes: Int?
    public let dateSource: String?
    public let cameraMake: String?
    public let cameraModel: String?
    public let lensModel: String?
    public let aperture: Double?
    public let exposureSeconds: Double?
    public let iso: Int?
    public let focalLengthMm: Double?
    public let focalLength35Mm: Double?
    public let latitude: Double?
    public let longitude: Double?
    public let placeName: String?

    private enum CodingKeys: String, CodingKey {
        case takenAt, utcOffsetMinutes, dateSource, cameraMake, cameraModel, lensModel, aperture, exposureSeconds, iso
        case focalLengthMm, focalLength35Mm, latitude, longitude, placeName
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        takenAt = try container.decodeIfPresent(LocalDateTime.self, forKey: .takenAt)
        utcOffsetMinutes = try container.decodeFlexibleIntIfPresent(forKey: .utcOffsetMinutes)
        dateSource = try container.decodeIfPresent(String.self, forKey: .dateSource)
        cameraMake = try container.decodeIfPresent(String.self, forKey: .cameraMake)
        cameraModel = try container.decodeIfPresent(String.self, forKey: .cameraModel)
        lensModel = try container.decodeIfPresent(String.self, forKey: .lensModel)
        aperture = try container.decodeFlexibleDoubleIfPresent(forKey: .aperture)
        exposureSeconds = try container.decodeFlexibleDoubleIfPresent(forKey: .exposureSeconds)
        iso = try container.decodeFlexibleIntIfPresent(forKey: .iso)
        focalLengthMm = try container.decodeFlexibleDoubleIfPresent(forKey: .focalLengthMm)
        focalLength35Mm = try container.decodeFlexibleDoubleIfPresent(forKey: .focalLength35Mm)
        latitude = try container.decodeFlexibleDoubleIfPresent(forKey: .latitude)
        longitude = try container.decodeFlexibleDoubleIfPresent(forKey: .longitude)
        placeName = try container.decodeIfPresent(String.self, forKey: .placeName)
    }
}
