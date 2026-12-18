import SwiftUI

struct AccountAvatar: View {
    let user: UserAccount
    var prominent = false
    @ScaledMetric(relativeTo: .caption) private var diameter: CGFloat = 34

    var body: some View {
        let size = prominent ? diameter * 1.5 : diameter
        Text(initials)
            .font(prominent ? .headline : .caption.bold())
            .foregroundStyle(prominent ? PrismediaColor.onAccent : PrismediaColor.textPrimary)
            .frame(width: size, height: size)
            .background((prominent ? PrismediaColor.accent : PrismediaColor.strongControlFill).gradient, in: Circle())
            .accessibilityHidden(true)
    }

    private var initials: String {
        let parts = user.displayName.split(whereSeparator: \.isWhitespace).prefix(2)
        let letters = parts.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? String(user.username.prefix(1)).uppercased() : letters.uppercased()
    }
}

#if DEBUG
    #Preview {
        AccountAvatar(user: PrismediaPreviewData.user, prominent: true)
    }
#endif
