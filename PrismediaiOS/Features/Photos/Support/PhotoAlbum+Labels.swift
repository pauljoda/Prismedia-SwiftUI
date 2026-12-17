import Foundation

extension PhotoAlbum {
    var photoCountLabel: String {
        photoCount == 1 ? String(localized: "1 photo") : String(localized: "\(photoCount.formatted()) photos")
    }

    var typeLabel: String {
        switch kind {
        case .album, .unknown: String(localized: "Album")
        case .smart: String(localized: "Smart Album")
        case .device: String(localized: "Phone Backup")
        }
    }
}
