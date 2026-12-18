import SwiftUI

#if os(iOS) || os(macOS)
    struct FavoritesRatingSheet: View {
        @Environment(\.dismiss) private var dismiss
        let item: EntityThumbnail
        let mutator: any EntityDetailMutating
        let onChange: () -> Void
        @State private var saving = false
        @State private var errorMessage: String?

        var body: some View {
            NavigationStack {
                ScrollView {
                    VStack(spacing: PrismediaSpacing.large) {
                        DashboardActivityArtwork(item: item, height: 116)
                        Text(item.title).font(.headline).multilineTextAlignment(.center)
                        EntityDetailStarRatingControl(value: item.rating, isDisabled: saving, onChange: save)
                        if item.rating != nil {
                            Button("Clear Rating", systemImage: "star.slash") { save(nil) }.disabled(saving)
                        }
                        if let errorMessage {
                            Text(errorMessage).font(.callout).foregroundStyle(PrismediaColor.textSecondary)
                        }
                    }
                    .padding(PrismediaSpacing.large)
                    .frame(maxWidth: .infinity)
                }
                .navigationTitle("Your Rating")
                .prismediaInlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        PrismediaToolbarActionButton("Close", systemImage: "xmark") { dismiss() }
                    }
                }
            }
            .interactiveDismissDisabled(saving)
            .presentationDetents([.medium, .large])
        }

        private func save(_ value: Int?) {
            guard !saving else { return }
            saving = true
            Task {
                defer { saving = false }
                do {
                    _ = try await mutator.updateRating(id: item.id, value: value)
                    onChange()
                    dismiss()
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
#endif
