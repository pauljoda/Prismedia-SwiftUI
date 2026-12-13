import Foundation

struct PhotoBackupService: PhotoBackupServicing {
    private static let path = "/api/photo-backup"

    private let client: PrismediaAPIClient
    private let loader: any HTTPDataLoading
    private let uploader: any HTTPFileUploading

    init(
        client: PrismediaAPIClient,
        loader: any HTTPDataLoading = URLSession.shared,
        uploader: any HTTPFileUploading = URLSessionHTTPFileUploader()
    ) {
        self.client = client
        self.loader = loader
        self.uploader = uploader
    }

    func libraries() async throws -> [PhotoBackupLibrary] {
        try await send(PhotoBackupLibrariesResponse.self, request("/libraries", hidesNsfw: !client.allowsNsfwContent))
            .libraries
    }

    func folders(in library: PhotoBackupLibrary, path: String) async throws -> [PhotoBackupFolder] {
        try await send(
            PhotoBackupFoldersResponse.self,
            foldersRequest(libraryID: library.id, path: path, hidesNsfw: !client.allowsNsfwContent)
        ).folders
    }

    func createFolder(named name: String, in library: PhotoBackupLibrary) async throws -> PhotoBackupFolder {
        try await send(
            PhotoBackupFolder.self,
            request("/folders", body: PhotoBackupFolderCreateRequest(rootId: library.id, parentPath: "", name: name)))
    }

    func verify(_ configuration: PhotoBackupConfiguration) async throws {
        let destination = configuration.destination
        var request = try foldersRequest(libraryID: destination.library.id, path: destination.folder.path)
        request.allowsCellularAccess = configuration.allowsCellular
        _ = try await send(PhotoBackupFoldersResponse.self, request)
    }

    func contains(_ photo: PhotoBackupExport, configuration: PhotoBackupConfiguration) async throws -> Bool {
        let destination = configuration.destination
        var request = try request(
            "/files/match",
            body: PhotoBackupMatchRequest(
                rootId: destination.library.id,
                folder: destination.folder.path,
                name: photo.name,
                sizeBytes: photo.sizeBytes,
                sha256: photo.sha256
            ))
        request.allowsCellularAccess = configuration.allowsCellular
        return try await send(PhotoBackupMatchResponse.self, request).path != nil
    }

    func upload(
        _ photo: PhotoBackupExport,
        configuration: PhotoBackupConfiguration,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let destination = configuration.destination
        var items = [
            URLQueryItem(name: "rootId", value: destination.library.id.uuidString.lowercased()),
            URLQueryItem(name: "folder", value: destination.folder.path),
            URLQueryItem(name: "name", value: photo.name),
            URLQueryItem(name: "sha256", value: photo.sha256),
        ]
        if let capturedAt = photo.capturedAt {
            items.append(URLQueryItem(name: "capturedAt", value: capturedAt.formatted(.iso8601)))
        }
        var request = try request("/files", queryItems: items)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        request.allowsCellularAccess = configuration.allowsCellular
        let (data, response) = try await uploader.upload(for: request, fromFile: photo.fileURL, progress: progress)
        _ = try PrismediaAPIClient.validated(data, response)
    }

    private func foldersRequest(libraryID: UUID, path: String, hidesNsfw: Bool = false) throws -> URLRequest {
        try request(
            "/folders",
            queryItems: [
                URLQueryItem(name: "rootId", value: libraryID.uuidString.lowercased()),
                URLQueryItem(name: "path", value: path),
            ],
            hidesNsfw: hidesNsfw)
    }

    /// - Parameter hidesNsfw: Browsing follows the person's content setting. A running backup does not:
    ///   it shows nothing, and hiding content later must not make its folder look missing.
    private func request(
        _ endpoint: String,
        queryItems: [URLQueryItem] = [],
        hidesNsfw: Bool = false,
        body: (some Encodable)? = Optional<PhotoBackupMatchRequest>.none
    ) throws -> URLRequest {
        let visibility = URLQueryItem(name: "hideNsfw", value: hidesNsfw ? "true" : "false")
        var url = URLRequest(url: try client.url(path: Self.path + endpoint, queryItems: queryItems + [visibility]))
        url.cachePolicy = .reloadIgnoringLocalCacheData
        url.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = client.accessToken {
            url.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            url.httpMethod = "POST"
            url.setValue("application/json", forHTTPHeaderField: "Content-Type")
            url.httpBody = try PrismediaJSON.encoder().encode(body)
        }
        return url
    }

    private func send<T: Decodable>(_ type: T.Type, _ request: URLRequest) async throws -> T {
        let (data, response) = try await loader.data(for: request)
        let validated = try PrismediaAPIClient.validated(data, response)
        do {
            return try PrismediaJSON.decoder().decode(type, from: validated)
        } catch {
            throw PrismediaAPIError.decoding(error)
        }
    }
}
