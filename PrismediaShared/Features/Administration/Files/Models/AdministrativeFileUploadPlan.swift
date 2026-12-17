import Foundation

/// Never choose a winner when several sources would write to the same destination.
struct AdministrativeFileUploadPlan {
    let items: [AdministrativeFileUploadItem]
    let skippedPaths: [String]

    init(selection: [AdministrativeFileUploadItem], existingNames: Set<String>) throws {
        var paths = Set<String>()
        var skipped = Set<String>()
        for item in selection {
            let path = try AdministrativeFilePathPolicy.validatedRelativePath(item.relativePath)
            guard path == item.relativePath else { throw AdministrativeFileValidationError.invalidName }
            if !paths.insert(path).inserted || existingNames.contains(path) {
                skipped.insert(path)
            }
        }
        items = selection.filter { !skipped.contains($0.relativePath) }
        skippedPaths = skipped.sorted()
    }
}
