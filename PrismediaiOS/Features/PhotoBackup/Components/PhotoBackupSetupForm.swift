import SwiftUI

/// Chooses where this device's photos go and turns backup on.
struct PhotoBackupSetupForm: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let service: any PhotoBackupServicing
    let backup: PhotoBackupSession

    @State private var libraries = AdministrativeCollectionLoadState<PhotoBackupLibrary>()
    @State private var isServerOutdated = false
    @State private var libraryID: UUID?
    @State private var choice = PhotoBackupFolderChoice.new
    @State private var deviceName = ClientDeviceInfo.current.deviceName ?? ""
    @State private var folder: PhotoBackupFolder?
    @State private var includesVideos = true
    @State private var includesLivePhotoVideos = false
    @State private var allowsCellular = false
    @State private var isChoosingFolder = false
    @State private var isTurningOn = false
    @State private var isFolderNameTaken = false
    @State private var errorMessage: String?

    var body: some View {
        Form {
            if isServerOutdated {
                Section {
                    ContentUnavailableView(
                        "Update Your Server", systemImage: "arrow.up.circle",
                        description: Text("Photo Backup needs a newer version of Prismedia."))
                }
            } else if let message = libraries.errorMessage {
                Section {
                    PrismediaRetryView(
                        title: "Couldn't Load Libraries", message: message,
                        isRetrying: libraries.isLoading, retry: { Task { await load() } })
                }
            } else if !libraries.isReady {
                Section { ProgressView("Loading libraries…").frame(maxWidth: .infinity) }
            } else if libraries.items.isEmpty {
                Section {
                    ContentUnavailableView(
                        "No Image Libraries", systemImage: "photo.on.rectangle.angled",
                        description: Text("Add a watched library that scans images first."))
                }
            } else {
                setupSections
            }
        }
        .disabled(isTurningOn)
        .task { await load() }
        .sheet(isPresented: $isChoosingFolder) {
            if let library {
                PhotoBackupFolderPicker(library: library, service: service) { folder = $0 }
            }
        }
        .alert("This Folder Already Exists", isPresented: $isFolderNameTaken) {
            Button("Use Existing Folder") { useTakenFolder() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The library already has a folder named “\(trimmedName)”.")
        }
        .onChange(of: libraryID) { folder = nil }
    }

    @ViewBuilder
    private var setupSections: some View {
        Section {
            HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
                Image(systemName: "icloud.and.arrow.up")
                    .foregroundStyle(PrismediaColor.materialSpectrumYellow)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text("Back up this device").font(.headline)
                    Text(backup.access == .undetermined
                        ? "Your photos go to your Prismedia server. You’ll choose photo access when you turn on backup."
                        : "Save copies to your Prismedia server without changing your photo library.")
                        .font(.subheadline)
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
            }
            .padding(.vertical, PrismediaSpacing.extraSmall)
            .accessibilityElement(children: .combine)
        }

        Section {
            if typeSize.isAccessibilitySize {
                folderPicker.pickerStyle(.menu)
            } else {
                folderPicker.pickerStyle(.segmented).labelsHidden()
            }

            Picker("Library", selection: $libraryID) {
                ForEach(libraries.items) { Text($0.label).tag(Optional($0.id)) }
            }

            switch choice {
            case .new:
                LabeledContent("Folder Name") {
                    TextField("Folder Name", text: $deviceName, axis: .vertical)
                        .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                        .onChange(of: deviceName) { _, value in
                            if value.contains(where: \.isNewline) { deviceName = value.filter { !$0.isNewline } }
                        }
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("photo-backup.device-name")
                }
            case .existing:
                Button {
                    isChoosingFolder = true
                } label: {
                    LabeledContent("Folder") {
                        if let folder { Text(folder.path) } else { Text("Choose…") }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .foregroundStyle(PrismediaColor.textPrimary)
            }
        } header: {
            Text("Backup Folder")
        }

        PhotoBackupOptionsSection(
            includesVideos: $includesVideos,
            includesLivePhotoVideos: $includesLivePhotoVideos,
            allowsCellular: $allowsCellular
        )

        Section {
            PhotoLibraryAccessRow(access: backup.access)
            if let errorMessage {
                Text(errorMessage).foregroundStyle(PrismediaColor.destructive)
            }
            PrismediaButton(
                "Turn On Backup", systemImage: "arrow.up.circle", form: .fill,
                isLoading: isTurningOn, loadingTitle: String(localized: "Turning On…")
            ) {
                Task { await turnOn() }
            }
            .disabled(backup.access == .denied || library == nil || (choice == .new ? trimmedName.isEmpty : folder == nil))
        }
    }

    private var folderPicker: some View {
        Picker("Folder", selection: $choice) {
            ForEach(PhotoBackupFolderChoice.allCases) { Text($0.title).tag($0) }
        }
    }

    private var library: PhotoBackupLibrary? { libraries.items.first { $0.id == libraryID } }

    private var trimmedName: String { deviceName.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func load() async {
        let request = libraries.begin()
        do {
            let loaded = try await service.libraries()
            libraries.succeed(loaded, request: request, isCancelled: Task.isCancelled)
            if library == nil { libraryID = loaded.first?.id }
        } catch let error as PrismediaAPIError where error.isMissingRoute {
            isServerOutdated = true
        } catch {
            libraries.fail(error, request: request, isCancelled: Task.isCancelled)
        }
    }

    private func turnOn() async {
        guard let library, let account = backup.account, !isTurningOn else { return }
        isTurningOn = true
        errorMessage = nil
        defer { isTurningOn = false }
        guard await backup.requestAccess().allowsReading, account == backup.account else { return }
        do {
            switch choice {
            case .new:
                let created = try await service.createFolder(named: trimmedName, in: library)
                guard account == backup.account else { return }
                await start(in: created, of: library, isNewFolder: true)
            case .existing:
                guard let folder else { return }
                await start(in: folder, of: library, isNewFolder: false)
            }
        } catch PrismediaAPIError.httpStatus(_, let problem?)
            where problem.code == PrismediaContractCodes.ProblemCode.fileConflict
        {
            isFolderNameTaken = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func start(in folder: PhotoBackupFolder, of library: PhotoBackupLibrary, isNewFolder: Bool) async {
        await backup.turnOn(
            PhotoBackupConfiguration(
                destination: PhotoBackupDestination(library: library, folder: folder),
                includesVideos: includesVideos,
                includesLivePhotoVideos: includesLivePhotoVideos,
                allowsCellular: allowsCellular
            ),
            isNewFolder: isNewFolder)
    }

    /// The server may spell the folder differently, so its own listing decides the path.
    private func useTakenFolder() {
        guard let library, let account = backup.account else { return }
        Task {
            do {
                let existing = try await service.folders(in: library, path: "")
                guard account == backup.account else { return }
                folder = existing.first { $0.name.localizedCaseInsensitiveCompare(trimmedName) == .orderedSame }
                choice = .existing
                if folder != nil { await turnOn() }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#if DEBUG
    #Preview("Photo Backup Setup") {
        @Previewable @State var backup = PhotoBackupPreviewData.session()
        PreviewShell {
            NavigationStack {
                if let service = backup.service {
                    PhotoBackupSetupForm(service: service, backup: backup)
                }
            }
        }
    }
#endif
