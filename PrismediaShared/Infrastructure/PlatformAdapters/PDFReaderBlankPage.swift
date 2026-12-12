#if os(iOS) || os(macOS)
    import CoreGraphics
    import PDFKit

    /// An empty side of a two-page spread, opposite a cover or a lone last page. It takes
    /// the size of the page it faces and paints itself the colour of the canvas around it, so
    /// the page keeps to its own side of the gutter.
    final class PDFReaderBlankPage: PDFPage {
        private var canvasColor = CGColor(gray: 0, alpha: 1)

        convenience init(facing page: PDFPage, canvasColor: CGColor) {
            self.init()
            self.canvasColor = canvasColor
            for box in [PDFDisplayBox.mediaBox, .cropBox] {
                setBounds(page.bounds(for: box), for: box)
            }
            rotation = page.rotation
        }

        override func draw(with box: PDFDisplayBox, to context: CGContext) {
            context.saveGState()
            context.setFillColor(canvasColor)
            context.fill(bounds(for: box).insetBy(dx: -4, dy: -4))
            context.restoreGState()
        }
    }
#endif
