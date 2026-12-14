#if os(iOS)
    import SwiftUI

    /// How many photos rules match right now, and a few of them.
    struct PhotoRuleMatchesSection: View {
        let matches: PhotoRuleMatches?
        let errorMessage: String?

        private static let size = CGSize(width: 84, height: 84)

        var body: some View {
            if let errorMessage {
                Section { Text(errorMessage).foregroundStyle(PrismediaColor.destructive) }
            } else if let matches {
                Section {
                    if !matches.sample.isEmpty { samples(matches.sample) }
                } header: {
                    HStack {
                        Text("Matches")
                        Spacer()
                        Text(matches.total, format: .number).monospacedDigit()
                    }
                }
            }
        }

        private func samples(_ samples: [PhotoRuleMatches.Item]) -> some View {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 3) {
                    ForEach(samples, id: \.entity.id) {
                        PhotoThumbnailImage(photo: $0.entity, size: Self.size)
                    }
                }
            }
            .frame(height: Self.size.height)
            .scrollIndicators(.hidden)
            .listRowInsets(EdgeInsets())
            .accessibilityHidden(true)
        }
    }

    #if DEBUG
        #Preview("Photo Rule Matches") {
            PhotosPreview { _ in
                Form {
                    PhotoRuleMatchesSection(
                        matches: PhotoRuleMatches(
                            total: 120, sample: PhotosPreviewLibrary.photos.prefix(8).map { .init(entity: $0) }),
                        errorMessage: nil)
                }
            }
        }
    #endif
#endif
