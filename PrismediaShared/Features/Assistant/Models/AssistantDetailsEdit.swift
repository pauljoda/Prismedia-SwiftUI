import Foundation

/// Corrections to stored details, as the approval card shows them.
struct AssistantDetailsEdit: Decodable, Hashable {
    let addTags: [String]
    let removeTags: [String]
    let changes: [AssistantDetailChange]
}
