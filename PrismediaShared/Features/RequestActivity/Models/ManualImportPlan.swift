import Foundation

/// Validate the current choices against the review again before submitting. An episode
/// pair can share a video, but each audio track must have its own source.
struct ManualImportPlan: Sendable {
    let selections: [ManualImportSelection]
    let used: Set<String>
    let conflicts: Set<String>
    let ready: Bool

    init(review: ManualImportReview, choices: [UUID: String], kind: EntityKind) {
        let requiresUniqueSource = kind == .audio || kind == .audioLibrary || kind == .audioTrack
        let paths = Set(review.files.filter(\.isSelectable).map(\.sourceRelativePath))
        var selected: [ManualImportSelection] = []
        var assigned = Set<String>()
        var duplicates = Set<String>()
        for target in review.targets {
            guard let path = choices[target.id], paths.contains(path) else { continue }
            if !assigned.insert(path).inserted && requiresUniqueSource { duplicates.insert(path) }
            selected.append(.init(sourceRelativePath: path, targetEntityID: target.id))
        }
        selections = selected
        used = assigned
        conflicts = duplicates
        ready = review.available && !selected.isEmpty && duplicates.isEmpty
    }
}
