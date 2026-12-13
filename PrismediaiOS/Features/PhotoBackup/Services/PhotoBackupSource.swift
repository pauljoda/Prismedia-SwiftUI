import Foundation

/// The device's photo library, read only.
protocol PhotoBackupSource: Sendable {
    func access() -> PhotoLibraryAccess
    func requestAccess() async -> PhotoLibraryAccess

    /// Every item taken on or saved to this device, oldest first.
    func assets() async -> [PhotoBackupAsset]

    /// Writes one part of an item into `directory`. An original taken with a RAW file yields both.
    func export(
        _ asset: PhotoBackupAsset,
        part: PhotoBackupPart,
        to directory: URL
    ) async throws -> [PhotoBackupExport]
}
