import XCTest

@testable import BasecampGenerator

/// The generator half of SPEC §24: link values per kind, typed accessors on
/// models, and a ByLink sibling for every x-basecamp-link-action operation,
/// with every shape the emitters cannot render refused by name.
final class LinkGeneratorTests: XCTestCase {
    private func op(
        _ operationId: String, method: String, http: String = "POST", path: String = "/{accountId}/things/{thingId}.json",
        action: LinkAction? = LinkAction(kind: "Thing", pathSuffix: "things/*"),
        query: [QueryParam] = [], body: String? = nil, bodyType: BodyContentType? = nil,
        response: String? = nil, returnsVoid: Bool = true, paginated: Bool = false
    ) -> ParsedOperation {
        ParsedOperation(
            operationId: operationId, methodName: method, httpMethod: http,
            path: path, description: "", tag: "Things",
            pathParams: [PathParam(name: "thingId", swiftType: "Int", description: nil)],
            queryParams: query, bodySchemaRef: body,
            bodyProperties: body == nil ? [] : [BodyProperty(name: "at", swiftType: "String", required: false, description: nil, isRef: false)],
            bodyRequired: false, bodyContentType: bodyType ?? (body == nil ? nil : .json),
            responseSchemaRef: response, returnsArray: false, returnsVoid: returnsVoid,
            isMutation: http != "GET", resourceType: "thing", hasPagination: paginated,
            paginationKey: nil, isInternal: false, linkAction: action)
    }

    private let schemas: [String: Any] = [
        "Thing": [
            "type": "object",
            "required": ["id", "thing_url"],
            "properties": [
                "id": ["type": "integer"],
                "thing_url": ["type": "string", "x-basecamp-link": ["kind": "Thing"]],
                "other_url": ["type": "string", "x-basecamp-link": ["kind": "Other"]],
            ],
        ],
        "PokeThingRequestContent": ["type": "object", "properties": ["at": ["type": "string"]]],
    ]

    private func statusParam(required: Bool) -> QueryParam {
        QueryParam(name: "status", wireName: "status", swiftType: "String", required: required,
                   description: nil, deprecated: false, deprecationReason: nil)
    }

    private func service(_ ops: [ParsedOperation]) -> ServiceDefinition {
        ServiceDefinition(name: "Things", operations: ops)
    }

    private var otherAction: ParsedOperation {
        op("PokeOther", method: "pokeOther", action: LinkAction(kind: "Other", pathSuffix: "others/*"))
    }

    /// The sibling is part of the service protocol (SPEC §18 "Service Test
    /// Doubles"), so a test double can answer a call by link: a requirement
    /// with the link unlabelled as on the class, a `BasecampFake` body naming
    /// that selector, and a convenience that leaves `requestOptions` out.
    func testTheSiblingIsAProtocolRequirementAFakeCanAnswer() {
        let poke = op("PokeThing", method: "poke", body: "PokeThingRequestContent")
        let get = op("GetThing", method: "get", http: "GET", response: "Thing", returnsVoid: false)
        let code = emitService(service([poke, get]), schemas: schemas)
        let proto = code.components(separatedBy: "public protocol ThingsServiceProtocol: Sendable {")[1]
            .components(separatedBy: "\n}\n")[0]
        let requirements = proto.split(separator: "\n").map(String.init)
        XCTAssertTrue(requirements.contains(
            "    func pokeByLink(_ link: ThingLink, req: PokeThingRequest, requestOptions: RequestOptions) async throws"), proto)
        XCTAssertTrue(requirements.contains(
            "    func getByLink(_ link: ThingLink, requestOptions: RequestOptions) async throws -> Thing"), proto)

        let fakes = code.components(separatedBy: "extension ThingsServiceProtocol where Self: BasecampFake {")[1]
            .components(separatedBy: "\n}\n")[0]
        XCTAssertTrue(fakes.contains("""
                @_alwaysEmitIntoClient public func getByLink(_ link: ThingLink, requestOptions: RequestOptions) async throws -> Thing {
                    throw NotFakedError(service: "ThingsService", method: "getByLink", requirement: "getByLink(_:requestOptions:)")
            """), fakes)

        let conveniences = code.components(separatedBy: "extension ThingsServiceProtocol {")[1]
            .components(separatedBy: "\n}\n")[0]
        XCTAssertTrue(conveniences.contains("""
                @_alwaysEmitIntoClient public func getByLink(_ link: ThingLink) async throws -> Thing {
                    return try await getByLink(link, requestOptions: .init())
            """), conveniences)
        XCTAssertTrue(conveniences.contains("""
                @_alwaysEmitIntoClient public func pokeByLink(_ link: ThingLink, req: PokeThingRequest) async throws {
                    try await pokeByLink(link, req: req, requestOptions: .init())
            """), conveniences)

        // The class witnesses the requirement with the same signature, defaults aside.
        XCTAssertTrue(code.contains(
            "    public func getByLink(_ link: ThingLink, requestOptions: RequestOptions = .init()) async throws -> Thing {"), code)
    }

    func testAnActionGetsASiblingThatValidatesFirstAndSendsTheLink() {
        let poke = op("PokeThing", method: "poke", body: "PokeThingRequestContent")
        let get = op("GetThing", method: "get", http: "GET", response: "Thing", returnsVoid: false)
        let svc = service([poke, get, otherAction])
        XCTAssertEqual(linkProblems(operations: svc.operations, services: [svc], schemas: schemas), [])

        let code = emitService(svc, schemas: schemas)
        XCTAssertTrue(code.contains(
            "public func pokeByLink(_ link: ThingLink, req: PokeThingRequest, requestOptions: RequestOptions = .init()) async throws {"), code)
        XCTAssertTrue(code.contains(
            "public func getByLink(_ link: ThingLink, requestOptions: RequestOptions = .init()) async throws -> Thing {"), code)
        // The class's method, past the protocol's conveniences and fake bodies.
        let classCode = code.components(separatedBy: "public final class ThingsService")[1]
        let sibling = classCode.components(separatedBy: "public func getByLink")[1]
            .components(separatedBy: "\n    }\n")[0]
        let lines = sibling.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        XCTAssertEqual(lines[1], "let url = try linkTarget(link)", sibling)
        XCTAssertEqual(lines[2], "return try await request(", sibling)
        XCTAssertTrue(sibling.contains("operation: \"GetThing\""), sibling)
        XCTAssertTrue(sibling.contains("method: \"GET\""), sibling)
        XCTAssertTrue(sibling.contains("path: url,"), sibling)
        XCTAssertTrue(sibling.contains("Metadata.retryConfig(for: \"GetThing\"),"), sibling)
        // The caller's per-call options reach the same primitive the id-addressed
        // method calls, and through it the request executor (SPEC §13).
        XCTAssertEqual(lines.dropLast().last, "requestOptions: requestOptions", sibling)
        let poker = classCode.components(separatedBy: "public func pokeByLink")[1]
            .components(separatedBy: "\n    }\n")[0]
        XCTAssertTrue(poker.contains("requestOptions: requestOptions"), poker)
        XCTAssertTrue(code.contains("body: req,"), code)
        // The id-addressed methods are untouched.
        XCTAssertTrue(code.contains("public func poke(thingId: Int, req: PokeThingRequest, requestOptions: RequestOptions = .init()) async throws {"), code)
    }

    func testAnOperationWithoutAnActionGetsNoSibling() {
        let svc = service([op("GetThing", method: "get", action: nil)])
        XCTAssertFalse(emitService(svc, schemas: schemas).contains("ByLink"))
    }

    func testASiblingCollidingWithAMethodIsRefused() {
        let svc = service([
            op("PokeThing", method: "poke"),
            op("PokeThingByLinkAlready", method: "pokeByLink", action: nil),
            otherAction,
        ])
        let problems = linkProblems(operations: svc.operations, services: [svc], schemas: schemas)
        XCTAssertEqual(problems.count, 1, "\(problems)")
        XCTAssertTrue(problems[0].contains("ThingsService.pokeByLink"), problems[0])
        XCTAssertTrue(problems[0].contains("PokeThingByLinkAlready"), problems[0])
    }

    func testTwoSiblingsCollidingWithEachOtherAreRefused() {
        let svc = service([
            op("PokeThing", method: "poke"),
            op("PokeThingAgain", method: "poke", http: "DELETE"),
            otherAction,
        ])
        let problems = linkProblems(operations: svc.operations, services: [svc], schemas: schemas)
        XCTAssertTrue(problems.contains { $0.contains("pokeByLink") }, "\(problems)")
    }

    func testShapesASiblingCannotSendAreRefused() {
        let svc = service([
            op("Queried", method: "queried", query: [statusParam(required: true)]),
            op("Uploaded", method: "uploaded", bodyType: .octetStream),
            op("Walked", method: "walked", http: "GET", paginated: true),
            otherAction,
        ])
        let problems = linkProblems(operations: svc.operations, services: [svc], schemas: schemas)
        XCTAssertTrue(problems.contains { $0.hasPrefix("Queried:") && $0.contains("query") }, "\(problems)")
        XCTAssertTrue(problems.contains { $0.hasPrefix("Uploaded:") }, "\(problems)")
        XCTAssertTrue(problems.contains { $0.hasPrefix("Walked:") }, "\(problems)")
    }

    func testAnOptionalQueryIsLeftOutOfTheSibling() throws {
        let get = op(
            "GetThing", method: "get", http: "GET", query: [statusParam(required: false)],
            response: "Thing", returnsVoid: false)
        let svc = service([get, otherAction])
        let problems = linkProblems(operations: svc.operations, services: [svc], schemas: schemas)
        XCTAssertFalse(problems.contains { $0.hasPrefix("GetThing:") }, "\(problems)")

        let code = emitService(svc, schemas: schemas)
        let start = try XCTUnwrap(code.range(of: "public func getByLink("), code).upperBound
        let end = try XCTUnwrap(code.range(of: "\n    }", range: start..<code.endIndex), code).lowerBound
        XCTAssertFalse(code[start..<end].contains("status"), code)
    }

    func testAKindNeedsExactlyOnePathSuffix() {
        let split = service([
            op("PokeThing", method: "poke"),
            op("UnpokeThing", method: "unpoke", http: "DELETE", action: LinkAction(kind: "Thing", pathSuffix: "thingies/*")),
            otherAction,
        ])
        XCTAssertTrue(linkProblems(operations: split.operations, services: [split], schemas: schemas)
            .contains { $0.contains("Thing") && $0.contains("more than one pathSuffix") })

        // "Other" is carried by Thing.other_url but nothing acts on it.
        let orphan = service([op("PokeThing", method: "poke")])
        XCTAssertTrue(linkProblems(operations: orphan.operations, services: [orphan], schemas: schemas)
            .contains { $0.contains("Other") && $0.contains("no operation acts on it") })
    }

    func testMalformedOrNonStringMembersAndShadowingAccessorsAreRefused() {
        let bad: [String: Any] = [
            "Weird": [
                "type": "object",
                "properties": [
                    "count_url": ["type": "integer", "x-basecamp-link": ["kind": "Thing"]],
                    "broken_url": ["type": "string", "x-basecamp-link": "Thing"],
                    "thing_url": ["type": "string", "x-basecamp-link": ["kind": "Thing"]],
                    "thing_link": ["type": "string"],
                ],
            ],
        ]
        let svc = service([op("PokeThing", method: "poke")])
        let problems = linkProblems(operations: svc.operations, services: [svc], schemas: bad)
        XCTAssertTrue(problems.contains { $0.hasPrefix("Weird.count_url") && $0.contains("plain string") }, "\(problems)")
        XCTAssertTrue(problems.contains { $0.hasPrefix("Weird.broken_url") && $0.contains("malformed") }, "\(problems)")
        XCTAssertTrue(problems.contains { $0.contains("thingLink collides") }, "\(problems)")
    }

    func testAMalformedActionIsNotReadAsAbsent() {
        XCTAssertNil(parseLinkAction([:], operationId: "X"))
        XCTAssertNil(parseLinkAction(["x-basecamp-link-action": NSNull()], operationId: "X"))
        XCTAssertEqual(
            parseLinkAction(["x-basecamp-link-action": ["kind": "Star", "pathSuffix": "stars"]], operationId: "X"),
            LinkAction(kind: "Star", pathSuffix: "stars"))
    }

    func testModelsGetTypedAccessorsWithTheMembersOptionality() {
        let lines = linkAccessorLines(schemaName: "Thing", typeName: "Thing", schemas: schemas).joined(separator: "\n")
        XCTAssertTrue(lines.contains("extension Thing {"), lines)
        XCTAssertTrue(lines.contains("public var thingLink: ThingLink { ThingLink(thingUrl) }"), lines)
        XCTAssertTrue(lines.contains("public var otherLink: OtherLink? { otherUrl.map(OtherLink.init) }"), lines)
        XCTAssertTrue(emitEntityModel(schemaName: "Thing", schemas: schemas).contains("public var thingLink"))
    }

    func testTheLinksFileHasOneValueTypePerKind() {
        let ops = [op("PokeThing", method: "poke"), otherAction]
        let code = emitLinksFile(operations: ops, schemas: schemas)
        XCTAssertTrue(code.contains("public struct ThingLink: BasecampLink {"), code)
        XCTAssertTrue(code.contains("public struct OtherLink: BasecampLink {"), code)
        XCTAssertTrue(code.contains("public static let pathSuffix = \"things/*\""), code)
        XCTAssertTrue(code.contains("public init(_ url: String) {"), code)
        XCTAssertFalse(code.contains("ExpressibleByStringLiteral"), code)
    }

    func testTheCommittedSpecGeneratesEverySibling() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("openapi.json"))
        let spec = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let verbs = loadGeneratedVerbs(path: root.appendingPathComponent("spec/generated-verbs.json").path)
        let (operations, specSchemas) = parseAllOperations(spec: spec, emittableVerbs: verbs)
        let services = groupOperations(operations, schemas: specSchemas)

        XCTAssertEqual(linkProblems(operations: operations, services: Array(services.values), schemas: specSchemas), [])

        // Counted from the raw spec, independently of the parser.
        var expected: [String: String] = [:]
        for (_, item) in try XCTUnwrap(spec["paths"] as? [String: Any]) {
            for (_, value) in try XCTUnwrap(item as? [String: Any]) {
                guard let operation = value as? [String: Any],
                      let action = operation["x-basecamp-link-action"] as? [String: Any] else { continue }
                expected[try XCTUnwrap(operation["operationId"] as? String)] = try XCTUnwrap(action["kind"] as? String)
            }
        }
        XCTAssertFalse(expected.isEmpty)
        let parsed = Dictionary(uniqueKeysWithValues: operations.compactMap { op in
            op.linkAction.map { (op.operationId, $0.kind) }
        })
        XCTAssertEqual(parsed, expected)

        // Every service with an action emits its sibling, typed by the kind.
        var emitted = 0
        for service in services.values {
            let code = emitService(service, schemas: specSchemas)
            for op in service.operations {
                guard let action = op.linkAction else { continue }
                XCTAssertTrue(
                    code.contains("public func \(op.methodName)ByLink(_ link: \(action.kind)Link"),
                    "\(service.className) lacks \(op.methodName)ByLink")
                emitted += 1
            }
        }
        XCTAssertEqual(emitted, expected.count)

        let kinds = Set(expected.values)
        let linksFile = emitLinksFile(operations: operations, schemas: specSchemas)
        for kind in kinds {
            XCTAssertTrue(linksFile.contains("public struct \(kind)Link: BasecampLink {"), kind)
        }
        XCTAssertEqual(Set(linkKinds(operations: operations, schemas: specSchemas)), kinds)
    }
}
