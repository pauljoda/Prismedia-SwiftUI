import SwiftUI

public enum EPUBReaderTheme: String, CaseIterable, Codable, Hashable, Sendable {
    case system
    case paper
    case light
    case sepia
    case gray
    case dark

    /// The appearance that keeps controls readable over this page. System pages follow the app, which is dark.
    var chromeScheme: ColorScheme {
        switch self {
        case .paper, .light, .sepia, .gray: .light
        case .system, .dark: .dark
        }
    }
}
