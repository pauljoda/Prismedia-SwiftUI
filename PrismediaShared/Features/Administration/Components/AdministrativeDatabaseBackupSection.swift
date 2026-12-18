import SwiftUI

struct AdministrativeDatabaseBackupSection: View {
    #if os(iOS)
        @State private var confirmsBackup = false
    #endif
    let isWorking: Bool
    let onCreate: () async -> Void

    var body: some View {
        Section {
            Button {
                #if os(iOS)
                    confirmsBackup = true
                #else
                    Task { await onCreate() }
                #endif
            } label: {
                FullWidthButtonLabel {
                    Label("Back up database now", systemImage: "externaldrive.badge.plus")
                }
            }
            .disabled(isWorking)
            #if os(iOS)
                .alert("Create a database backup?", isPresented: $confirmsBackup) {
                    Button("Create Backup") { Task { await onCreate() } }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Prismedia will save a new copy of the database in the server’s backup folder.")
                }
            #endif
        } footer: {
            Text("Creates a manual server-side backup using the configured backup storage.")
        }
    }
}

#if DEBUG
    #Preview("Database Backup") {
        Form {
            AdministrativeDatabaseBackupSection(isWorking: false, onCreate: {})
        }
    }
#endif
