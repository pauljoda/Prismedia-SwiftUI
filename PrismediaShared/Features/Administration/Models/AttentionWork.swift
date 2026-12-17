import Foundation

/// Decisions already recorded by Prismedia, without polling external services.
struct AttentionWork: Decodable, Equatable, Sendable {
    let matches: AttentionQueue
    let identifyErrors: AttentionQueue
    let manualImports: AttentionQueue
    let failedDownloads: AttentionQueue
}
