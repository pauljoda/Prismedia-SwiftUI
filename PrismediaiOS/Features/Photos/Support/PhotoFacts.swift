import Foundation

/// When, where, and how a photo was taken, in words. Facts the file does not hold are nil.
struct PhotoFacts {
    let photo: EntityPhotoMetadataCapability

    /// Whether the date is only when the file was last changed.
    var isFileDate: Bool { photo.dateSource == PrismediaContractCodes.PhotoDateSource.fileModified }

    var taken: String? {
        guard let takenAt = photo.takenAt else { return nil }
        return [takenAt.formatted(), photo.utcOffsetMinutes.map(Self.offset)].compactMap { $0 }.joined(separator: " ")
    }

    /// Maker and model. Many cameras repeat the maker in their model: "NIKON CORPORATION" and "NIKON D90".
    var camera: String? {
        guard let make = photo.cameraMake, let model = photo.cameraModel else {
            return photo.cameraModel ?? photo.cameraMake
        }
        let brand = make.split(separator: " ").first.map { $0.lowercased() } ?? ""
        return model.lowercased().hasPrefix(brand) ? model : "\(make) \(model)"
    }

    var exposure: String? {
        // Cameras show longer times in seconds rather than as a fraction.
        let time = photo.exposureSeconds.map {
            $0 < 0.3 && $0 > 0 ? "1/\(Int((1 / $0).rounded())) s" : "\(Self.number($0)) s"
        }
        let facts = [photo.aperture.map { "ƒ/\(Self.number($0))" }, time, photo.iso.map { "ISO \($0)" }]
        return facts.compactMap { $0 }.joined(separator: " · ").nilIfEmpty
    }

    var focalLength: String? {
        let equivalent = photo.focalLength35Mm.map(Self.number)
        guard let actual = photo.focalLengthMm.map(Self.number) else {
            return equivalent.map { String(localized: "\($0) mm equivalent") }
        }
        guard let equivalent, equivalent != actual else { return "\(actual) mm" }
        return String(localized: "\(actual) mm (\(equivalent) mm equivalent)")
    }

    var coordinates: String? {
        guard let latitude = photo.latitude, let longitude = photo.longitude else { return nil }
        func degrees(_ value: Double, _ positive: String, _ negative: String) -> String {
            "\(abs(value).formatted(.number.precision(.fractionLength(5))))° \(value < 0 ? negative : positive)"
        }
        return "\(degrees(latitude, "N", "S")), \(degrees(longitude, "E", "W"))"
    }

    private static func offset(_ minutes: Int) -> String {
        guard minutes != 0 else { return "GMT" }
        let hours = abs(minutes) / 60
        let rest = abs(minutes) % 60
        return "GMT\(minutes < 0 ? "−" : "+")\(hours)" + (rest == 0 ? "" : String(format: ":%02d", rest))
    }

    private static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
    }
}
