import CoreGraphics

/// Whether fullscreen video turns the window to landscape. Only a compact-width
/// iPhone window follows the app's orientation mask: an iPad window, and the
/// regular-width inner display of iPhone Duo, rotate with the device instead.
enum VideoFullscreenOrientationPolicy {
    /// The rendered picture accounts for phone recordings with a rotation transform.
    /// Use stream dimensions for compatibility playback and while a stream has no frames.
    static func prefersLandscape(picture: CGSize, metadata: VideoPlaybackDisplayMetadata?) -> Bool {
        if picture.width > 0, picture.height > 0 {
            return picture.width > picture.height
        }
        guard let width = metadata?.width, let height = metadata?.height, width > 0, height > 0
        else { return false }
        return width > height
    }

    static func forcesLandscape(isPad: Bool, isCompactWidth: Bool) -> Bool {
        !isPad && isCompactWidth
    }
}
