import CoreGraphics
import Foundation

public actor RemoteArtworkPipeline: RemoteArtworkLoading {
    public static let shared = RemoteArtworkPipeline()

    /// For pages that show hundreds of small pictures at once. Keeps more of them than ``shared``, and keeps
    /// them on disk, so that scrolling back or opening the app again shows photos at once.
    public static let photos: RemoteArtworkPipeline = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(
            memoryCapacity: 0,
            diskCapacity: 512 * 1_024 * 1_024,
            directory: URL.cachesDirectory.appending(path: "PhotoThumbnails"))
        return RemoteArtworkPipeline(
            loader: URLSession(configuration: configuration),
            cacheLimit: 800,
            decodedByteCostLimit: 160 * 1_024 * 1_024)
    }()

    private let loader: any HTTPDataLoading
    nonisolated private let cache: RemoteArtworkCache
    private let imageDecoder: @Sendable (Data, Int) async throws -> CGImage
    private var inFlight: [URL: Task<Data, Error>] = [:]
    private var imageInFlight: [String: Task<CGImage, Error>] = [:]

    public init(
        loader: any HTTPDataLoading = URLSession.shared,
        cacheLimit: Int = 96,
        compressedByteCostLimit: Int = 64 * 1_024 * 1_024,
        decodedByteCostLimit: Int = 64 * 1_024 * 1_024
    ) {
        self.loader = loader
        cache = RemoteArtworkCache(
            countLimit: cacheLimit,
            compressedByteCostLimit: compressedByteCostLimit,
            decodedByteCostLimit: decodedByteCostLimit
        )
        imageDecoder = { data, maxPixelSize in
            try await Task.detached(priority: .userInitiated) {
                try downsampleRemoteArtworkImage(data, maxPixelSize: maxPixelSize)
            }.value
        }
    }

    init(
        loader: any HTTPDataLoading,
        cacheLimit: Int,
        compressedByteCostLimit: Int = 64 * 1_024 * 1_024,
        decodedByteCostLimit: Int,
        imageDecoder: @escaping @Sendable (Data, Int) async throws -> CGImage
    ) {
        self.loader = loader
        cache = RemoteArtworkCache(
            countLimit: cacheLimit,
            compressedByteCostLimit: compressedByteCostLimit,
            decodedByteCostLimit: decodedByteCostLimit
        )
        self.imageDecoder = imageDecoder
    }

    public func data(for url: URL) async throws -> Data {
        if let cached = cache.data(for: url) {
            return cached
        }
        if let task = inFlight[url] {
            return try await task.value
        }

        let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)
        let loader = self.loader
        let task = Task<Data, Error> {
            let (data, response) = try await loader.data(for: request)
            if let response = response as? HTTPURLResponse,
                !(200..<300).contains(response.statusCode)
            {
                throw URLError(.badServerResponse)
            }
            return data
        }
        inFlight[url] = task

        do {
            let data = try await task.value
            cache.store(data, for: url)
            inFlight[url] = nil
            return data
        } catch {
            inFlight[url] = nil
            throw error
        }
    }

    public nonisolated func cachedData(for url: URL) -> Data? {
        cache.data(for: url)
    }

    public func image(for url: URL, maxPixelSize: Int) async throws -> CGImage {
        if let cached = cache.image(for: url, maxPixelSize: maxPixelSize) {
            return cached
        }
        let key = imageRequestKey(for: url, maxPixelSize: maxPixelSize)
        if let task = imageInFlight[key] {
            return try await task.value
        }

        let decoder = imageDecoder
        let task = Task { [self] in
            let data = try await data(for: url)
            return try await decoder(data, maxPixelSize)
        }
        imageInFlight[key] = task

        do {
            let image = try await task.value
            cache.store(image, for: url, maxPixelSize: maxPixelSize)
            imageInFlight[key] = nil
            return image
        } catch {
            imageInFlight[key] = nil
            throw error
        }
    }

    public nonisolated func cachedImage(for url: URL, maxPixelSize: Int) -> CGImage? {
        cache.image(for: url, maxPixelSize: maxPixelSize)
    }

    public func prewarm(_ urls: [URL]) async {
        await withTaskGroup(of: Void.self) { group in
            for url in urls {
                group.addTask { [self] in
                    _ = try? await data(for: url)
                }
            }
        }
    }

    public func clearCache() async {
        inFlight.values.forEach { $0.cancel() }
        imageInFlight.values.forEach { $0.cancel() }
        inFlight.removeAll()
        imageInFlight.removeAll()
        cache.removeAll()
        (loader as? URLSession)?.configuration.urlCache?.removeAllCachedResponses()
    }

    private func imageRequestKey(for url: URL, maxPixelSize: Int) -> String {
        "\(maxPixelSize)|\(url.absoluteString)"
    }
}
