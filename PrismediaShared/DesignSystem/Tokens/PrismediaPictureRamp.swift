import SwiftUI

/// Functional scales underneath the picture controls, independent of the artwork palette.
enum PrismediaPictureRamp {
    static let shadows = [Color(white: 0.08), Color(white: 0.30), Color(white: 0.78)]
    static let brightness = [Color(white: 0.16), Color(white: 0.55), Color.white]
    static let contrast = [Color(white: 0.55), Color(white: 0.24), Color(white: 0.95)]
    static let saturation = [Color.gray, Color.pink]
    static let warmth = [Color.blue, Color(white: 0.87), Color.orange]
    static let hue: [Color] = [.cyan, .blue, .purple, .red, .yellow, .green, .cyan]
}
