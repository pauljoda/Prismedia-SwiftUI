import PDFKit
import XCTest

@testable import PrismediaCore

final class PDFReaderLayoutModeTests: XCTestCase {
    func testReaderModesRoundTripAndUnknownModesUseTheContinuousDefault() {
        XCTAssertEqual(PDFReaderLayoutMode(readerMode: .paged), .paged)
        XCTAssertEqual(PDFReaderLayoutMode(readerMode: .scrolled), .continuous)
        XCTAssertEqual(PDFReaderLayoutMode.paged.readerMode, .paged)
        XCTAssertEqual(PDFReaderLayoutMode.continuous.readerMode, .scrolled)
        XCTAssertEqual(PDFReaderLayoutMode(readerMode: nil), .continuous)
        XCTAssertEqual(PDFReaderLayoutMode(readerMode: .webtoon), .continuous)
    }

    func testSpreadsPairPagesFromTheFirstAndPageBySpread() {
        let five = PDFReaderSpread(pageCount: 5, firstPageIsCover: false)
        XCTAssertEqual([0, 1, 2, 3, 4].map(five.firstPage(showing:)), [0, 0, 2, 2, 4])
        XCTAssertEqual([0, 1, 3, 4].map(five.nextPage(from:)), [2, 2, 4, 4])
        XCTAssertEqual([1, 3, 4].map(five.previousPage(from:)), [0, 0, 2])
        XCTAssertTrue(five.hasNextPage(from: 3))
        XCTAssertFalse(five.hasNextPage(from: 4))
        XCTAssertFalse(five.hasLeadingBlank)
        XCTAssertTrue(five.hasTrailingBlank)
        XCTAssertFalse(PDFReaderSpread(pageCount: 2, firstPageIsCover: false).hasNextPage(from: 0))
    }

    func testCoverStandsAloneAndLaterPagesPairAfterIt() {
        let six = PDFReaderSpread(pageCount: 6, firstPageIsCover: true)
        XCTAssertEqual([0, 1, 2, 3, 4, 5].map(six.firstPage(showing:)), [0, 1, 1, 3, 3, 5])
        XCTAssertEqual([0, 1, 2, 4, 5].map(six.nextPage(from:)), [1, 3, 3, 5, 5])
        XCTAssertEqual([0, 1, 2, 3, 5].map(six.previousPage(from:)), [0, 0, 0, 1, 3])
        XCTAssertFalse(six.hasNextPage(from: 5))
        XCTAssertTrue(six.hasLeadingBlank)
        XCTAssertTrue(six.hasTrailingBlank)
        XCTAssertFalse(PDFReaderSpread(pageCount: 5, firstPageIsCover: true).hasTrailingBlank)
    }

    #if os(macOS)
        @MainActor
        func testBlankSidesNeverShiftTheFilesOwnPageIndexes() throws {
            let canvas = CGColor(gray: 0, alpha: 1)
            let document = PDFDocument()
            for index in 0..<6 { document.insert(PDFPage(), at: index) }
            let third = try XCTUnwrap(document.page(at: 2))

            document.applyBlankSides(for: PDFReaderSpread(pageCount: 6, firstPageIsCover: true), canvasColor: canvas)
            document.applyBlankSides(for: PDFReaderSpread(pageCount: 6, firstPageIsCover: true), canvasColor: canvas)
            XCTAssertEqual(document.pageCount, 8)
            XCTAssertEqual(document.contentPageCount, 6)
            XCTAssertEqual(document.contentIndex(for: third), 2)
            XCTAssertTrue(document.contentPage(at: 2) === third)

            document.applyBlankSides(for: PDFReaderSpread(pageCount: 6, firstPageIsCover: false), canvasColor: canvas)
            XCTAssertEqual(document.pageCount, 6)
            document.applyBlankSides(for: nil, canvasColor: canvas)
            XCTAssertEqual(document.contentIndex(for: third), 2)
        }
    #endif

    func testProgressRequestPersistsTheSelectedPDFReaderMode() {
        let bookID = UUID()

        for mode in PDFReaderLayoutMode.allCases {
            let request = DocumentReaderProgressMapper.request(
                bookID: bookID,
                index: 1,
                total: 3,
                unit: .page,
                mode: mode.readerMode,
                location: nil
            )

            XCTAssertEqual(request.mode, mode.readerMode)
        }
    }
}
