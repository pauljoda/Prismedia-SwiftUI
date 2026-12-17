import MapKit
import XCTest

@testable import PrismediaCore

final class PhotosServiceTests: XCTestCase {
    @MainActor
    func testAlbumSearchMatchesAllTermsAcrossTitleAndLocation() {
        let search = PhotoAlbumSearch()
        let coast = PhotoAlbum(id: UUID(), title: "Pacific Coast", kind: .album, photoCount: 4)
        let phone = PhotoAlbum(id: UUID(), title: "Travel Camera", kind: .device, location: "Pacific", photoCount: 3)
        let albums = [coast, phone]
        search.query = "  coast  PACIFIC "
        XCTAssertEqual(search.albums(in: albums), [coast])
        search.query = "Pacific travel"
        XCTAssertEqual(search.albums(in: albums), [phone])
        search.query = "Camera Coast"
        XCTAssertTrue(search.albums(in: albums).isEmpty)
        search.query = " "
        XCTAssertEqual(search.albums(in: albums), albums)
    }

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

    func testPlacesAreRenamedByTheirTown() async throws {
        let cover = #"{"id":"00000000-0000-4000-8000-000000000001","kind":"image","title":"IMG_1"}"#
        let place = #""latitude":36.1,"longitude":-115.2,"area":{"west":-116,"south":36,"east":-115,"north":37}"#
        let town = #"{"name":"Paradise","region":"Nevada","country":"United States","isRenamed":false}"#
        let (service, loader) = service([
            .json(
                """
                {"places":[
                  {"name":"Paradise",\(place),"count":4,"cover":\(cover),"town":\(town)},
                  {"name":"Nevada",\(place),"count":4,"cover":\(cover)}
                ]}
                """),
            .json("", statusCode: 204),
            .json("", statusCode: 204),
        ])
        let view = PhotoArea(west: -120, south: 30, east: -110, north: 40)

        let places = try await service.mapPlaces(PhotoFilters(), zoom: 9, in: view)
        XCTAssertEqual(places.map(\.town?.name), ["Paradise", nil], "Servers before renaming do not name the town")
        let found = try XCTUnwrap(places.first?.town)
        try await service.rename(found, to: "Las Vegas")
        try await service.rename(found, to: nil)

        XCTAssertEqual(loader.requests.last?.url?.path, "/api/places/name")
        let sent = try loader.requests.dropFirst().map {
            try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap($0.httpBody)) as? [String: String])
        }
        let names = ["town": "Paradise", "region": "Nevada", "country": "United States"]
        XCTAssertEqual(sent, [names.merging(["name": "Las Vegas"]) { $1 }, names])
    }

    func testMapThatCannotShowEverythingGoesToMostPhotos() throws {
        func place(_ latitude: Double, _ longitude: Double, _ count: Int) -> PhotoMapPlace {
            PhotoMapPlace(
                name: nil, latitude: latitude, longitude: longitude,
                area: PhotoArea(west: longitude, south: latitude, east: longitude, north: latitude), count: count,
                firstDay: nil, lastDay: nil, cover: EntityThumbnail(id: UUID(), kind: .image, title: ""))
        }
        let (tokyo, honolulu, denver) = (place(36, 140, 40), place(21, -158, 60), place(40, -105, 900))
        func longitudes(_ degrees: Double) throws -> [Double] {
            let size = MKMapSize(width: MKMapRect.world.width * degrees / 360, height: MKMapRect.world.height)
            let rect = try XCTUnwrap(MKMapRect(around: [tokyo, honolulu, denver], within: size))
            return [rect.minX, rect.maxX].map { ($0 / MKMapRect.world.width * 360 - 180).rounded() }
        }
        XCTAssertEqual(try longitudes(30), [-105, -105])
        XCTAssertEqual(try longitudes(60), [-158, -105])
        XCTAssertEqual(try longitudes(120), [-220, -105], "Tokyo is closer across the Pacific")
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
