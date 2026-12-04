import XCTest

@testable import BasecampGenerator

/// The generator half of SPEC section 8, "Single-Page Reads": every walked
/// link-paginated operation gets a `Page` sibling, and a sibling whose name
/// would collide with an existing method or type is refused by name.
final class PageSiblingGeneratorTests: XCTestCase {
    private func op(
        _ operationId: String, method: String, paginated: Bool = false,
        returnsArray: Bool = false, key: String? = nil, response: String? = nil,
        query: [QueryParam] = []
    ) -> ParsedOperation {
        ParsedOperation(
            operationId: operationId, methodName: method, httpMethod: "GET",
            path: "/things.json", description: "", tag: "Things", pathParams: [],
            queryParams: query, bodySchemaRef: nil, bodyProperties: [], bodyRequired: false,
            bodyContentType: nil, responseSchemaRef: response, returnsArray: returnsArray,
            returnsVoid: false, isMutation: false, resourceType: "thing",
            hasPagination: paginated, paginationKey: key)
    }

    private let schemas: [String: Any] = [
        "Thing": ["type": "object", "properties": ["id": ["type": "integer"]]],
        "ListThingsResponseContent": [
            "type": "array", "items": ["$ref": "#/components/schemas/Thing"],
        ],
    ]

    private var statusParam: QueryParam {
        QueryParam(
            name: "status", wireName: "status", swiftType: "String", required: false,
            description: nil, deprecated: false, deprecationReason: nil)
    }

    private func listThings(query: [QueryParam] = []) -> ParsedOperation {
        op("ListThings", method: "list", paginated: true, returnsArray: true,
           response: "ListThingsResponseContent", query: query)
    }

    func testALinkPaginatedOperationGetsAPageSibling() {
        let service = ServiceDefinition(name: "Things", operations: [listThings(query: [statusParam])])
        XCTAssertEqual(pageSiblingProblems([service], schemas: schemas), [])

        let code = emitService(service, schemas: schemas)
        XCTAssertTrue(code.contains(
            "public func list(options: ListThingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Thing> {"), code)
        XCTAssertTrue(code.contains(
            "public func listPage(options: ListPageThingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Thing> {"),
            code)
        XCTAssertTrue(code.contains("return try await requestPage("), code)
        // Threaded to the page read as the walk threads them (SPEC §13).
        XCTAssertEqual(code.components(separatedBy: "requestOptions: requestOptions").count - 1, 2, code)
        XCTAssertTrue(code.contains("continuation: continuation,"), code)
        // Same OperationInfo as the walk: hooks see the walking operation.
        XCTAssertEqual(code.components(separatedBy: "operation: \"ListThings\"").count - 1, 2, code)
    }

    func testThePageSiblingTakesNoItemCap() {
        let service = ServiceDefinition(name: "Things", operations: [listThings(query: [statusParam])])
        let code = emitService(service, schemas: schemas)
        let pageOptions = code.components(separatedBy: "public struct ListPageThingOptions")[1]
            .components(separatedBy: "\n}\n")[0]
        XCTAssertTrue(pageOptions.contains("public var status: String?"), pageOptions)
        XCTAssertFalse(pageOptions.contains("maxItems"), pageOptions)
    }

    func testACapOnlyWalkGetsAnOptionlessSibling() {
        let service = ServiceDefinition(name: "Things", operations: [listThings()])
        let code = emitService(service, schemas: schemas)
        XCTAssertTrue(code.contains(
            "public func listPage(continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Thing> {"), code)
        XCTAssertFalse(code.contains("ListPageThingOptions"), code)
    }

    func testAnUnpaginatedOperationGetsNoSibling() {
        let service = ServiceDefinition(
            name: "Things",
            operations: [op("GetThing", method: "get", response: "Thing")])
        XCTAssertFalse(emitService(service, schemas: schemas).contains("Page"))
    }

    func testASiblingCollidingWithAnExistingMethodIsRefused() {
        let service = ServiceDefinition(
            name: "Things",
            operations: [
                listThings(),
                op("ListThingsPaged", method: "listPage", response: "Thing"),
            ])
        let problems = pageSiblingProblems([service], schemas: schemas)
        XCTAssertEqual(problems.count, 1, "\(problems)")
        XCTAssertTrue(problems[0].contains("ListThings"), problems[0])
        XCTAssertTrue(problems[0].contains("ThingsService.listPage"), problems[0])
    }

    func testASiblingTypeCollidingWithAnExistingTypeIsRefused() {
        // A walking method named `listPage` both takes the sibling's name and
        // already declares `ListPageThingOptions`, the struct the sibling needs;
        // each collision is reported on its own.
        let clash = ServiceDefinition(
            name: "Things",
            operations: [
                listThings(query: [statusParam]),
                op("Clash", method: "listPage", query: [statusParam]),
            ])
        let problems = pageSiblingProblems([clash], schemas: schemas)
        XCTAssertTrue(problems.contains { $0.contains("ThingsService.listPage") }, "\(problems)")
        XCTAssertTrue(problems.contains { $0.contains("ListPageThingOptions") && $0.contains("Clash") }, "\(problems)")
    }

    func testTheCommittedSpecHasNoSiblingCollisions() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("openapi.json"))
        let spec = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let verbs = loadGeneratedVerbs(path: root.appendingPathComponent("spec/generated-verbs.json").path)
        let (operations, specSchemas) = parseAllOperations(spec: spec, emittableVerbs: verbs)
        let services = groupOperations(operations, schemas: specSchemas)

        XCTAssertEqual(pageSiblingProblems(Array(services.values), schemas: specSchemas), [])
        // 63 link-paginated operations (62 bare arrays and GetPersonProgress),
        // and no cursor-style one, get a sibling.
        XCTAssertEqual(operations.filter(hasPageSibling).count, 63)
        XCTAssertFalse(operations.contains { hasPageSibling($0) && ["PollEvents", "PollInbox"].contains($0.operationId) })
    }
}
