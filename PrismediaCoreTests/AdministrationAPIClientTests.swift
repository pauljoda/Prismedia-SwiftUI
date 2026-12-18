import XCTest

@testable import PrismediaCore

final class AdministrationAPIClientTests: XCTestCase {
    private let serverURL = URL(string: "https://media.example.test")!
    private let rootID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    private let userID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    private let sessionID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
    private let backupID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!

    func testAccountMutationsAndSessionRevocationUseSelfServiceContracts() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(userJSON),
            .json("", statusCode: 204),
            .json(
                #"{"items":[{"id":"\#(sessionID)","client":"Prismedia iOS","deviceName":"iPhone","deviceId":"device-1","applicationVersion":"1.0","createdAt":"2026-07-01T12:00:00Z","lastSeenAt":"2026-07-16T12:00:00Z","isCurrent":true}]}"#
            ),
            .json("", statusCode: 204),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "secret-token", loader: loader)

        _ = try await client.updateOwnProfile(displayName: "Paul Davis")
        try await client.changeOwnPassword(currentPassword: "old-secret", newPassword: "new-secret")
        let sessions = try await client.listOwnSessions()
        try await client.revokeOwnSession(id: sessionID)

        XCTAssertEqual(sessions.items.first?.isCurrent, true)
        XCTAssertNil(sessions.deviceCleanup, "Older servers still support manual session management.")
        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/auth/me", "/api/auth/password", "/api/auth/sessions",
                "/api/auth/sessions/\(sessionID.uuidString.lowercased())",
            ])
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["PATCH", "POST", "GET", "DELETE"])
        XCTAssertEqual(try jsonBody(loader.requests[0])["displayName"] as? String, "Paul Davis")
        let passwordBody = try jsonBody(loader.requests[1])
        XCTAssertEqual(passwordBody["currentPassword"] as? String, "old-secret")
        XCTAssertEqual(passwordBody["newPassword"] as? String, "new-secret")
    }

    func testDeviceCleanupUsesOneUpdateAndReturnsOnlyRemainingSessions() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"items":[{"id":"\#(sessionID)","createdAt":"2026-07-01T12:00:00Z","lastSeenAt":"2026-07-16T12:00:00Z","isCurrent":false}],"deviceCleanup":{"enabled":false,"days":60}}"#),
            .json(#"{"items":[],"deviceCleanup":{"enabled":true,"days":30}}"#),
            .json(#"{"items":[],"deviceCleanup":{"enabled":false,"days":30}}"#),
        ])
        let service = AccountService(client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader))
        let initial = try await service.sessions()
        XCTAssertEqual(initial.items.map(\.id), [sessionID])
        XCTAssertEqual(initial.deviceCleanup, AccountDeviceCleanup(enabled: false, days: 60))

        let enabled = AccountDeviceCleanup(enabled: true, days: 30)
        let updated = try await service.updateDeviceCleanup(enabled)
        XCTAssertEqual(updated.deviceCleanup, enabled)
        XCTAssertTrue(updated.items.isEmpty)

        let disabled = AccountDeviceCleanup(enabled: false, days: 30)
        let off = try await service.updateDeviceCleanup(disabled)
        XCTAssertEqual(off.deviceCleanup, disabled)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "PUT", "PUT"])
        for (request, policy) in zip(loader.requests.dropFirst(), [enabled, disabled]) {
            XCTAssertEqual(request.url?.path, "/api/auth/sessions/cleanup")
            let body = try jsonBody(request)
            XCTAssertEqual(body["enabled"] as? Bool, policy.enabled)
            XCTAssertEqual(body["days"] as? Int, policy.days)
        }
    }

    func testDeviceCleanupConfirmsChangesThatCanEndExistingSessions() {
        let off = AccountDeviceCleanup(enabled: false, days: 60)
        let normal = AccountDeviceCleanup(enabled: true, days: 60)
        let shorter = AccountDeviceCleanup(enabled: true, days: 30)
        XCTAssertTrue(normal.requiresConfirmation(from: off))
        XCTAssertTrue(shorter.requiresConfirmation(from: normal))
        XCTAssertFalse(normal.requiresConfirmation(from: shorter))
        XCTAssertFalse(off.requiresConfirmation(from: normal))
    }

    func testLibraryRootWorkflowUsesBrowseCreatePatchRescanAccessAndConfigurationOnlyDeleteContracts() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"path":"/media","parentPath":"/","directories":[{"name":"Movies","path":"/media/movies"}]}"#),
            .json(rootJSON),
            .json(rootJSON),
            .json(#"{"scansQueued":1}"#),
            .json("", statusCode: 204),
            .json(#"{"ok":true}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        let mutation = AdministrativeLibraryRootMutation(
            path: "/media/movies", label: "Movies", enabled: true, recursive: true,
            scanVideos: true, scanImages: false, scanAudio: false, scanBooks: false,
            isNsfw: false, autoIdentify: true
        )

        _ = try await client.browseAdministrativeLibraryPath("/media")
        _ = try await client.createAdministrativeLibraryRoot(mutation)
        _ = try await client.updateAdministrativeLibraryRoot(id: rootID, mutation: mutation)
        _ = try await client.rescanAdministrativeFiles(rootID: rootID, path: nil)
        try await client.replaceAdministrativeLibraryAccess(rootID: rootID, userIDs: [userID])
        try await client.deleteAdministrativeLibraryRoot(id: rootID)

        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/libraries/browse", "/api/libraries", "/api/libraries/\(rootID.uuidString.lowercased())",
                "/api/files/rescan", "/api/libraries/\(rootID.uuidString.lowercased())/access",
                "/api/libraries/\(rootID.uuidString.lowercased())",
            ])
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "POST", "PATCH", "POST", "PUT", "DELETE"])
        XCTAssertEqual(try jsonBody(loader.requests[4])["userIds"] as? [String], [userID.uuidString])
    }

    func testLibraryInventoryDoesNotRevealNsfwRootsUntilTheViewPreferenceIsEnabled() async throws {
        let response = "[\(rootJSON),\(nsfwRootJSON)]"
        let loader = MockHTTPDataLoader(responses: [.json(response), .json(response)])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        let hiddenInventory = try await client.listAdministrativeLibraryRoots()
        client.updateNsfwContentPreference(true)
        let visibleInventory = try await client.listAdministrativeLibraryRoots()

        XCTAssertEqual(hiddenInventory.map(\.label), ["Movies"])
        XCTAssertEqual(visibleInventory.map(\.label), ["Movies", "Private"])
    }

    func testUserAdministrationUsesCrudPasswordAndAtomicLibraryAccessContracts() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json("{\"items\":[\(userJSON)]}"),
            .json(userJSON),
            .json(userJSON),
            .json("", statusCode: 204),
            .json("", statusCode: 204),
            .json("", statusCode: 204),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.listAdministrativeUsers()
        _ = try await client.createAdministrativeUser(
            AdministrativeUserCreateMutation(
                username: "reader",
                password: "eightchars",
                displayName: "Reader",
                canRequestContent: true
            )
        )
        _ = try await client.updateAdministrativeUser(
            id: userID,
            mutation: AdministrativeUserUpdateMutation(
                displayName: "Reader Two",
                allowNsfw: true,
                canRequestContent: false
            )
        )
        try await client.resetAdministrativeUserPassword(id: userID, newPassword: "another-secret")
        try await client.replaceAdministrativeUserLibraryAccess(userID: userID, rootIDs: [rootID])
        try await client.deleteAdministrativeUser(id: userID)

        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "POST", "PATCH", "POST", "PUT", "DELETE"])
        XCTAssertNil(try jsonBody(loader.requests[1])["allowSfw"])
        XCTAssertEqual(try jsonBody(loader.requests[1])["allowNsfw"] as? Bool, false)
        XCTAssertEqual(try jsonBody(loader.requests[1])["canRequestContent"] as? Bool, true)
        XCTAssertNil(try jsonBody(loader.requests[2])["allowSfw"])
        XCTAssertEqual(try jsonBody(loader.requests[2])["allowNsfw"] as? Bool, true)
        XCTAssertEqual(try jsonBody(loader.requests[2])["canRequestContent"] as? Bool, false)
        XCTAssertEqual(loader.requests[3].url?.path, "/api/users/\(userID.uuidString.lowercased())/password")
        XCTAssertEqual(loader.requests[4].url?.path, "/api/users/\(userID.uuidString.lowercased())/library-access")
    }

    func testDiagnosticsAndBackupRestoreUsePublicHealthAndDestructiveSchedulingContracts() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(#"{"status":"ok","runtime":"dotnet"}"#),
            .json(
                #"{"status":"online","workerId":"worker-1","lastSeenAt":"2026-07-16T12:00:00Z","staleAfterSeconds":45}"#
            ),
            .json(backupListJSON),
            .json(#"{"enqueued":4,"skipped":1}"#),
            .json(#"{"enqueued":3,"skipped":2}"#),
            .json(#"{"backupId":"\#(backupID)","requestedAt":"2026-07-16T12:05:00Z","restartScheduled":true}"#),
            .json(#"{"restorePending":true,"restoreFailed":false,"error":null}"#),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.health()
        _ = try await client.administrativeWorkerHealth()
        let backups = try await client.listAdministrativeDatabaseBackups()
        _ = try await client.rebuildAdministrativePreviews()
        _ = try await client.backfillAdministrativeFingerprints()
        _ = try await client.restoreAdministrativeDatabaseBackup(id: backupID, confirmationText: "DESTROY AND RESTORE")
        _ = try await client.administrativeDatabaseRestoreStatus()

        XCTAssertEqual(backups.restoreConfirmationText, "DESTROY AND RESTORE")
        XCTAssertEqual(loader.requests[5].url?.path, "/api/settings/database-backups/restore")
        XCTAssertEqual(try jsonBody(loader.requests[5])["backupId"] as? String, backupID.uuidString)
        XCTAssertEqual(loader.requests[6].url?.path, "/api/health/database-restore")
    }

    @MainActor
    func testRestoreRequiresTypedConfirmationAndRechecksTheExactBackupBeforeSubmitting() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(backupListJSON), .json(backupListJSON),
            .json(#"{"backupId":"\#(backupID)","requestedAt":"2026-07-16T12:05:00Z","restartScheduled":true}"#),
        ])
        let service = DatabaseBackupService(client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader))
        let session = AdministrativeBackupRestoreSession(backupID: backupID)
        await session.load(service: service)
        XCTAssertFalse(session.canRestore)
        let unconfirmed = await session.restore(service: service)
        XCTAssertFalse(unconfirmed)
        XCTAssertEqual(loader.requests.count, 1)
        session.confirmationText = "DESTROY AND RESTORE"
        XCTAssertTrue(session.canRestore)
        let scheduled = await session.restore(service: service)
        XCTAssertTrue(scheduled)
        XCTAssertTrue(session.isScheduled)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "GET", "POST"])
        XCTAssertEqual(try jsonBody(loader.requests[2])["backupId"] as? String, backupID.uuidString)
        XCTAssertEqual(try jsonBody(loader.requests[2])["confirmationText"] as? String, session.confirmationText)
        let repeated = await session.restore(service: service)
        XCTAssertFalse(repeated)
        XCTAssertEqual(loader.requests.count, 3)
    }

    @MainActor
    func testInProcessRestoreAcknowledgementAlsoPreventsDuplicateSubmission() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(backupListJSON), .json(backupListJSON),
            .json(#"{"backupId":"\#(backupID)","requestedAt":"2026-07-16T12:05:00Z","restartScheduled":false}"#),
        ])
        let service = DatabaseBackupService(client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader))
        let session = AdministrativeBackupRestoreSession(backupID: backupID)
        await session.load(service: service)
        session.confirmationText = "DESTROY AND RESTORE"
        let scheduled = await session.restore(service: service)
        XCTAssertTrue(scheduled)
        XCTAssertTrue(session.isScheduled)
        let repeated = await session.restore(service: service)
        XCTAssertFalse(repeated)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "GET", "POST"])
    }

    @MainActor
    func testRestoreRejectsASelectionThatIsNoLongerCompleted() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(backupListJSON), .json(backupListJSON.replacingOccurrences(of: "completed", with: "failed")),
        ])
        let service = DatabaseBackupService(client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader))
        let session = AdministrativeBackupRestoreSession(backupID: backupID)
        await session.load(service: service)
        session.confirmationText = "DESTROY AND RESTORE"
        let scheduled = await session.restore(service: service)
        XCTAssertFalse(scheduled)
        XCTAssertFalse(session.canRestore)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "GET"])
        XCTAssertNotNil(session.actionError)
    }

    @MainActor
    func testRestoreRequiresNewConfirmationWhenTheServerPhraseChanges() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(backupListJSON), .json(backupListJSON.replacingOccurrences(of: "DESTROY AND RESTORE", with: "REPLACE DATABASE")),
        ])
        let service = DatabaseBackupService(client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader))
        let session = AdministrativeBackupRestoreSession(backupID: backupID)
        await session.load(service: service)
        session.confirmationText = "DESTROY AND RESTORE"
        let scheduled = await session.restore(service: service)
        XCTAssertFalse(scheduled)
        XCTAssertEqual(session.confirmationText, "")
        XCTAssertEqual(session.requiredConfirmation, "REPLACE DATABASE")
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "GET"])
    }

    @MainActor
    func testRestoreDoesNotSubmitWhenTheFreshInventoryCannotBeLoaded() async throws {
        let loader = MockHTTPDataLoader(responses: [.json(backupListJSON), .json("{}", statusCode: 503)])
        let service = DatabaseBackupService(client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader))
        let session = AdministrativeBackupRestoreSession(backupID: backupID)
        await session.load(service: service)
        session.confirmationText = "DESTROY AND RESTORE"
        let scheduled = await session.restore(service: service)
        XCTAssertFalse(scheduled)
        XCTAssertFalse(session.canRestore)
        XCTAssertNotNil(session.loadError)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "GET"])
    }

    @MainActor
    func testEditingMemberNamePreservesExistingGrantsAndDoesNotRewritePermissions() async throws {
        let member = userJSON.replacingOccurrences(of: "[]", with: #"["\#(rootID)"]"#)
        let loader = MockHTTPDataLoader(responses: [.json("{\"items\":[\(member)]}"), .json(userJSON)])
        let service = UserAdministrationService(
            client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        )
        let members = try await service.users()
        let user = try XCTUnwrap(members.first)
        var draft = AdministrativeUserDraft(user: user)
        XCTAssertEqual(draft.rootIDs, [rootID])
        draft.displayName = "Reader Two"
        let session = AdministrativeUserSaveSession(user: user)
        let result = await session.save(draft, currentUserID: UUID(), service: service)
        XCTAssertNotNil(result)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "PATCH"])
        let patch = try jsonBody(loader.requests[1])
        XCTAssertEqual(Set(patch.keys), ["displayName"])
    }

    @MainActor
    func testUserSaveRetriesLibraryFailureAgainstTheConfirmedAccount() async throws {
        let loader = MockHTTPDataLoader(responses: [
            .json(userJSON), .json("{}", statusCode: 500), .json("", statusCode: 204),
        ])
        let service = UserAdministrationService(
            client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        )
        let session = AdministrativeUserSaveSession(user: nil)
        var draft = AdministrativeUserDraft(user: nil)
        draft.username = " reader "
        draft.password = "eightchars"
        draft.rootIDs = [rootID]

        let first = await session.save(draft, currentUserID: UUID(), service: service)
        XCTAssertNil(first)
        XCTAssertEqual(session.account?.id, userID)
        XCTAssertTrue(session.libraryAccessNeedsRetry)
        XCTAssertFalse(session.isSaving)

        draft.password = ""
        let retried = await session.save(draft, currentUserID: UUID(), service: service)
        XCTAssertEqual(retried?.id, userID)
        XCTAssertFalse(session.libraryAccessNeedsRetry)
        XCTAssertNil(session.error)
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["POST", "PUT", "PUT"])
        XCTAssertEqual(try jsonBody(loader.requests[0])["username"] as? String, "reader")
        XCTAssertEqual(try jsonBody(loader.requests[2])["libraryRootIds"] as? [String], [rootID.uuidString])
    }

    @MainActor
    func testUserSaveCannotDisableOrDemoteTheCurrentAdministrator() async throws {
        let admin = UserAccount(id: userID, username: "admin", displayName: "Admin", role: .admin)
        let loader = MockHTTPDataLoader(responses: [
            .json(userJSON.replacingOccurrences(of: #""role":"member""#, with: #""role":"admin""#))
        ])
        let service = UserAdministrationService(
            client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        )
        let session = AdministrativeUserSaveSession(user: admin)
        var draft = AdministrativeUserDraft(user: admin)
        draft.role = .member
        draft.enabled = false
        draft.displayName = "Administrator"

        let saved = await session.save(draft, currentUserID: userID, service: service)
        XCTAssertNotNil(saved)
        XCTAssertEqual(loader.requests.count, 1)
        let body = try jsonBody(loader.requests[0])
        XCTAssertNil(body["role"])
        XCTAssertNil(body["enabled"])
    }

    @MainActor
    func testInvalidNewUserDraftDoesNotSubmitAnAccount() async {
        let loader = MockHTTPDataLoader(responses: [])
        let service = UserAdministrationService(
            client: PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)
        )
        let session = AdministrativeUserSaveSession(user: nil)
        var draft = AdministrativeUserDraft(user: nil)
        draft.username = "reader"
        draft.password = "short"
        let saved = await session.save(draft, currentUserID: userID, service: service)
        XCTAssertNil(saved)
        XCTAssertTrue(loader.requests.isEmpty)
    }

    func testDisablingNsfwRemovesOnlyRestrictedLibraryGrantsFromTheDraft() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let restricted = try decoder.decode(AdministrativeLibraryRoot.self, from: Data(nsfwRootJSON.utf8))
        let regularID = UUID()
        var draft = AdministrativeUserDraft(user: nil)
        draft.allowNsfw = true
        draft.rootIDs = [restricted.id, regularID]
        draft.setAllowNsfw(false, roots: [restricted])
        XCTAssertFalse(draft.allowNsfw)
        XCTAssertEqual(draft.rootIDs, [regularID])
    }

    private var userJSON: String {
        #"{"id":"\#(userID)","username":"reader","displayName":"Reader","role":"member","allowNsfw":false,"canCreateLibraries":false,"canRequestContent":true,"enabled":true,"lastLoginAt":null,"createdAt":"2026-07-01T12:00:00Z","updatedAt":"2026-07-01T12:00:00Z","libraryRootIds":[]}"#
    }

    private var rootJSON: String {
        #"{"id":"\#(rootID)","path":"/media/movies","label":"Movies","enabled":true,"recursive":true,"scanVideos":true,"scanImages":false,"scanAudio":false,"scanBooks":false,"isNsfw":false,"lastScannedAt":null,"createdAt":"2026-07-01T12:00:00Z","updatedAt":"2026-07-01T12:00:00Z","autoIdentify":true,"createdByUserId":null,"accessUserIds":[]}"#
    }

    private var nsfwRootJSON: String {
        rootJSON
            .replacingOccurrences(of: #""label":"Movies""#, with: #""label":"Private""#)
            .replacingOccurrences(of: #""isNsfw":false"#, with: #""isNsfw":true"#)
    }

    private var backupListJSON: String {
        #"{"backups":[{"id":"\#(backupID)","fileName":"manual.sqlite","backupPath":"/data/manual.sqlite","status":"completed","isManual":true,"sizeBytes":1024,"createdAt":"2026-07-16T12:00:00Z","completedAt":"2026-07-16T12:00:02Z","expiresAt":null,"error":null}],"nextAutomaticBackupAt":"2026-07-17T03:00:00Z","backupDirectory":"/data/backups","automaticRetentionDays":7,"restoreConfirmationText":"DESTROY AND RESTORE"}"#
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }
}

final class AdministrativeFileAPIClientTests: XCTestCase {
    private let serverURL = URL(string: "https://media.example.test")!
    private let rootID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    func testFileMutationContractsUseRootRelativePathsAndExactMethods() async throws {
        let loader = MockHTTPDataLoader(responses: Array(repeating: .json(#"{"scansQueued":1}"#), count: 6))
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.createAdministrativeFileFolder(rootID: rootID, parentPath: "Movies", name: "Arrival")
        _ = try await client.renameAdministrativeFile(rootID: rootID, path: "Movies/Arrival", name: "Arrival (2016)")
        _ = try await client.moveAdministrativeFile(
            sourceRootID: rootID,
            sourcePath: "Movies/Arrival (2016)",
            targetRootID: rootID,
            targetPath: "Favorites/Arrival (2016)"
        )
        _ = try await client.excludeAdministrativeFile(rootID: rootID, path: "Favorites/Arrival (2016)")
        _ = try await client.removeAdministrativeFileExclusion(rootID: rootID, path: "Favorites/Arrival (2016)")
        _ = try await client.deleteAdministrativeFile(rootID: rootID, path: "Favorites/Arrival (2016)")

        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/files/folders", "/api/files/rename", "/api/files/move",
                "/api/files/exclusions", "/api/files/exclusions", "/api/files",
            ])
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["POST", "PATCH", "POST", "POST", "DELETE", "DELETE"])
        XCTAssertEqual(try jsonBody(loader.requests[0])["parentPath"] as? String, "Movies")
        XCTAssertEqual(try jsonBody(loader.requests[1])["name"] as? String, "Arrival (2016)")
        XCTAssertEqual(try jsonBody(loader.requests[2])["targetPath"] as? String, "Favorites/Arrival (2016)")
        XCTAssertEqual(queryItem("hideNsfw", in: loader.requests[3]), "true")
        XCTAssertEqual(queryItem("rootId", in: loader.requests[5]), rootID.uuidString.lowercased())
    }

    func testFileDetailArchiveAndAuthenticatedDownloadsUseExactContracts() async throws {
        let archiveID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let detail =
            #"{"entry":{"rootId":"\#(rootID)","path":"Movies/Arrival.mkv","name":"Arrival.mkv","kind":"file","sizeBytes":1024,"mimeType":"video/x-matroska","modifiedAt":null,"excluded":false},"absolutePath":"/media/Movies/Arrival.mkv","createdAt":null,"linkedEntities":[],"canPreview":true,"directoryFileCount":null,"directoryTotalSizeBytes":null}"#
        let preparation =
            #"{"id":"\#(archiveID)","fileName":"Movies.zip","ready":true,"progressPercent":100,"processedFiles":2,"totalFiles":2,"error":null}"#
        let loader = MockHTTPDataLoader(responses: [
            .json(detail), .json(preparation, statusCode: 202), .json(preparation),
            .data(Data("file".utf8)), .data(Data("zip".utf8)),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "secret-token", loader: loader)

        let decoded = try await client.administrativeFileDetail(rootID: rootID, path: "Movies/Arrival.mkv")
        let started = try await client.prepareAdministrativeFileArchive(rootID: rootID, path: "Movies")
        _ = try await client.administrativeFileArchiveStatus(id: archiveID)
        let file = try await client.downloadAdministrativeFile(rootID: rootID, path: "Movies/Arrival.mkv")
        let archive = try await client.downloadAdministrativeFileArchive(id: archiveID)

        XCTAssertEqual(decoded.absolutePath, "/media/Movies/Arrival.mkv")
        XCTAssertEqual(started.fileName, "Movies.zip")
        XCTAssertEqual(file, Data("file".utf8))
        XCTAssertEqual(archive, Data("zip".utf8))
        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/files/detail", "/api/files/archives", "/api/files/archives/\(archiveID.uuidString.lowercased())",
                "/api/files/download", "/api/files/archives/\(archiveID.uuidString.lowercased())/content",
            ])
        XCTAssertTrue(
            loader.requests.suffix(2).allSatisfy {
                $0.value(forHTTPHeaderField: "Authorization") == "Bearer secret-token"
            })
        XCTAssertNil(queryItem("access_token", in: loader.requests[3]))
    }

    func testPluginCatalogMutationAndCredentialContracts() async throws {
        let provider =
            #"{"id":"tmdb","name":"TMDB","version":"1.2.0","installed":true,"enabled":true,"isNsfw":false,"supports":[],"auth":[],"missingAuthKeys":[],"updateAvailable":false,"availableVersion":null}"#
        let loader = MockHTTPDataLoader(responses: [
            .json("[\(provider)]"),
            .json(#"[{"providerId":"stash-film-updates","name":"Film Updates","version":"2026.07"}]"#),
            .json(provider), .json(provider), .json("", statusCode: 204), .json("", statusCode: 204),
        ])
        let client = PrismediaAPIClient(serverURL: serverURL, accessToken: "token", loader: loader)

        _ = try await client.listAdministrativePluginCatalog()
        _ = try await client.listAdministrativeStashScrapers()
        _ = try await client.installAdministrativePlugin(id: "tmdb")
        _ = try await client.updateAdministrativePlugin(id: "tmdb")
        try await client.saveAdministrativePluginAuth(id: "tmdb", values: ["api_key": "replacement", "pin": nil])
        try await client.removeAdministrativePlugin(id: "tmdb")

        XCTAssertEqual(
            loader.requests.map(\.url?.path),
            [
                "/api/plugins", "/api/plugins/stash-scrapers", "/api/plugins/tmdb", "/api/plugins/tmdb/update",
                "/api/plugins/tmdb/auth", "/api/plugins/tmdb",
            ])
        XCTAssertEqual(loader.requests.map(\.httpMethod), ["GET", "GET", "POST", "POST", "PUT", "DELETE"])
        let values = try XCTUnwrap(try jsonBody(loader.requests[4])["values"] as? [String: Any])
        XCTAssertEqual(values["api_key"] as? String, "replacement")
        XCTAssertTrue(values["pin"] is NSNull)
    }

    func testFilePathPolicyRejectsRootsTraversalAndInvalidSegments() {
        XCTAssertThrowsError(try AdministrativeFilePathPolicy.validatedName("../Movies"))
        XCTAssertThrowsError(try AdministrativeFilePathPolicy.validatedName("."))
        XCTAssertThrowsError(try AdministrativeFilePathPolicy.validatedRelativePath("/media/Movies"))
        XCTAssertThrowsError(try AdministrativeFilePathPolicy.validatedRelativePath("Movies/../../private"))
        XCTAssertEqual(try AdministrativeFilePathPolicy.validatedName(" Arrival "), "Arrival")
        XCTAssertEqual(try AdministrativeFilePathPolicy.validatedRelativePath(" Movies/Arrival "), "Movies/Arrival")
    }

    func testFolderDestinationKeepsTheOriginalFileName() throws {
        let entry = fileEntry(path: "Old/Book.epub", name: "Book.epub")
        let destination = AdministrativeFileLocation(rootID: rootID, rootLabel: "Books", path: "New")
        XCTAssertEqual(try AdministrativeFilePathPolicy.moveTargetPath(for: entry, into: destination), "New/Book.epub")
        let root = AdministrativeFileLocation(rootID: rootID, rootLabel: "Books", path: "")
        XCTAssertEqual(try AdministrativeFilePathPolicy.moveTargetPath(for: entry, into: root), "Book.epub")
    }

    func testFolderDestinationRejectsUnchangedAndDescendantMovesButAllowsAnotherRoot() throws {
        let folder = fileEntry(path: "Folder", name: "Folder", isDirectory: true)
        let sameParent = AdministrativeFileLocation(rootID: rootID, rootLabel: "Books", path: "")
        let descendant = AdministrativeFileLocation(rootID: rootID, rootLabel: "Books", path: "Folder/Child")
        XCTAssertThrowsError(try AdministrativeFilePathPolicy.moveTargetPath(for: folder, into: sameParent))
        XCTAssertThrowsError(try AdministrativeFilePathPolicy.moveTargetPath(for: folder, into: descendant))
        let anotherRoot = AdministrativeFileLocation(rootID: UUID(), rootLabel: "Other", path: "Folder")
        XCTAssertEqual(try AdministrativeFilePathPolicy.moveTargetPath(for: folder, into: anotherRoot), "Folder/Folder")
    }

    func testFolderDestinationCannotTraverseTheRoot() {
        let entry = fileEntry(path: "Book.epub", name: "Book.epub")
        let destination = AdministrativeFileLocation(rootID: rootID, rootLabel: "Books", path: "../outside")
        XCTAssertThrowsError(try AdministrativeFilePathPolicy.moveTargetPath(for: entry, into: destination))
    }

    private func fileEntry(path: String, name: String, isDirectory: Bool = false) -> AdministrativeFileEntry {
        .init(
            rootID: rootID, path: path, name: name, kind: isDirectory ? "directory" : "file",
            sizeBytes: nil, mimeType: nil, modifiedAt: nil, excluded: false)
    }

    private func queryItem(_ name: String, in request: URLRequest) -> String? {
        URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
    }
}
