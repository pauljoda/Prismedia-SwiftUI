import Foundation

/// Names for backed-up files. Originals keep their camera name; an edited version gets the name Image
/// Capture gives it, so `IMG_0001.HEIC` and its edit `IMG_E0001.JPG` sit in the same folder.
enum PhotoBackupFileNaming {
    private static let cameraPrefix = "IMG_"

    static func original(_ name: String, fallbackExtension: String?) -> String {
        let cleaned =
            name
            .components(separatedBy: CharacterSet(charactersIn: "/\\:").union(.controlCharacters))
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespaces)
        let visible = String(cleaned.drop { $0 == "." })
        let named = visible.isEmpty ? "Photo" : visible
        guard (named as NSString).pathExtension.isEmpty, let fallbackExtension else { return named }
        return "\(named).\(fallbackExtension.uppercased())"
    }

    static func edit(ofOriginal original: String, fileExtension: String) -> String {
        let stem = (original as NSString).deletingPathExtension
        let editedStem =
            stem.hasPrefix(cameraPrefix)
            ? "\(cameraPrefix)E\(stem.dropFirst(cameraPrefix.count))"
            : "\(stem)_E"
        return "\(editedStem).\(fileExtension.uppercased())"
    }
}
