import SwiftUI

struct AdministrativeTranscodeCacheSection: View {
    #if os(iOS)
        @State private var confirmsClear = false
    #endif
    let status: AdministrativeTranscodeCacheStatus?
    let isWorking: Bool
    let onClear: () async -> Void

    var body: some View {
        Section {
            LabeledContent("Current usage", value: cacheDescription)
            Button(role: .destructive) {
                #if os(iOS)
                    confirmsClear = true
                #else
                    Task { await onClear() }
                #endif
            } label: {
                FullWidthButtonLabel {
                    Label("Clear transcode cache", systemImage: "trash")
                }
            }
            .disabled(isWorking || status?.usedBytes == 0)
            #if os(iOS)
                .alert("Clear the transcode cache?", isPresented: $confirmsClear) {
                    Button("Clear Cache", role: .destructive) { Task { await onClear() } }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This removes prepared streams from the server. Prismedia recreates them on demand. Source files stay in place.")
                }
            #endif
        } header: {
            Text("Storage")
        } footer: {
            Text("Prismedia recreates cleared streams when needed.")
        }
    }

    private var cacheDescription: String {
        guard let status else { return "Unavailable" }
        let used = ByteCountFormatter.string(fromByteCount: status.usedBytes, countStyle: .file)
        guard status.maxBytes > 0 else { return used }
        let maximum = ByteCountFormatter.string(fromByteCount: status.maxBytes, countStyle: .file)
        return "\(used) of \(maximum)"
    }
}

#if DEBUG
    #Preview("Transcode Cache") {
        Form {
            AdministrativeTranscodeCacheSection(
                status: AdministrativeTranscodeCacheStatus(
                    usedBytes: 512_000_000,
                    maxBytes: 4_000_000_000
                ),
                isWorking: false,
                onClear: {}
            )
        }
    }
#endif
