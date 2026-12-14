import SwiftUI

/// A tag that can be added to, or taken out of, what a page shows.
struct PhotoTagChip: View {
    let name: String
    var count: Int?
    var isChosen = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PrismediaSpacing.extraSmall) {
                Text(name).lineLimit(1)
                if let count {
                    Text(count, format: .number)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(PrismediaColor.textSecondary)
                }
                if isChosen { Image(systemName: "xmark").font(.caption2.weight(.bold)) }
            }
            .font(.subheadline)
            .padding(.horizontal, PrismediaSpacing.medium)
            .frame(minHeight: 34)
            .background(PrismediaColor.controlFill, in: .capsule)
            .overlay { if isChosen { Capsule().strokeBorder(PrismediaColor.accent, lineWidth: 1.5) } }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isChosen ? "Remove \(name)" : "Add \(name)")
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Tag Chips") {
        PhotosPreview { _ in
            HStack {
                PhotoTagChip(name: "hiking", count: 185) {}
                PhotoTagChip(name: "night", isChosen: true) {}
            }
        }
    }
#endif
