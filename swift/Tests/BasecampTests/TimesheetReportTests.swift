import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// bc3's Reports::TimesheetsController reads start_date/end_date and
/// permit(bucket_ids: [], people_ids: []); it never read from, to or person_id.
final class TimesheetReportTests: XCTestCase {

    func testReportSendsTheNamesBC3Reads() async throws {
        let data = try JSONSerialization.data(withJSONObject: [] as [Any])
        let transport = MockTransport(statusCode: 200, data: data)
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.timesheets.report(
            options: ReportTimesheetOptions(
                startDate: "2024-01-01",
                endDate: "2024-01-31",
                peopleIds: [7, 8],
                bucketIds: [100, 101]
            )
        )

        let url = transport.lastRequest!.request.url!
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        XCTAssertEqual(components.path, "/999999999/reports/timesheet.json")
        let items = components.queryItems ?? []
        func values(_ name: String) -> [String] {
            items.filter { $0.name == name }.compactMap { $0.value }
        }
        XCTAssertEqual(values("start_date"), ["2024-01-01"])
        XCTAssertEqual(values("end_date"), ["2024-01-31"])
        XCTAssertEqual(values("people_ids[]"), ["7", "8"])
        XCTAssertEqual(values("bucket_ids[]"), ["100", "101"])
        for phantom in ["from", "to", "person_id", "people_ids", "bucket_ids"] {
            XCTAssertTrue(values(phantom).isEmpty, "query carries \(phantom), which bc3 does not read")
        }
    }

    func testReportStartDateWithoutEndDateIsABadRequest() async throws {
        let transport = MockTransport(statusCode: 400)
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.timesheets.report(options: ReportTimesheetOptions(startDate: "2024-01-01"))
            XCTFail("Expected a 400 error")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 400)
        }
        let url = try XCTUnwrap(transport.lastRequest?.request.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items, [URLQueryItem(name: "start_date", value: "2024-01-01")])
    }
}
