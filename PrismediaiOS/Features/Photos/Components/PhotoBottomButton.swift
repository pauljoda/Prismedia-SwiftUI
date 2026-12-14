import SwiftUI

/// What a page of photos leads to, readable over the photos that scroll behind it.
struct PhotoBottomButton: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let title: LocalizedStringKey
    let systemImage: String
    /// Whether it deletes something for good.
    var isDestructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .frame(maxWidth: horizontalSizeClass == .compact ? 420 : 320, minHeight: 44)
        }
        .buttonStyle(.glassProminent)
        .tint(isDestructive ? PrismediaColor.destructive : PrismediaColor.accent)
        .foregroundStyle(isDestructive ? PrismediaColor.onMedia : PrismediaColor.onAccent)
        .buttonBorderShape(.roundedRectangle(radius: PrismediaRadius.control))
        // On one side, where no fold runs through it.
        .frame(maxWidth: .infinity, alignment: horizontalSizeClass == .compact ? .center : .trailing)
        .padding(.horizontal, PrismediaSpacing.large)
        .padding(.bottom, PrismediaSpacing.small)
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Bottom Button") {
        PhotosPreview { _ in
            VStack {
                PhotoBottomButton(title: "Trash 4 · 1.2 MB", systemImage: "trash") {}
                PhotoBottomButton(title: "Delete 4", systemImage: "trash", isDestructive: true) {}
            }
            .frame(maxHeight: .infinity)
            .background(LinearGradient(colors: [.teal, .black], startPoint: .top, endPoint: .bottom))
        }
    }
#endif
