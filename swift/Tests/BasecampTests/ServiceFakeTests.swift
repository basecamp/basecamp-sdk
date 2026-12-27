import XCTest
@testable import Basecamp

/// App code under test: depends on the protocol, never on the class.
private func projectName(_ projects: any ProjectsServiceProtocol, projectId: Int) async throws -> String {
    try await projects.get(projectId: projectId).name
}

/// A recording fake: an actor, since the protocols refine Sendable.
private actor RecordingProjects: ProjectsServiceProtocol, BasecampFake {
    private(set) var listed: [Int?] = []
    func list(options: ListProjectOptions?, requestOptions _: RequestOptions) async throws -> ListResult<Project> {
        listed.append(options?.maxItems)
        return ListResult([], meta: ListMeta())
    }
    private(set) var starred: [String] = []
    func starBucketByLink(_ link: StarLink, requestOptions _: RequestOptions) async throws {
        starred.append(link.url)
    }
    private(set) var paged: [String?] = []
    func listPage(options: ListPageProjectOptions?, continuation: String?, requestOptions _: RequestOptions) async throws -> Page<Project> {
        paged.append(continuation)
        return Page([], next: "https://3.basecampapi.com/999999999/projects.json?page=2", totalCount: nil)
    }
}

/// The fake an app test writes: the one method its test reaches.
private struct FakeProjects: ProjectsServiceProtocol, BasecampFake {
    let project: Project
    func get(projectId: Int, requestOptions _: RequestOptions) async throws -> Project { project }
}

private let projectJSON = Data(#"{"id": 100, "status": "active", "name": "Test Project", "created_at": "2024-01-01T00:00:00Z", "updated_at": "2024-01-01T00:00:00Z", "url": "https://3.basecampapi.com/999999999/projects/100.json", "app_url": "https://3.basecamp.com/999999999/projects/100", "people": {"team": {"count": 0, "sample": []}}}"#.utf8)

final class ServiceFakeTests: XCTestCase {
    private func project() throws -> Project {
        try BaseService.decoder.decode(Project.self, from: projectJSON)
    }

    func testFakeAnswersTheMethodItImplements() async throws {
        let fake = FakeProjects(project: try project())
        let name = try await projectName(fake, projectId: 100)
        XCTAssertEqual(name, "Test Project")
    }

    func testFakeThrowsNotFakedForEveryOtherMethod() async throws {
        let fake: any ProjectsServiceProtocol = FakeProjects(project: try project())
        do {
            // The defaulted-argument convenience, as a caller writes it on the class.
            _ = try await fake.list()
            XCTFail("an unfaked method must throw")
        } catch let error as NotFakedError {
            XCTAssertEqual(error, NotFakedError(
                service: "ProjectsService", method: "list", requirement: "list(options:requestOptions:)"))
            XCTAssertTrue(
                error.description.hasPrefix("ProjectsServiceProtocol.list(options:requestOptions:) isn't faked."),
                error.description)
            XCTAssertEqual(error.localizedDescription, error.description)
        }
    }

    /// Both call forms on the protocol type reach the fake's one requirement:
    /// the convenience with nil, the full form with what it was given.
    func testConvenienceAndFullFormReachTheSameRequirement() async throws {
        let fake = RecordingProjects()
        let projects: any ProjectsServiceProtocol = fake
        _ = try await projects.list()
        _ = try await projects.list(options: ListProjectOptions(maxItems: 2))
        let listed = await fake.listed
        XCTAssertEqual(listed, [nil, 2])
    }

    /// A page sibling is a requirement too: a fake answers a page read, and a
    /// caller walks it by hand through the conveniences on the protocol type.
    func testAFakeAnswersAPageReadThroughTheConveniences() async throws {
        let fake = RecordingProjects()
        let projects: any ProjectsServiceProtocol = fake
        let first = try await projects.listPage()
        _ = try await projects.listPage(continuation: first.next)
        _ = try await projects.listPage(options: nil)
        let paged = await fake.paged
        XCTAssertEqual(paged, [nil, "https://3.basecampapi.com/999999999/projects.json?page=2", nil])
    }

    func testAnUnfakedPageReadThrowsNotFaked() async throws {
        let fake: any ProjectsServiceProtocol = FakeProjects(project: try project())
        do {
            _ = try await fake.listPage(continuation: nil)
            XCTFail("an unfaked page read must throw")
        } catch let error as NotFakedError {
            XCTAssertEqual(error, NotFakedError(
                service: "ProjectsService", method: "listPage",
                requirement: "listPage(options:continuation:requestOptions:)"))
        }
    }

    /// The real service behind the protocol type goes to the wire: none of the
    /// `BasecampFake` bodies reach a class that does not opt in.
    /// A fake written against the convenience's shape compiles (it only
    /// shadows the convenience), so the error a caller of the protocol type
    /// gets names the requirement and the parameter the fake is missing.
    func testAFakeMissingRequestOptionsIsToldWhichRequirementToImplement() async throws {
        struct StaleFake: ProjectsServiceProtocol, BasecampFake {
            let project: Project
            func get(projectId: Int) async throws -> Project { project }
        }
        let projects: any ProjectsServiceProtocol = StaleFake(project: try project())
        do {
            _ = try await projects.get(projectId: 100)
            XCTFail("expected NotFakedError")
        } catch let error as NotFakedError {
            XCTAssertEqual(error.requirement, "get(projectId:requestOptions:)")
            XCTAssertEqual(
                error.description,
                "ProjectsServiceProtocol.get(projectId:requestOptions:) isn't faked. "
                    + "If you implemented get(projectId:), add requestOptions _: RequestOptions")
        }
    }

    func testRealServiceThroughTheProtocolMakesTheRequest() async throws {
        let transport = MockTransport(data: projectJSON)
        let account = makeTestAccountClient(transport: transport)
        let projects: any ProjectsServiceProtocol = account.projects

        let name = try await projectName(projects, projectId: 100)

        XCTAssertEqual(name, "Test Project")
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(transport.lastRequest?.request.url?.path, "/999999999/projects/100.json")
    }

    /// A link sibling (SPEC §24) is a requirement too, so app code holding the
    /// protocol type can act on a server-provided link and a fake can answer it.
    func testAFakeAnswersACallByLink() async throws {
        let fake = RecordingProjects()
        let projects: any ProjectsServiceProtocol = fake
        let link = StarLink("https://3.basecampapi.com/999999999/buckets/100/stars.json")
        try await projects.starBucketByLink(link)
        try await projects.starBucketByLink(link, requestOptions: .init())
        let starred = await fake.starred
        XCTAssertEqual(starred, [link.url, link.url])
    }

    func testAnUnfakedCallByLinkThrowsNotFaked() async throws {
        let projects: any ProjectsServiceProtocol = FakeProjects(project: try project())
        do {
            try await projects.unstarBucketByLink(StarLink("https://3.basecampapi.com/999999999/buckets/100/stars.json"))
            XCTFail("expected NotFakedError")
        } catch let error as NotFakedError {
            XCTAssertEqual(error, NotFakedError(
                service: "ProjectsService", method: "unstarBucketByLink", requirement: "unstarBucketByLink(_:requestOptions:)"))
        }
    }

    /// The other direction from the conformance: every public method on a
    /// generated service class is a protocol requirement with the same
    /// signature, defaults aside, so a caller holding the protocol type
    /// reaches all of it and a `BasecampFake` can answer all of it. A sibling
    /// the class gains (a page or link sibling, an upload overload) that the
    /// protocol emitter does not learn about fails here by name; whole
    /// signatures, not names, so one overload of a pair cannot cover the other.
    /// A generated `prepare<Method>` sibling (SPEC §13 "Prepared Requests") is
    /// deliberately not a requirement: it sends nothing, so there is no wire
    /// call to fake, and only the SDK builds the `PreparedRequest` it returns
    /// (SPEC §24).
    private func isPreparedSibling(_ line: Substring) -> Bool {
        line.range(of: #"^    public func prepare[A-Z]"#, options: .regularExpression) != nil
    }

    func testEveryPublicServiceMethodIsAProtocolRequirement() throws {
        let dir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Basecamp/Generated/Services")
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix("Service.swift") }
        XCTAssertGreaterThan(files.count, 50)
        var checked = 0
        var byLink = 0
        for file in files {
            let name = String(file.dropLast(".swift".count))
            let source = try String(contentsOf: dir.appendingPathComponent(file), encoding: .utf8)
            let protoParts = source.components(separatedBy: "public protocol \(name)Protocol: Sendable {\n")
            let classParts = source.components(separatedBy: "public final class \(name): BaseService, @unchecked Sendable {\n")
            guard protoParts.count == 2, classParts.count == 2 else {
                XCTFail("\(file): no single protocol and class to compare")
                continue
            }
            let requirements = Set(protoParts[1].components(separatedBy: "\n}\n")[0]
                .split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) })
            for line in classParts[1].components(separatedBy: "\n}\n")[0].split(separator: "\n")
            where line.hasPrefix("    public func ") && !isPreparedSibling(line) {
                guard line.hasSuffix(" {") else {
                    XCTFail("\(file): a method declaration outside the generated one-line shape: \(line)")
                    continue
                }
                let signature = String(line.dropFirst("    public ".count).dropLast(" {".count))
                    .replacingOccurrences(of: " = nil", with: "")
                    .replacingOccurrences(of: " = .init()", with: "")
                XCTAssertFalse(signature.contains(" = "), "\(file): a default this test cannot strip: \(line)")
                XCTAssertTrue(requirements.contains(signature), "\(file): \(signature) is not a requirement of \(name)Protocol")
                checked += 1
                if signature.contains("ByLink(") { byLink += 1 }
            }
        }
        // 303 operations, their page siblings and upload overloads, and the link siblings.
        XCTAssertGreaterThanOrEqual(checked, 366)
        XCTAssertGreaterThan(byLink, 0)
    }

    /// The conformance is what the protocol is for, and it is emitted per
    /// service file; a generator that stopped emitting it for one service
    /// would compile clean, so hold the roster here.
    func testEveryGeneratedServiceConformsToItsProtocol() throws {
        let dir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Basecamp/Generated/Services")
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix("Service.swift") }
        XCTAssertGreaterThan(files.count, 50)
        for file in files {
            let name = String(file.dropLast(".swift".count))
            let source = try String(contentsOf: dir.appendingPathComponent(file), encoding: .utf8)
            XCTAssertTrue(source.contains("public protocol \(name)Protocol: Sendable {"), file)
            XCTAssertTrue(source.contains("extension \(name)Protocol where Self: BasecampFake {"), file)
            XCTAssertTrue(source.contains("extension \(name): \(name)Protocol {}"), file)
        }
    }
}
