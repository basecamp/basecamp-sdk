import XCTest

@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampRecordingSummaries

/// Tests for the generated `PingsService`: list, get, create and
/// autocompletables, each with a happy path and a mapped-error path.
///
/// List, get and create bodies are the shared fixtures in
/// `spec/fixtures/pings/`, read relative to this source file so they cannot
/// drift from the copy the other SDKs and the conformance runners use; the
/// autocompletables body is inline, beside the assertions on each entry shape. Create's request body is asserted on the wire: a
/// ping is made by `user_ids`, and `new_group` is sent only when it is set.
final class PingsServiceTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // BasecampTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // swift
            .deletingLastPathComponent()  // <repo root>
        return try Data(
            contentsOf: repoRoot.appendingPathComponent("spec/fixtures/pings/\(name).json"))
    }

    private func sentJSON(_ transport: MockTransport) throws -> [String: Any] {
        let body = try XCTUnwrap(transport.lastRequest?.request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func path(_ transport: MockTransport) -> String {
        transport.lastRequest?.request.url?.path ?? ""
    }

    // MARK: - List

    func testListDecodesTheSharedFixture() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("list"))
        let account = makeTestAccountClient(transport: transport)

        let pings = try await account.pings.list()

        XCTAssertEqual(pings.count, 2)
        XCTAssertEqual(pings[0].id, 2085958600)
        XCTAssertEqual(pings[0].title, "Launch crew")
        XCTAssertTrue(pings[0].named)
        XCTAssertEqual(pings[0].people.count, 2)
        XCTAssertFalse(pings[1].named, "a direct ping is not a named group")
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(path(transport), "/999999999/circles.json")
    }

    func testListOfNothingIsEmpty() async throws {
        let transport = MockTransport(statusCode: 200, data: Data("[]".utf8))
        let account = makeTestAccountClient(transport: transport)

        let pings = try await account.pings.list()

        XCTAssertEqual(pings.count, 0)
    }

    func testListSurfacesForbiddenWhenPingsAreDisabled() async throws {
        let transport = MockTransport(
            statusCode: 403, data: Data(#"{"error":"Pings have been disabled"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.pings.list()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
            XCTAssertEqual(error.httpStatusCode, 403)
        }
    }

    // MARK: - Get

    func testGetDecodesTheSharedFixture() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("get"))
        let account = makeTestAccountClient(transport: transport)

        let ping = try await account.pings.get(pingId: 2085958600)

        XCTAssertEqual(ping.id, 2085958600)
        XCTAssertEqual(ping.title, "Launch crew")
        XCTAssertEqual(
            ping.roomUrl,
            "https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600.json")
        XCTAssertEqual(CampfireIndex.campfireId(fromRoomURL: ping.roomUrl), 1069479600)
        XCTAssertEqual(ping.editTitleUrl, "https://3.basecamp.com/195539477/buckets/2085958600/title/edit")
        XCTAssertEqual(ping.links.lines.hasSuffix("/chats/1069479600/lines.json"), true)
        XCTAssertEqual(ping.people.map(\.name), ["Annie Bryan", "Cheryl Walters"])
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(path(transport), "/999999999/circles/2085958600.json", "a Ping read carries .json, as bc3 documents it")
    }

    func testGetNotFound() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Record not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.pings.get(pingId: 1)
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
            XCTAssertEqual(error.httpStatusCode, 404)
        }
    }

    func testGetForbiddenWhenPingsAreDisabled() async throws {
        let transport = MockTransport(
            statusCode: 403, data: Data(#"{"error":"Pings have been disabled"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.pings.get(pingId: 1)
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
        }
    }

    // MARK: - Create

    func testCreateSendsUserIdsAndOmitsNewGroupWhenUnset() async throws {
        let transport = MockTransport(statusCode: 201, data: try fixture("get"))
        let account = makeTestAccountClient(transport: transport)

        let ping = try await account.pings.create(
            req: CreatePingRequest(userIds: [1049715915, 1049715916]))

        XCTAssertEqual(ping.id, 2085958600)
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "POST")
        XCTAssertEqual(path(transport), "/999999999/circles.json")
        let body = try sentJSON(transport)
        XCTAssertEqual(body["user_ids"] as? [Int], [1049715915, 1049715916])
        XCTAssertNil(body["new_group"], "new_group is sent only when it is set")
        XCTAssertEqual(Set(body.keys), ["user_ids"])
    }

    func testCreateSendsNewGroupWhenSet() async throws {
        let transport = MockTransport(statusCode: 201, data: try fixture("get"))
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.pings.create(
            req: CreatePingRequest(newGroup: true, userIds: [1049715915, 1049715916]))

        XCTAssertEqual(try sentJSON(transport)["new_group"] as? Bool, true)
    }

    func testCreateValidationError() async throws {
        let transport = MockTransport(
            statusCode: 422, data: Data(#"{"error":"Pick at least one person"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.pings.create(req: CreatePingRequest(userIds: []))
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .validation(let message, let status, _, _, _) = error else {
                return XCTFail("Expected .validation, got \(error)")
            }
            XCTAssertEqual(status, 422)
            XCTAssertEqual(message, "Pick at least one person")
        }
    }

    func testCreateForbiddenWhenPingsAreDisabled() async throws {
        let transport = MockTransport(
            statusCode: 403, data: Data(#"{"error":"Pings have been disabled"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.pings.create(req: CreatePingRequest(userIds: [1]))
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
        }
    }

    // MARK: - Autocompletables

    func testAutocompletablesDecodesEachValueShape() async throws {
        let body = """
            [
                {"type": "person", "value": 1049715914, "name": "Victor Cooper",
                 "avatar_url": "https://3.basecamp-static.com/195539477/people/BAh7/avatar", "rank": 1,
                 "employee": true, "company_id": null, "company_name": null,
                 "mentionable": {"sgid": "BAh7CEkiCGdpZAY6BkVU", "gid": "gid://bc3/Person/1049715914",
                                 "name": "Victor Cooper", "type": "person"}},
                {"type": "group", "value": "1049715914,1049715915", "name": "Design (2)",
                 "avatar_url": "https://3.basecamp-static.com/assets/icons/group.svg", "rank": 2},
                {"type": "circle", "value": "circle:2085958600", "name": "Launch crew (3)",
                 "avatar_url": "https://3.basecamp-static.com/assets/icons/ping.svg", "rank": 2,
                 "url": "/195539477/circles/2085958600"}
            ]
            """
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8))
        let account = makeTestAccountClient(transport: transport)

        let choices = try await account.pings.listPingAutocompletables(
            options: ListPingAutocompletablesPingOptions(includeCircleEntries: true))

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(path(transport), "/999999999/autocompletables/circles/people.json")
        let query = transport.lastRequest?.request.url
            .flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems
        XCTAssertEqual(query, [URLQueryItem(name: "include_circle_entries", value: "true")])
        XCTAssertEqual(choices.map(\.type), ["person", "group", "circle"])
        XCTAssertEqual(choices[0].value, .number(1049715914))
        XCTAssertEqual(choices[0].mentionable?.gid, "gid://bc3/Person/1049715914")
        XCTAssertNil(choices[0].companyId)
        XCTAssertEqual(choices[1].value, .string("1049715914,1049715915"))
        XCTAssertEqual(choices[2].value, .string("circle:2085958600"))
        XCTAssertEqual(choices[2].url, "/195539477/circles/2085958600")
    }

    func testAutocompletablesForbiddenWhenPingsAreDisabled() async throws {
        let transport = MockTransport(
            statusCode: 403, data: Data(#"{"error":"Pings have been disabled"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.pings.listPingAutocompletables()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
        }
    }

    // MARK: - Matching groups

    func testMatchingPingGroupsSendsEveryIdAndDecodesTheSharedFixture() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("matching_groups"))
        let account = makeTestAccountClient(transport: transport)

        let groups = try await account.pings.matchingPingGroups(personIds: [1049715915, 1049715916])

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(path(transport), "/999999999/my/sidebar/circles/group_matches.json")
        let query = transport.lastRequest?.request.url
            .flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems
        XCTAssertEqual(
            query,
            [
                URLQueryItem(name: "person_ids[]", value: "1049715915"),
                URLQueryItem(name: "person_ids[]", value: "1049715916"),
            ])
        XCTAssertTrue(groups.forkable)
        XCTAssertEqual(groups.matches.map(\.id), [2085958600, 2085958604])
        XCTAssertEqual(groups.matches.map(\.named), [true, false])
        XCTAssertEqual(groups.matches[0].people.map(\.name), ["Annie Bryan", "Cheryl Walters"])
        XCTAssertNotNil(groups.matches[0].imageUrl)
        XCTAssertNil(groups.matches[1].imageUrl)
    }

    func testMatchingPingGroupsForbiddenWhenTheCallerCannotPing() async throws {
        let transport = MockTransport(statusCode: 403, data: Data())
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.pings.matchingPingGroups(personIds: [1049715915])
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
        }
    }
}
