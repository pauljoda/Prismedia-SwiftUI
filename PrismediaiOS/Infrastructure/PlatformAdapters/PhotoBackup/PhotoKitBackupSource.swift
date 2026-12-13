#if os(iOS)
    import CryptoKit
    import Foundation
    import Photos
    import UniformTypeIdentifiers

    /// Reads the device's photo library. Items shared into it from albums or synced from a computer are
    /// left out, and so is the hidden album.
    struct PhotoKitBackupSource: PhotoBackupSource {
        func access() -> PhotoLibraryAccess {
            PhotoLibraryAccess(PHPhotoLibrary.authorizationStatus(for: .readWrite))
        }

        func requestAccess() async -> PhotoLibraryAccess {
            PhotoLibraryAccess(await PHPhotoLibrary.requestAuthorization(for: .readWrite))
        }

        func assets() async -> [PhotoBackupAsset] {
            let options = PHFetchOptions()
            options.includeAssetSourceTypes = [.typeUserLibrary]
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
            options.predicate = NSPredicate(
                format: "mediaType == %d OR mediaType == %d",
                PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
            var assets: [PhotoBackupAsset] = []
            PHAsset.fetchAssets(with: options).enumerateObjects { asset, _, _ in
                assets.append(
                    PhotoBackupAsset(
                        id: asset.localIdentifier,
                        modifiedAt: asset.modificationDate,
                        isVideo: asset.mediaType == .video,
                        isLivePhoto: asset.mediaSubtypes.contains(.photoLive),
                        isEdited: asset.hasAdjustments
                    ))
            }
            return assets
        }

        func export(
            _ asset: PhotoBackupAsset,
            part: PhotoBackupPart,
            to directory: URL
        ) async throws -> [PhotoBackupExport] {
            guard
                let libraryAsset = PHAsset.fetchAssets(withLocalIdentifiers: [asset.id], options: nil).firstObject
            else { throw PhotoBackupExportError() }
            let resources = PHAssetResource.assetResources(for: libraryAsset)
            let files = Self.files(for: part, isVideo: asset.isVideo, in: resources)
            // Some edits, such as a slow-motion range, have no rendered file of their own.
            guard !files.isEmpty || part != .original else { throw PhotoBackupExportError() }

            var exports: [PhotoBackupExport] = []
            for (resource, name) in files {
                let destination = directory.appending(path: UUID().uuidString)
                let (size, hash) = try await PhotoResourceWriter(destination: destination).write(resource)
                exports.append(
                    PhotoBackupExport(
                        fileURL: destination,
                        name: name,
                        sizeBytes: size,
                        sha256: hash,
                        capturedAt: libraryAsset.creationDate
                    ))
            }
            return exports
        }

        private static func files(
            for part: PhotoBackupPart,
            isVideo: Bool,
            in resources: [PHAssetResource]
        ) -> [(PHAssetResource, String)] {
            let rendered = resources.first { $0.type == (isVideo ? .fullSizeVideo : .fullSizePhoto) }
            let original = resources.first { $0.type == (isVideo ? .video : .photo) } ?? rendered
            switch part {
            case .original:
                let raw = isVideo ? nil : resources.first { $0.type == .alternatePhoto }
                return [original, raw].compactMap { $0 }.map { ($0, originalName($0)) }
            case .liveVideo:
                return resources.first { $0.type == .pairedVideo }.map { [($0, originalName($0))] } ?? []
            case .edit:
                guard let rendered, let original else { return [] }
                let fileExtension =
                    preferredExtension(rendered) ?? (rendered.originalFilename as NSString).pathExtension
                let name = PhotoBackupFileNaming.edit(
                    ofOriginal: originalName(original), fileExtension: fileExtension)
                return [(rendered, name)]
            }
        }

        private static func originalName(_ resource: PHAssetResource) -> String {
            PhotoBackupFileNaming.original(
                resource.originalFilename, fallbackExtension: preferredExtension(resource))
        }

        private static func preferredExtension(_ resource: PHAssetResource) -> String? {
            let type = UTType(resource.uniformTypeIdentifier)
            return type == .jpeg ? "jpg" : type?.preferredFilenameExtension
        }
    }

    extension PhotoLibraryAccess {
        fileprivate init(_ status: PHAuthorizationStatus) {
            self =
                switch status {
                case .authorized: .full
                case .limited: .limited
                case .notDetermined: .undetermined
                case .denied, .restricted: .denied
                @unknown default: .denied
                }
        }
    }
#endif
