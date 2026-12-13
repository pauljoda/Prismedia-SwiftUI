#if os(iOS)
    import CryptoKit
    import Foundation
    import Photos
    import Synchronization

    /// Copies one photo library file to disk and hashes it on the way, downloading it from iCloud first
    /// when the device only holds a smaller version.
    final class PhotoResourceWriter: Sendable {
        private struct State {
            var hasher = SHA256()
            var size: Int64 = 0
            var writeError: (any Error)?
            var request: PHAssetResourceDataRequestID?
            var isCancelled = false
        }

        private let destination: URL
        private let state = Mutex(State())

        init(destination: URL) {
            self.destination = destination
        }

        func write(_ resource: PHAssetResource) async throws -> (size: Int64, sha256: String) {
            let options = PHAssetResourceRequestOptions()
            options.isNetworkAccessAllowed = true
            do {
                // Background runs happen while the device is locked.
                try Data().write(to: destination, options: .completeFileProtectionUntilFirstUserAuthentication)
                let handle = try FileHandle(forWritingTo: destination)
                defer { try? handle.close() }
                try await withTaskCancellationHandler {
                    try await copy(resource, options: options, to: handle)
                } onCancel: {
                    cancel()
                }
            } catch {
                try Task.checkCancellation()
                throw PhotoBackupExportError()
            }
            return state.withLock { state in
                (state.size, state.hasher.finalize().map { String(format: "%02x", $0) }.joined())
            }
        }

        private func copy(
            _ resource: PHAssetResource,
            options: PHAssetResourceRequestOptions,
            to handle: FileHandle
        ) async throws {
            let manager = PHAssetResourceManager.default()
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
                let request = manager.requestData(for: resource, options: options) { data in
                    self.append(data, to: handle)
                } completionHandler: { error in
                    if let error = error ?? self.writeError {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume()
                    }
                }
                if register(request) { manager.cancelDataRequest(request) }
            }
        }

        private var writeError: (any Error)? { state.withLock { $0.writeError } }

        /// Returns whether the copy was cancelled before its request existed.
        private func register(_ request: PHAssetResourceDataRequestID) -> Bool {
            state.withLock {
                $0.request = request
                return $0.isCancelled
            }
        }

        private func append(_ data: Data, to handle: FileHandle) {
            state.withLock { state in
                guard state.writeError == nil else { return }
                do {
                    try handle.write(contentsOf: data)
                    state.hasher.update(data: data)
                    state.size += Int64(data.count)
                } catch {
                    state.writeError = error
                }
            }
        }

        private func cancel() {
            let request = state.withLock {
                $0.isCancelled = true
                return $0.request
            }
            if let request { PHAssetResourceManager.default().cancelDataRequest(request) }
        }
    }
#endif
