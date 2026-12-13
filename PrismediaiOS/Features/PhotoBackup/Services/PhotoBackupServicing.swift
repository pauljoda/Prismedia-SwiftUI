import Foundation

/// The server side of photo backup.
protocol PhotoBackupServicing: Sendable {
    func libraries() async throws -> [PhotoBackupLibrary]
    func folders(in library: PhotoBackupLibrary, path: String) async throws -> [PhotoBackupFolder]
    func createFolder(named name: String, in library: PhotoBackupLibrary) async throws -> PhotoBackupFolder

    /// Confirms the folder can be reached over a network the choices allow.
    func verify(_ configuration: PhotoBackupConfiguration) async throws

    /// Whether the folder already holds an identical photo.
    func contains(_ photo: PhotoBackupExport, configuration: PhotoBackupConfiguration) async throws -> Bool

    /// Sends a photo, reporting the share of the file already sent.
    func upload(
        _ photo: PhotoBackupExport,
        configuration: PhotoBackupConfiguration,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws
}
