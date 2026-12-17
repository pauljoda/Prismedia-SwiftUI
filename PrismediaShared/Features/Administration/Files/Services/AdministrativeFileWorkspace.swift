import Foundation
import Observation

#if os(iOS) || os(macOS)
    /// One signed-in Files workspace shared by the tab and sidebar shells.
    /// All writes keep the root and folder that were selected before the sheet opened.
    @MainActor @Observable
    final class AdministrativeFileWorkspace {
        var path: [AdministrativeFileLocation] = []
        var roots = AdministrativeCollectionLoadState<AdministrativeFileRoot>()
        var rootQuery = ""
        var foldersFirst = true
        var queries: [AdministrativeFileLocation: String] = [:]
        var showsWebManager = false
        var presentation: AdministrativeFilePresentation?
        var importerLocation: AdministrativeFileLocation?
        var importsFolder = false
        var showsImporter = false
        var transfer: AdministrativeFileTransferSession?
        var showsTransfer = false
        var deleteEntry: AdministrativeFileEntry?
        var exclusionEntry: AdministrativeFileEntry?
        var rescanLocation: AdministrativeFileLocation?
        var message: String?
        var notice: String?
        var revision = 0
        private(set) var isBusy = false
        @ObservationIgnored var service: (any FileAdministrationServicing)?
        @ObservationIgnored private var deferredAction: (AdministrativeFileAction, AdministrativeFileEntry)?

        var isBlocked: Bool { isBusy || transfer != nil }
        var destinations: [AdministrativeFileRoot] { roots.items.filter { !$0.isReadOnly } }

        func isWritable(_ id: UUID) -> Bool {
            roots.items.contains { $0.id == id && !$0.isReadOnly }
        }

        func handle(_ action: AdministrativeFileAction, entry: AdministrativeFileEntry) {
            guard !isBlocked, let location = path.last, location.rootID == entry.rootID else { return }
            if case .details = presentation {
                deferredAction = (action, entry)
                presentation = nil
                return
            }
            guard action == .download || action == .details || isWritable(entry.rootID) else { return }
            switch action {
            case .details: presentation = .details(entry)
            case .rename: presentation = .name(.rename(entry))
            case .move: presentation = .move(entry)
            case .download:
                if entry.isDirectory {
                    let folder = AdministrativeFileLocation(rootID: entry.rootID, rootLabel: location.rootLabel, path: entry.path)
                    beginTransfer(.archive(folder, name: entry.name))
                } else {
                    beginTransfer(.download(entry))
                }
            case .toggleExclusion: exclusionEntry = entry
            case .delete: deleteEntry = entry
            }
        }

        func finishPresentation() {
            guard let (action, entry) = deferredAction else { return }
            deferredAction = nil
            handle(action, entry: entry)
        }

        func beginTransfer(_ request: AdministrativeFileTransferRequest) {
            guard !isBlocked, let service else { return }
            if case .upload(_, let location) = request {
                guard location == path.last, isWritable(location.rootID) else { return }
            }
            notice = nil
            transfer = AdministrativeFileTransferSession(request: request, service: service)
            showsTransfer = true
        }

        func finishTransfer() {
            guard let finished = transfer else { return }
            Task {
                await finished.close()
                if let error = finished.cleanupError { message = "Couldn’t remove the temporary download. \(error)" }
                if finished.request.isUpload { revision += 1 }
                transfer = nil
            }
        }

        func mutate(_ operation: @escaping @MainActor (any FileAdministrationServicing) async throws -> AdministrativeFileOperationResponse) {
            guard !isBlocked, let service else { return }
            isBusy = true
            notice = nil
            Task {
                defer { isBusy = false }
                do {
                    let response = try await operation(service)
                    revision += 1
                    notice = response.scansQueued > 0 ? "Library scan queued." : "Change complete."
                } catch { message = error.localizedDescription }
            }
        }
    }
#endif
