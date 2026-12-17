import Foundation

/// Non-destructive picture corrections. All channels use signed percentages except hue in degrees.
struct VisualAdjustments: Codable, Equatable, Sendable {
    var shadows: Double = 0
    var brightness: Double = 0
    var contrast: Double = 0
    var saturation: Double = 0
    var warmth: Double = 0
    var hue: Double = 0

    static let neutral = Self()
}
