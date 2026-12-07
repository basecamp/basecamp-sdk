import Foundation
import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// Schedule entry bounds: a date for an all-day entry, an instant otherwise
/// (SPEC.md §10). The wire string is kept and written back as read, because a
/// composite sends it to BC3 again and BC3 reads a timestamp in the account's
/// time zone.
final class FlexibleTimeTests: XCTestCase {
    private struct Holder: Codable { let at: FlexibleTime }

    private func decode(_ text: String) throws -> FlexibleTime {
        try JSONDecoder().decode(Holder.self, from: Data(#"{"at":"\#(text)"}"#.utf8)).at
    }

    private func encode(_ value: FlexibleTime) throws -> String {
        String(decoding: try JSONEncoder().encode(Holder(at: value)), as: UTF8.self)
    }

    func testDateDecodesAsACalendarDayAndReencodesExactly() throws {
        let bound = try decode("2026-06-08")
        XCTAssertEqual(bound.value, .date(CalendarDate(year: 2026, month: 6, day: 8)!))
        XCTAssertNil(bound.instant)
        XCTAssertEqual(try encode(bound), #"{"at":"2026-06-08"}"#)
    }

    func testDateTimeDecodesAsAnInstantAndReencodesItsOwnSpelling() throws {
        for text in ["2026-06-05T06:00:00Z", "2026-06-05T06:00:00.000Z", "2026-06-05T08:00:00+02:00"] {
            let bound = try decode(text)
            XCTAssertEqual(bound.instant, Date(timeIntervalSince1970: 1_780_639_200), text)
            XCTAssertNil(bound.date, text)
            XCTAssertEqual(try encode(bound), #"{"at":"\#(text)"}"#, "re-spelled \(text)")
        }
    }

    func testNeitherFormIsADecodeError() {
        for text in ["", "next tuesday", "2026-02-30", "2026-06-05 06:00", "2026-06-05T06:00:00"] {
            XCTAssertThrowsError(try decode(text), "accepted \(text)")
            XCTAssertNil(FlexibleTime(text), "accepted \(text)")
        }
    }

    func testEqualityIsValueAndSpelling() throws {
        XCTAssertEqual(try decode("2026-06-08"), FlexibleTime(CalendarDate(year: 2026, month: 6, day: 8)!))
        // The same instant, spelled two ways, is two wire values: a composite
        // would send each back as it read it.
        XCTAssertNotEqual(try decode("2026-06-05T06:00:00Z"), try decode("2026-06-05T08:00:00+02:00"))
    }

    func testASubMillisecondInstantHoldsTheInstantItIsSpelledAs() throws {
        let bound = try XCTUnwrap(FlexibleTime(Date(timeIntervalSince1970: 1_780_639_200.9996)))
        let readBack = try decode(bound.wireValue)
        XCTAssertEqual(bound.instant, readBack.instant, bound.wireValue)
        XCTAssertEqual(bound, readBack)    }

    func testAnAllDayDayStartsAtMidnightInTheGivenZone() throws {
        let chicago = TimeZone(identifier: "America/Chicago")!
        let day = try decode("2026-06-08")
        // CDT is UTC-5 in June.
        XCTAssertEqual(day.instant(in: chicago), Date(timeIntervalSince1970: 1_780_894_800))
        let timed = try decode("2026-06-05T06:00:00Z")
        XCTAssertEqual(timed.instant(in: chicago), Date(timeIntervalSince1970: 1_780_639_200))
    }
}
