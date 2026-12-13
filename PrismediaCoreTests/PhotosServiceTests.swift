import XCTest

@testable import PrismediaCore

final class PhotosServiceTests: XCTestCase {
    func testTimelineKeepsPositionsAndReadsDaysWithoutATimeZone() async throws {
        let (service, loader) = service([
            .json(#"{"days":[{"date":"2026-01-31","shapes":[133,75]},{"date":null,"shapes":[100]}],"totalCount":3}"#)
        ])
        var filters = PhotoFilters()
        filters.query = " sea "
        filters.isFavorite = true
        filters.days = PhotoDayRange(
            first: LocalDay(year: 2025, month: 12, day: 1), last: LocalDay(year: 2026, month: 1, day: 31))

        let timeline = try await service.timeline(filters)

        XCTAssertEqual(
            timeline.days,
            [
                PhotoDay(date: LocalDay(year: 2026, month: 1, day: 31), start: 0, shapes: [133, 75]),
                PhotoDay(date: nil, start: 2, shapes: [100]),
            ])
        XCTAssertEqual(timeline.total, 3)
        let url = try XCTUnwrap(loader.requests.first?.url)
        XCTAssertEqual(url.path, "/api/photos/timeline")
        XCTAssertEqual(
            Set(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []),
            [
                URLQueryItem(name: "query", value: "sea"),
                URLQueryItem(name: "favorite", value: "true"),
                URLQueryItem(name: "takenFrom", value: "2025-12-01"),
                URLQueryItem(name: "takenTo", value: "2026-01-31"),
                URLQueryItem(name: "hideNsfw", value: "true"),
            ])
    }

    func testDatesThatChangedMeanwhileAreNotMoved() async throws {
        let (service, loader) = service([
            .json(#"{"code":"photo_dates_changed","message":"Changed"}"#, statusCode: 409),
            .json(#"{"code":"request_invalid","message":"No"}"#, statusCode: 400),
        ])
        let first = try XCTUnwrap(LocalDateTime("2026-03-29T02:30:15.5"))

        let moved = try await service.moveDates(of: [UUID()], from: first, by: -90)
        XCTAssertFalse(moved)
        let body = try XCTUnwrap(loader.requests.first?.httpBody)
        let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(sent["firstTakenAt"] as? String, "2026-03-29T02:30:15")
        XCTAssertEqual(sent["minutes"] as? Int, -90)

        do {
            _ = try await service.moveDates(of: [UUID()], from: first, by: 60)
            XCTFail("Other failures are reported")
        } catch {}
    }

    func testLargeChangesAreSentInParts() async throws {
        let (service, loader) = service(Array(repeating: .json(#"{"updatedCount":1}"#), count: 2))
        try await service.rate((0..<1001).map { _ in UUID() }, 5)
        XCTAssertEqual(loader.requests.count, 2)
    }

    func testLocalTimesMoveWithoutMeetingSummerTime() throws {
        let time = try XCTUnwrap(LocalDateTime("2026-03-28T23:45:30"))
        XCTAssertEqual(time.adding(minutes: 24 * 60).wireValue, "2026-03-29T23:45:30")
        XCTAssertEqual(time.minutes(to: try XCTUnwrap(LocalDateTime("2026-03-29T00:15:00"))), 30)
        XCTAssertEqual(time.day, LocalDay(year: 2026, month: 3, day: 28))
        XCTAssertNil(LocalDay("2026-13-01"))
        XCTAssertEqual(LocalMonth(year: 2028, month: 2).length, 29)
        XCTAssertEqual(LocalMonth(year: 2026, month: 2).leadingDays(firstWeekday: 2), 6)
    }

    private func service(_ responses: [MockHTTPDataLoader.Response]) -> (PhotosService, MockHTTPDataLoader) {
        let loader = MockHTTPDataLoader(responses: responses)
        let client = PrismediaAPIClient(serverURL: URL(string: "https://media.example.test")!, loader: loader)
        return (PhotosService(client: client), loader)
    }
}
