#if DEBUG
    import Foundation

    /// In-memory stand-ins for the photo library and the server.
    @MainActor
    enum PhotoBackupPreviewData {
        nonisolated static let library = PhotoBackupLibrary(id: UUID(), label: "Photos")
        nonisolated static let folder = PhotoBackupFolder(path: "My iPhone", name: "My iPhone")

        static func session() -> PhotoBackupSession {
            let session = PhotoBackupSession(
                source: Source(),
                configurations: PhotoBackupConfigurationStore(defaults: nil),
                ledger: PhotoBackupLedgerStore(
                    directory: URL.temporaryDirectory.appending(path: "PhotoBackupPreview"))
            )
            session.connect(
                account: PhotoBackupAccount(serverURL: URL(filePath: "/"), userID: UUID()),
                service: Service()
            )
            return session
        }

        private struct Source: PhotoBackupSource {
            func access() -> PhotoLibraryAccess { .full }
            func requestAccess() async -> PhotoLibraryAccess { .full }
            func assets() async -> [PhotoBackupAsset] {
                (0..<120).map {
                    PhotoBackupAsset(
                        id: "\($0)", modifiedAt: nil, isVideo: false, isLivePhoto: false, isEdited: false)
                }
            }
            func export(
                _ asset: PhotoBackupAsset, part: PhotoBackupPart, to directory: URL
            ) async throws -> [PhotoBackupExport] {
                // Slow enough to see a backup run.
                try await Task.sleep(for: .seconds(1))
                return []
            }
        }

        private struct Service: PhotoBackupServicing {
            func libraries() async throws -> [PhotoBackupLibrary] { [library] }
            func folders(in library: PhotoBackupLibrary, path: String) async throws -> [PhotoBackupFolder] {
                path.isEmpty ? [folder, PhotoBackupFolder(path: "Scans", name: "Scans")] : []
            }
            func createFolder(
                named name: String, in library: PhotoBackupLibrary
            ) async throws -> PhotoBackupFolder { PhotoBackupFolder(path: name, name: name) }
            func verify(_ configuration: PhotoBackupConfiguration) async throws {}
            func contains(
                _ photo: PhotoBackupExport, configuration: PhotoBackupConfiguration
            ) async throws -> Bool { true }
            func upload(
                _ photo: PhotoBackupExport, configuration: PhotoBackupConfiguration,
                progress: @escaping @Sendable (Double) -> Void
            ) async throws {}
        }
    }
#endif
