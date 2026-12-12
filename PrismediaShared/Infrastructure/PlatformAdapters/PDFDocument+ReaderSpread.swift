#if os(iOS) || os(macOS)
    import CoreGraphics
    import PDFKit

    /// PDFKit centres a lone page across a spread, so the reader adds blank sides to the
    /// open document (never to the file) and addresses pages by their index among the
    /// document's own pages.
    extension PDFDocument {
        private var leadingBlankCount: Int {
            page(at: 0) is PDFReaderBlankPage ? 1 : 0
        }

        private var trailingBlankCount: Int {
            pageCount > 1 && page(at: pageCount - 1) is PDFReaderBlankPage ? 1 : 0
        }

        /// The number of pages the file holds, without blank sides.
        var contentPageCount: Int {
            pageCount - leadingBlankCount - trailingBlankCount
        }

        func contentPage(at index: Int) -> PDFPage? {
            guard contentPageCount > 0 else { return nil }
            return page(at: max(0, min(index, contentPageCount - 1)) + leadingBlankCount)
        }

        /// The index of a page among the file's own pages; a blank side answers with the
        /// page it faces.
        func contentIndex(for page: PDFPage) -> Int {
            max(0, min(index(for: page) - leadingBlankCount, contentPageCount - 1))
        }

        /// Adds or removes blank sides to match a spread; `nil` leaves only the file's pages.
        /// The sides take `canvasColor`, so they read as empty canvas.
        func applyBlankSides(for spread: PDFReaderSpread?, canvasColor: CGColor) {
            let needsLeading = spread?.hasLeadingBlank ?? false
            let needsTrailing = spread?.hasTrailingBlank ?? false
            if needsTrailing != (trailingBlankCount > 0) {
                if needsTrailing, let last = page(at: pageCount - 1) {
                    insert(PDFReaderBlankPage(facing: last, canvasColor: canvasColor), at: pageCount)
                } else {
                    removePage(at: pageCount - 1)
                }
            }
            if needsLeading != (leadingBlankCount > 0) {
                if needsLeading, let first = page(at: 0) {
                    insert(PDFReaderBlankPage(facing: first, canvasColor: canvasColor), at: 0)
                } else {
                    removePage(at: 0)
                }
            }
        }

        /// The direction the file records in its viewer preferences, left to right when it
        /// records none.
        var recordedReadingDirection: PageReadingDirection {
            var preferences: CGPDFDictionaryRef?
            var direction: UnsafePointer<CChar>?
            guard let catalog = documentRef?.catalog,
                CGPDFDictionaryGetDictionary(catalog, "ViewerPreferences", &preferences),
                let preferences,
                CGPDFDictionaryGetName(preferences, "Direction", &direction),
                let direction
            else { return .leftToRight }
            return String(cString: direction) == "R2L" ? .rightToLeft : .leftToRight
        }
    }
#endif
