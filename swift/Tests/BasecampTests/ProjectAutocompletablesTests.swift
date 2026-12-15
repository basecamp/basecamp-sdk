import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// The project people-picker (BC3 #15048): `PingAutocompletable` entries,
/// person and group only, decoded from `spec/fixtures/people/autocompletables.json`.
/// BC3 reads each flag only as the string "true".
final class ProjectAutocompletablesTests: XCTestCase {
    private func fixture() throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // BasecampTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // swift
            .deletingLastPathComponent()  // <repo root>
        return try Data(
            contentsOf: repoRoot.appendingPathComponent("spec/fixtures/people/autocompletables.json"))
    }

    func testSendsItsFlagsAndReadsPeopleAndGroups() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture())
        let account = makeTestAccountClient(transport: transport)

        let choices = try await account.people.listProjectAutocompletables(
            projectId: 2085958499,
            options: ListProjectAutocompletablesPeopleOptions(
                peopleScope: "team_users", includeGroups: true, excludeAgents: true, mentionable: true))

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(
            transport.lastRequest?.request.url?.path,
            "/999999999/autocompletables/buckets/2085958499/people.json")
        let query = transport.lastRequest?.request.url
            .flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []
        XCTAssertEqual(
            Dictionary(uniqueKeysWithValues: query.map { ($0.name, $0.value ?? "") }),
            ["people_scope": "team_users", "include_groups": "true", "exclude_agents": "true", "mentionable": "true"])
        XCTAssertEqual(choices.map(\.type), ["person", "person", "group"])
        XCTAssertEqual(choices[1].value, .number(1049715938))
        XCTAssertEqual(choices[1].mentionable?.gid, "gid://bc3/Person/1049715938")
        XCTAssertEqual(choices[1].outOfOffice?.backOnDate, "Dec 21")
        XCTAssertEqual(choices[2].value, .string("1049715913,1049715938"))
        XCTAssertNil(choices[2].rank)
    }

    func testNotFoundWithoutAccessToTheProject() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.people.listProjectAutocompletables(projectId: 1)
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
        }
    }
}
