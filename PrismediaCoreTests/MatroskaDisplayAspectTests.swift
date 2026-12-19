import Foundation
import XCTest

@testable import PrismediaCore

final class MatroskaDisplayAspectTests: XCTestCase {
    func testExplicitDisplayRatioIsIndependentOfCodedWidth() {
        let header = sample(unit: 3)
        XCTAssertEqual(MatroskaDisplayAspect.ratio(in: header, width: 1920, height: 1080), "4:3")
        XCTAssertNil(MatroskaDisplayAspect.ratio(in: header, width: 1440, height: 1080))
        XCTAssertNil(MatroskaDisplayAspect.ratio(in: sample(unit: 0), width: 1920, height: 1080))
        XCTAssertNil(MatroskaDisplayAspect.ratio(in: sample(unit: 3, copies: 2), width: 1920, height: 1080))
        for length in 0..<header.count {
            XCTAssertNil(MatroskaDisplayAspect.ratio(in: header.prefix(length), width: 1920, height: 1080))
        }
    }

    private func sample(unit: UInt8, copies: Int = 1) -> Data {
        let video: [UInt8] = [
            0xB0, 0x82, 7, 128, 0xBA, 0x82, 4, 56,
            0x54, 0xB0, 0x81, 4, 0x54, 0xBA, 0x81, 3, 0x54, 0xB2, 0x81, unit,
        ]
        let entry: [UInt8] = [0xAE, 0x99, 0x83, 0x81, 1, 0xE0, 0x94] + video
        let tracks = Array(repeating: entry, count: copies).flatMap { $0 }
        return Data([0x18, 0x53, 0x80, 0x67, 0xFF, 0x16, 0x54, 0xAE, 0x6B, 0x80 | UInt8(tracks.count)] + tracks)
    }
}
