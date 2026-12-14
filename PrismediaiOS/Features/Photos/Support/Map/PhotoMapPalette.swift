import CoreGraphics
import Foundation

/// The quiet dark colors of the map, which is drawn outside SwiftUI. The web draws the same map with them.
enum PhotoMapPalette {
    static let sea = color(0x07090D)
    static let land = color(0x17191D)
    static let river = color(0x0C0F15)
    static let region = color(0x24262B)
    static let border = color(0x4A4D55)
    static let town = color(0x92959D)
    static let route = color(0x8EA3D6)
    static let routeEdge = color(0x05070B, opacity: 0.6)
    static let stop = color(0xF5F5F6)

    private static func color(_ hex: UInt32, opacity: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: opacity)
    }
}
