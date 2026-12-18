import SwiftUI

struct ContinueMenu: View {
    let item: EntityThumbnail
    let dismissed: Bool
    let service: ContinueService
    let onChanged: () -> Void
    let showDetail: () -> Void
    @State private var pending = false
    @State private var failed = false
    @State private var confirming = false

    var body: some View {
        PrismediaButton("More Actions for \(item.title)", systemImage: "ellipsis", form: .actionIcon, menuContent: {
            Button("Show Details", systemImage: "info.circle", action: showDetail)
            if !dismissed && service.canComplete(item) {
                Button("Mark Complete", systemImage: "checkmark.circle") { confirming = true }
            }
            Button(
                dismissed ? "Restore to Continue" : "Dismiss from Continue",
                systemImage: dismissed ? "arrow.uturn.backward" : "minus.circle"
            ) { update(complete: false) }
        })
        .disabled(pending)
        .confirmationDialog("Mark “\(item.title)” complete?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Mark Complete") { update(complete: true) }
        }
        .alert("Couldn’t Update Continue", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check your connection or open the title to review its progress.")
        }
    }

    private func update(complete: Bool) {
        guard !pending else { return }
        pending = true
        Task {
            defer { pending = false }
            do {
                if complete {
                    try await service.complete(item)
                } else {
                    try await service.loader.setDismissed(!dismissed, id: item.id)
                }
                onChanged()
                service.dependencies.onEntityMutated()
            } catch {
                failed = true
            }
        }
    }
}

#if DEBUG
    #Preview("Continue options") {
        let service = ContinueService(loader: StatisticsPreviewLoader(), dependencies: .statisticsPreview)
        ContinueMenu(item: PrismediaPreviewData.book, dismissed: false, service: service, onChanged: {}, showDetail: {})
            .preferredColorScheme(.dark)
    }
#endif
