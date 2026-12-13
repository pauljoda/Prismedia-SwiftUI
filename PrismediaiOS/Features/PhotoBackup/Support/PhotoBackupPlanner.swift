import Foundation

/// Decides what still has to be sent.
enum PhotoBackupPlanner {
    /// Items the choices include, whether or not they are backed up.
    static func included(
        _ assets: [PhotoBackupAsset],
        configuration: PhotoBackupConfiguration
    ) -> [PhotoBackupAsset] {
        configuration.includesVideos ? assets : assets.filter { !$0.isVideo }
    }

    /// Items with missing parts, in the order given.
    static func pending(
        _ assets: [PhotoBackupAsset],
        ledger: PhotoBackupLedger,
        configuration: PhotoBackupConfiguration
    ) -> [PhotoBackupItem] {
        included(assets, configuration: configuration).compactMap { asset in
            let parts = PhotoBackupPart.allCases.filter { part in
                switch part {
                case .original:
                    !ledger.contains(asset.id, part: .original)
                case .liveVideo:
                    asset.isLivePhoto && configuration.includesLivePhotoVideos
                        && !ledger.contains(asset.id, part: .liveVideo)
                case .edit:
                    // The modification date also moves for changes such as favoriting. Sending the
                    // edit again is then harmless: the server recognizes the identical file.
                    asset.isEdited && !ledger.contains(asset.id, part: .edit, modifiedAt: asset.modifiedAt)
                }
            }
            return parts.isEmpty ? nil : PhotoBackupItem(asset: asset, parts: parts)
        }
    }
}
