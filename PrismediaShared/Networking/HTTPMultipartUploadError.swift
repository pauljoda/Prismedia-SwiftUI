import Foundation

enum HTTPMultipartUploadError: LocalizedError, Equatable {
    /// The file's length no longer matches the length already declared to the server.
    case sourceChanged(String)

    var errorDescription: String? {
        switch self {
        case .sourceChanged(let name):
            "\(name) changed after it was selected. Choose it again."
        }
    }
}
