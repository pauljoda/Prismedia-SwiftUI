import CoreGraphics

/// A view-local correction to the playing picture, independent of window orientation.
struct VideoPictureRotation: Equatable {
    private(set) var degrees = 0

    mutating func turnClockwise() {
        degrees = (degrees + 90) % 360
    }

    /// Give the renderer the transposed viewport before turning it. Its existing Fit
    /// or Fill policy then uses the long edge of the display without distorting video.
    func canvas(in viewport: CGSize) -> CGSize {
        degrees.isMultiple(of: 180) ? viewport : CGSize(width: viewport.height, height: viewport.width)
    }
}
