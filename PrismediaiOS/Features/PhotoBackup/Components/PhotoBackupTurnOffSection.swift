import SwiftUI

struct PhotoBackupTurnOffSection: View {
    @State private var isConfirming = false
    let turnOff: () -> Void

    var body: some View {
        Section {
            Button(role: .destructive) {
                isConfirming = true
            } label: {
                Text("Turn Off Backup")
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
            }
            .confirmationDialog("Turn Off Photo Backup?", isPresented: $isConfirming, titleVisibility: .visible) {
                Button("Turn Off Backup", role: .destructive, action: turnOff)
            } message: {
                Text("Photos already backed up stay on the server.")
            }
        }
    }
}

#if DEBUG
    #Preview("Turn Off Photo Backup") {
        PreviewShell {
            Form { PhotoBackupTurnOffSection {} }
        }
    }
#endif
