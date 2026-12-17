import SwiftUI

#if os(iOS) || os(macOS)
    struct AdministrativeFileBrowserView: View {
        @Environment(AdministrativeFileWorkspace.self) private var workspace
        @State private var listing = AdministrativeCollectionLoadState<AdministrativeFileEntry>()
        @State private var loadedLocation: AdministrativeFileLocation?
        let location: AdministrativeFileLocation
        let service: any FileAdministrationServicing

        private var isReadOnly: Bool { !workspace.isWritable(location.rootID) }
        private var query: Binding<String> {
            Binding(get: { workspace.queries[location] ?? "" }, set: { workspace.queries[location] = $0 })
        }
        private var entries: [AdministrativeFileEntry] {
            let search = query.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return listing.items.filter {
                search.isEmpty || $0.name.localizedStandardContains(search) || $0.mimeType?.localizedStandardContains(search) == true
            }.sorted {
                if workspace.foldersFirst && $0.isDirectory != $1.isDirectory { return $0.isDirectory }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        }

        var body: some View {
            let filtered = entries
            List {
                controls(count: filtered.count).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                if let notice = workspace.notice {
                    Label(notice, systemImage: "checkmark.circle").font(.subheadline)
                }
                if let error = listing.errorMessage {
                    PrismediaRetryView(
                        title: "Couldn’t Load Folder", message: error, isRetrying: listing.isLoading,
                        retry: { Task { await load() } })
                }
                if filtered.isEmpty, listing.errorMessage == nil {
                    emptyState
                }
                ForEach(filtered) { entry in
                    AdministrativeFileEntryRow(
                        entry: entry, isReadOnly: isReadOnly, isBusy: workspace.isBlocked,
                        open: {
                            if entry.isDirectory {
                                workspace.path.append(.init(rootID: entry.rootID, rootLabel: location.rootLabel, path: entry.path))
                            } else {
                                workspace.handle(.details, entry: entry)
                            }
                        },
                        perform: { workspace.handle($0, entry: entry) })
                }
            }
            .prismediaScreenBackground()
            .navigationTitle(location.path.isEmpty ? location.rootLabel : location.path.split(separator: "/").last.map(String.init) ?? location.rootLabel)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) { fileActionsMenu.prismediaToolbarActionLabelStyle() }
            }
            .refreshable { await PrismediaRefreshAction.perform { await load() } }
            .dropDestination(for: URL.self) { urls, _ in
                guard !workspace.isBlocked, !isReadOnly, listing.isReady, !urls.isEmpty else { return false }
                workspace.beginTransfer(.upload(urls, location))
                return true
            }
            .task(id: workspace.revision) { await load() }
        }

        private func controls(count: Int) -> some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                HStack(spacing: PrismediaSpacing.medium) {
                    PrismediaFilterField(label: "Filter folder", prompt: "Filter files and folders", text: query)
                    if !isReadOnly {
                        PrismediaButton("Upload Files", systemImage: "square.and.arrow.up", form: .compactIcon) {
                            chooseUpload(folder: false)
                        }
                        .disabled(workspace.isBlocked || !listing.isReady)
                    }
                }
                HStack(spacing: PrismediaSpacing.medium) {
                    Menu {
                        Button("All Libraries", systemImage: "externaldrive") { workspace.path.removeAll() }
                        ForEach(Array(workspace.path.enumerated()), id: \.element) { index, ancestor in
                            Button(ancestor.displayPath, systemImage: "folder") {
                                workspace.path = Array(workspace.path.prefix(index + 1))
                            }
                        }
                    } label: {
                        Label(location.displayPath, systemImage: "folder")
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    if isReadOnly { Label("Read Only", systemImage: "lock") }
                    Text(count == 1 ? "1 item" : "\(count) items").monospacedDigit()
                }
                .font(.subheadline)
                .foregroundStyle(PrismediaColor.textSecondary)
            }
            .padding(.vertical, PrismediaSpacing.medium)
        }

        @ViewBuilder private var emptyState: some View {
            if listing.isLoading {
                PrismediaLoadingView("Loading folder…")
            } else if !query.wrappedValue.isEmpty {
                ContentUnavailableView.search(text: query.wrappedValue)
            } else {
                ContentUnavailableView("Empty Folder", systemImage: "folder",
                    description: Text(isReadOnly ? "This folder is read only." : "Upload files or create a folder here."))
            }
        }

        private var fileActionsMenu: some View {
            @Bindable var state = workspace
            return Menu("File Actions", systemImage: "ellipsis.circle") {
                Toggle("Folders First", systemImage: "folder", isOn: $state.foldersFirst)
                Button("Refresh Folder", systemImage: "arrow.clockwise") { Task { await load() } }
                    .disabled(listing.isLoading)
                if !isReadOnly {
                    Section {
                        Button("New Folder", systemImage: "folder.badge.plus") { workspace.presentation = .name(.createFolder) }
                        Button("Upload Files", systemImage: "square.and.arrow.up") { chooseUpload(folder: false) }
                        Button("Upload Folder", systemImage: "folder.badge.plus") { chooseUpload(folder: true) }
                    }.disabled(!listing.isReady)
                }
                Button("Download Folder", systemImage: "arrow.down.circle") {
                    workspace.beginTransfer(.archive(location, name: location.displayPath))
                }
                Button("Rescan", systemImage: "arrow.trianglehead.2.clockwise") { workspace.rescanLocation = location }
                    .disabled(!listing.isReady)
                #if os(iOS)
                    Button("Open Web Manager", systemImage: "safari") { workspace.showsWebManager = true }
                #endif
            }
            .disabled(workspace.isBlocked)
        }

        private func chooseUpload(folder: Bool) {
            workspace.importsFolder = folder
            workspace.importerLocation = location
            workspace.showsImporter = true
        }

        private func load() async {
            let request = listing.begin(clearingItems: loadedLocation != location)
            loadedLocation = location
            do {
                let response = try await service.children(rootID: location.rootID, path: location.path)
                listing.succeed(response.entries, request: request, isCancelled: Task.isCancelled)
            } catch {
                listing.fail(error, request: request, isCancelled: Task.isCancelled)
            }
        }
    }

    #if DEBUG
        #Preview("File Browser") {
            NavigationStack {
                AdministrativeFileBrowserView(
                    location: .init(rootID: Step4AdministrationPreviewService.rootID, rootLabel: "Movies", path: ""),
                    service: Step4AdministrationPreviewService()
                )
                .environment(AdministrativeFileWorkspace())
            }
        }
    #endif
#endif
