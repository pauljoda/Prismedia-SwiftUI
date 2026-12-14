import SwiftUI

/// The tags of a photo and the ones used most, to add or remove with one tap. The host lays them out.
struct PhotoReviewTagChips: View {
    let subject: PhotoReviewSubject
    /// Whether there is room to write out what the symbols mean.
    var showsTitles = false
    let perform: (PhotoReviewAction) -> Void

    var body: some View {
        let tags = subject.tags ?? []
        let missing = subject.repeatedTags.filter { !tags.contains($0) }
        Group {
            chip("Other Tags", systemImage: "plus") { perform(.addTag) }
            if !missing.isEmpty {
                chip("Same as Last", systemImage: "repeat") { perform(.tag(added: missing, removed: [])) }
            }
            ForEach(tags + subject.quickTags.filter { !tags.contains($0) }, id: \.self) { name in
                let isChosen = tags.contains(name)
                PhotoTagChip(name: name, isChosen: isChosen) {
                    perform(isChosen ? .tag(added: [], removed: [name]) : .tag(added: [name], removed: []))
                }
            }
        }
        .disabled(subject.tags == nil)
        .animation(.snappy, value: tags)
    }

    /// An action among the tags, in their shape.
    private func chip(
        _ title: LocalizedStringKey, systemImage: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: PrismediaSpacing.small) {
                Image(systemName: systemImage).font(.subheadline.weight(.semibold))
                if showsTitles { Text(title).font(.subheadline).lineLimit(1) }
            }
            .padding(.horizontal, PrismediaSpacing.medium)
            .frame(minWidth: 44, minHeight: 34)
            .background(PrismediaColor.controlFill, in: .capsule)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Review Tags") {
        PhotosPreview { _ in PhotoReviewTagChips(subject: PhotosPreviewLibrary.subject(), showsTitles: true) { _ in } }
    }
#endif
