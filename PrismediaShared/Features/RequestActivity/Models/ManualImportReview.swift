import Foundation

/// The server owns availability and acceptable media, including unsupported holds.
struct ManualImportReview: Decodable, Sendable {
    let available: Bool
    let files: [ManualImportFile]
    let targets: [ManualImportTarget]
    let message: String?
    let warning: String?

    var confirmationWarning: String? {
        if let warning, !warning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return warning }
        guard files.contains(where: \.isDangerous) else { return nil }
        return "Potentially dangerous files are blocked. Check the remaining media before importing."
    }

    /// Keep explicit clears and never silently replace a file that vanished on refresh.
    func reconciled(_ choices: [UUID: String]) -> [UUID: String] {
        let options = files.filter(\.isSelectable)
        let paths = Set(options.map(\.sourceRelativePath))
        let suggestions = Dictionary(grouping: options, by: \.suggestedTargetEntityID)
        var result: [UUID: String] = [:]
        for target in targets {
            let matches = suggestions[target.id]
            let path = choices[target.id] ?? (matches?.count == 1 ? matches?.first?.sourceRelativePath : nil) ?? ""
            result[target.id] = paths.contains(path) ? path : ""
        }
        return result
    }
}
