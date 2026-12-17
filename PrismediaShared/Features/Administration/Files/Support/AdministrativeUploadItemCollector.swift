import Foundation

public struct AdministrativeUploadItemCollector: Sendable {
    public init() {}

    public func collect(_ urls: [URL]) throws -> [AdministrativeFileUploadItem] {
        try urls.flatMap { url in
            try Task.checkCancellation()
            guard url.isFileURL else { throw AdministrativeFileValidationError.invalidSource }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
            guard values.isSymbolicLink != true else { throw AdministrativeFileValidationError.invalidSource }
            guard values.isDirectory == true else {
                guard values.isRegularFile == true else { throw AdministrativeFileValidationError.invalidSource }
                return [
                    AdministrativeFileUploadItem(
                        localURL: url, relativePath: url.lastPathComponent, securityScopeURL: url,
                        sizeBytes: values.fileSize.map { Int64($0) })
                ]
            }
            return try collectDirectory(url)
        }
    }

    private func collectDirectory(_ root: URL) throws -> [AdministrativeFileUploadItem] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey]
        guard
            let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
        else { return [] }
        let base = root.deletingLastPathComponent().standardizedFileURL.path
        return try enumerator.compactMap { value in
            try Task.checkCancellation()
            guard let url = value as? URL else { return nil }
            let properties = try url.resourceValues(forKeys: Set(keys))
            guard properties.isRegularFile == true, properties.isSymbolicLink != true else { return nil }
            let path = url.standardizedFileURL.path
            guard path.hasPrefix(base + "/") else { throw AdministrativeFileValidationError.escapingPath }
            let relative = String(path.dropFirst(base.count + 1))
            return AdministrativeFileUploadItem(
                localURL: url, relativePath: relative, securityScopeURL: root,
                sizeBytes: properties.fileSize.map { Int64($0) })
        }
    }
}
