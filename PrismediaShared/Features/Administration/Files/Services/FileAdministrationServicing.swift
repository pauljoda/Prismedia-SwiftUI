import Foundation

public protocol FileAdministrationServicing: FileTransferServicing {
    func previewURL(for entry: AdministrativeFileEntry) -> URL?
    func roots() async throws -> [AdministrativeFileRoot]
    func children(rootID: UUID, path: String) async throws -> AdministrativeFileChildrenResponse
    func detail(rootID: UUID, path: String) async throws -> AdministrativeFileDetail
    func createFolder(rootID: UUID, parentPath: String, name: String) async throws
        -> AdministrativeFileOperationResponse
    func rename(rootID: UUID, path: String, name: String) async throws -> AdministrativeFileOperationResponse
    func move(sourceRootID: UUID, sourcePath: String, targetRootID: UUID, targetPath: String) async throws
        -> AdministrativeFileOperationResponse
    func delete(rootID: UUID, path: String) async throws -> AdministrativeFileOperationResponse
    func setExcluded(_ excluded: Bool, rootID: UUID, path: String) async throws
        -> AdministrativeFileOperationResponse
    func rescan(rootID: UUID, path: String?) async throws -> AdministrativeFileOperationResponse
}

extension FileAdministrationServicing {
    public func previewURL(for entry: AdministrativeFileEntry) -> URL? { nil }

    /// Inspect only destination folders shared with the selection. A collision deep in
    /// a selected folder must not trigger an upload or be retried as a failed transfer.
    func uploadConflicts(
        for items: [AdministrativeFileUploadItem], at location: AdministrativeFileLocation
    ) async throws -> Set<String> {
        let available = try await roots()
        guard available.contains(where: { $0.id == location.rootID && !$0.isReadOnly }) else {
            throw AdministrativeFileValidationError.destinationUnavailable
        }
        var conflicts = Set<String>()
        var pending: [(String, [AdministrativeFileUploadItem])] = [("", items)]
        while let (prefix, candidates) = pending.popLast() {
            try Task.checkCancellation()
            let path = [location.path, prefix].filter { !$0.isEmpty }.joined(separator: "/")
            let folder = try await children(rootID: location.rootID, path: path)
            guard folder.rootID == location.rootID && folder.path == path else {
                throw AdministrativeFileValidationError.destinationUnavailable
            }
            let offset = prefix.isEmpty ? 0 : prefix.count + 1
            let groups = Dictionary(grouping: candidates) { item in
                String(item.relativePath.dropFirst(offset).prefix { $0 != "/" })
            }
            for entry in folder.entries {
                guard let matches = groups[entry.name] else { continue }
                let relative = prefix.isEmpty ? entry.name : prefix + "/" + entry.name
                if entry.isDirectory {
                    let nested = matches.filter { $0.relativePath != relative }
                    if nested.count != matches.count { conflicts.insert(relative) }
                    if !nested.isEmpty { pending.append((relative, nested)) }
                } else {
                    conflicts.formUnion(matches.map(\.relativePath))
                }
            }
        }
        return conflicts
    }
}
