import SwiftUI

/// Rates from one to five stars, or takes the rating back.
struct PhotoRatingMenu: View {
    let rating: Int?
    let rate: @MainActor (Int?) -> Void

    var body: some View {
        Menu {
            Picker("Rating", selection: Binding(get: { rating }, set: rate)) {
                ForEach((1...5).reversed(), id: \.self) { stars in
                    Text(verbatim: String(repeating: "★", count: stars))
                        .accessibilityLabel("\(stars) stars")
                        .tag(Int?.some(stars))
                }
                Text("No Rating").tag(Int?.none)
            }
        } label: {
            Label("Rating", systemImage: rating == nil ? "star" : "star.fill")
        }
        .accessibilityValue(rating.map { String(localized: "\($0) stars") } ?? String(localized: "No Rating"))
    }
}

#if DEBUG && os(iOS)
    #Preview("Photo Rating Menu") {
        PhotosPreview { _ in
            PhotoRatingMenu(rating: 4) { _ in }
        }
    }
#endif
