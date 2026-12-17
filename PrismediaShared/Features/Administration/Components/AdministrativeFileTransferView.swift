import SwiftUI
import UniformTypeIdentifiers

#if os(iOS) || os(macOS)
    struct AdministrativeFileTransferView: View {
        @Environment(\.dismiss) private var dismiss
        @State private var exportDocument: AdministrativeFileExportDocument?
        @State private var showsExporter = false
        @State private var exportError: String?
        @State private var selectedExpanded = false
        @State private var skippedExpanded = false
        let session: AdministrativeFileTransferSession

        var body: some View {
            NavigationStack {
                Form {
                    if session.phase != .review {
                        AdministrativeFileTransferStatusView(
                            title: session.isCancelling ? "Cancelling…" : session.title,
                            detail: session.detail, progress: session.progress,
                            isWorking: session.isWorking)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                    }
                    if case .upload(_, let location) = session.request {
                        Section("Destination") {
                            Label(location.displayPath, systemImage: "folder")
                                .fixedSize(horizontal: false, vertical: true)
                            if session.phase == .review {
                                DisclosureGroup(isExpanded: $selectedExpanded) {
                                    ForEach(session.pendingUploads) { item in
                                        LabeledContent {
                                            if let bytes = item.sizeBytes {
                                                Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                                                    .font(.caption.monospacedDigit())
                                            }
                                        } label: {
                                            Text(item.relativePath).fixedSize(horizontal: false, vertical: true)
                                        }
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                                        Text("Selected Files").font(.headline)
                                        Text(session.detail).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        if !session.skippedPaths.isEmpty {
                            Section {
                                DisclosureGroup("Skipped (\(session.skippedPaths.count))", isExpanded: $skippedExpanded) {
                                    ForEach(session.skippedPaths, id: \.self) { Text($0) }
                                }
                            } footer: {
                                Text("These names already exist in the destination or appear more than once in the selection.")
                            }
                        }
                    }
                    if let error = exportError ?? session.errorMessage {
                        Section {
                            Text(error).foregroundStyle(PrismediaColor.destructive)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if session.phase == .review || session.phase == .ready || session.canRetry {
                        Section {
                            primaryAction
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets())
                        }
                    }
                }
                .prismediaScreenBackground()
                .navigationTitle(session.isCancelling ? "Cancelling…" : session.title)
                .onChange(of: session.phase, initial: true) {
                    if session.phase == .review { selectedExpanded = session.pendingUploads.count <= 5 }
                }
                .onChange(of: session.skippedPaths.count, initial: true) {
                    skippedExpanded = session.skippedPaths.count <= 5
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton(
                            session.isWorking ? "Cancel Transfer" : "Done", systemImage: "xmark"
                        ) {
                            if session.isWorking { session.cancel() } else { dismiss() }
                        }.disabled(session.isCancelling && session.isWorking)
                    }
                }
                .task { if session.phase == .idle { await session.run() } }
                .onChange(of: session.download, initial: true) {
                    if session.download != nil { prepareExport() }
                }
                .fileExporter(
                    isPresented: $showsExporter, document: exportDocument, contentTypes: [.data],
                    defaultFilename: session.download?.suggestedFileName,
                    onCompletion: { result in
                        exportDocument = nil
                        switch result {
                        case .success: dismiss()
                        case .failure(let error): exportError = error.localizedDescription
                        }
                    },
                    onCancellation: { exportDocument = nil })
            }
            .interactiveDismissDisabled(session.isWorking)
            #if os(macOS)
                .frame(minWidth: 400, minHeight: 350)
            #endif
        }

        private var primaryAction: some View {
            let save = session.phase == .ready
            let retry = session.uploadResult == nil ? "Retry" : "Retry Failed Files"
            let title = save ? "Save File" : session.phase == .review ? "Upload" : retry
            let symbol = save ? "square.and.arrow.down" : session.phase == .review ? "arrow.up.doc" : "arrow.clockwise"
            return PrismediaButton(
                title, systemImage: symbol, variant: .prominent, form: .fill, primaryTint: PrismediaColor.onMedia
            ) {
                if save { prepareExport() }
                else { Task { await session.run() } }
            }
        }

        private func prepareExport() {
            guard let file = session.download else { return }
            exportError = nil
            do {
                exportDocument = try AdministrativeFileExportDocument(sourceURL: file.localURL)
                showsExporter = true
            } catch { exportError = error.localizedDescription }
        }
    }
#endif
