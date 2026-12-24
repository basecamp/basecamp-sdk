import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// A project's color, people and all_access, read from home, the project list
/// and a single project through the shared `spec/fixtures/projects` files.
final class ProjectFieldsTests: XCTestCase {

    private func fixture(_ name: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try Data(contentsOf: repoRoot.appendingPathComponent("spec/fixtures/projects/\(name)"))
    }

    private func account(serving data: Data) -> AccountClient {
        makeTestAccountClient(transport: MockTransport(statusCode: 200, data: data))
    }

    private func check(_ projects: [Project]) throws {
        XCTAssertEqual(projects.count, 2)
        try checkColored(projects[0])
        XCTAssertNil(projects[1].color)
        XCTAssertEqual(projects[1].allAccess, true)
        XCTAssertEqual(projects[1].people.team.count, 1)
    }

    private func checkColored(_ project: Project) throws {
        XCTAssertEqual(project.color, "blue")
        XCTAssertEqual(project.allAccess, false)
        let team = project.people.team
        XCTAssertEqual(team.count, 3)
        XCTAssertEqual(team.sample.map(\.name), ["Annie Bryan", "Cheryl Walters", "Jared Davis"])
        XCTAssertEqual(team.sample[0].id, 1_049_715_938)
        XCTAssertEqual(
            team.sample[0].avatarUrl,
            "https://3.basecampapi.com/195539477/people/BAhpBOJkkT4=--732a71fbd28ec10d9bf4466abd3588a8bea40bdb/avatar")
    }

    func testHome() async throws {
        let list = String(decoding: try fixture("list.json"), as: UTF8.self)
        let body = Data(#"{"projects": \#(list), "stacks": [], "ordered_root_bucket_ids": []}"#.utf8)
        try check(await account(serving: body).projects.home().projects)
    }

    func testList() async throws {
        try check(Array(await account(serving: fixture("list.json")).projects.list()))
    }

    func testGet() async throws {
        try checkColored(await account(serving: fixture("get.json")).projects.get(projectId: 2_085_958_499))
    }

    func testNilWhenNotSent() async throws {
        let body = Data(
            #"""
            {"id": 1, "status": "active", "created_at": "2022-10-28T08:23:58.169Z",
             "updated_at": "2022-10-28T08:23:58.169Z", "name": "Old",
             "url": "https://example.com/1.json", "app_url": "https://example.com/1",
             "people": {"team": {"count": 0, "sample": []}}}
            """#.utf8)
        let project = try await account(serving: body).projects.get(projectId: 1)
        XCTAssertNil(project.color)
        XCTAssertNil(project.allAccess)
    }
}
