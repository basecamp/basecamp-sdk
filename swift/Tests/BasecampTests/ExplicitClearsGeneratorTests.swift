import XCTest

@testable import BasecampGenerator

/// The generator half of SPEC §18 "Explicit Clears": a replace whose
/// x-basecamp-write-semantics lists explicitClears fills each unset member
/// with its clear (or its explicitClearDefaults source) in the generated body
/// construction, and every declaration it cannot render is refused by name.
final class ExplicitClearsGeneratorTests: XCTestCase {
    private let schemas: [String: Any] = [
        "Thing": ["type": "object", "properties": ["id": ["type": "integer"]]],
        "ReplaceThingRequestContent": [
            "type": "object",
            "required": ["name"],
            "properties": [
                "name": ["type": "string"],
                "note": ["type": "string"],
                "tag_ids": ["type": "array", "items": ["type": "integer"]],
                "pinned": ["type": "boolean"],
                "due_on": ["type": "string"],
                "starts_on": ["type": "string"],
                "notify": ["type": "boolean"],
                "kept": ["type": "boolean"],
                "shape": ["$ref": "#/components/schemas/Thing"],
            ],
        ],
        "ReplaceLooseRequestContent": [
            "type": "object",
            "properties": [
                "title": ["type": "string"],
                "body": ["type": "string"],
            ],
        ],
    ]

    private func operation(
        _ id: String, body: String, semantics: [String: Any]?
    ) -> ParsedOperation {
        var op: [String: Any] = [
            "operationId": id,
            "tags": ["Things"],
            "parameters": [["name": "thingId", "in": "path", "required": true, "schema": ["type": "integer"]]],
            "requestBody": ["required": true, "content": ["application/json": ["schema": ["$ref": "#/components/schemas/\(body)"]]]],
            "responses": ["200": ["content": ["application/json": ["schema": ["$ref": "#/components/schemas/Thing"]]]]],
        ]
        if let semantics { op["x-basecamp-write-semantics"] = semantics }
        return parseOperation(path: "/{accountId}/things/{thingId}.json", method: "put", operation: op, schemas: schemas)!
    }

    private var replaceThing: ParsedOperation {
        operation("ReplaceThing", body: "ReplaceThingRequestContent", semantics: [
            "mode": "replace", "clearsOmitted": true,
            "preservedOnOmission": ["kept"],
            "explicitClears": ["note", "tag_ids", "pinned", "due_on", "starts_on"],
            "explicitClearDefaults": ["due_on": "starts_on"],
        ])
    }

    private func code(_ ops: [ParsedOperation]) -> String {
        emitService(ServiceDefinition(name: "Things", operations: ops), schemas: schemas)
    }

    func testTheParserReadsTheDeclaration() {
        let op = replaceThing
        XCTAssertEqual(op.explicitClears, ["note", "tag_ids", "pinned", "due_on", "starts_on"])
        XCTAssertEqual(op.explicitClearDefaults, ["due_on": "starts_on"])
        XCTAssertEqual(op.preservedOnOmission, ["kept"])
        XCTAssertEqual(explicitClearProblems(op), [])
    }

    /// Each listed member gets the clear its schema type spells, the default
    /// reads the caller's own source member, and the call sends the filled copy.
    func testEachListedMemberIsFilledWithItsClear() {
        let code = code([replaceThing])
        XCTAssertTrue(code.contains("        var body = req\n"))
        XCTAssertTrue(code.contains("        if body.note == nil { body.note = \"\" }"))
        XCTAssertTrue(code.contains("        if body.tagIds == nil { body.tagIds = [] }"))
        XCTAssertTrue(code.contains("        if body.pinned == nil { body.pinned = false }"))
        XCTAssertTrue(code.contains("        if body.dueOn == nil { body.dueOn = req.startsOn ?? \"\" }"))
        XCTAssertTrue(code.contains("        if body.startsOn == nil { body.startsOn = \"\" }"))
        XCTAssertTrue(code.contains("            body: body,"))
        XCTAssertFalse(code.contains("            body: req,"))
        // A required member always has the caller's value: no no-member guard.
        XCTAssertFalse(code.contains("if req.name != nil"))
    }

    /// Never filled: required members, carve-outs, the notify directive, or
    /// anything the declaration does not list; and no fill ever spells null.
    func testOnlyListedMembersAreFilled() {
        let code = code([replaceThing])
        for member in ["name", "notify", "kept", "shape"] {
            XCTAssertFalse(code.contains("body.\(member) ="), "\(member) must not be filled")
        }
        XCTAssertFalse(code.contains("= nil }"))
        XCTAssertFalse(code.contains("NSNull"))
    }

    /// With no required member, the fill runs only when the caller set one, so
    /// a request with nothing set goes out as is.
    func testWithNoRequiredMemberTheFillRunsOnlyWhenTheCallerSetOne() {
        let loose = operation("ReplaceLoose", body: "ReplaceLooseRequestContent", semantics: [
            "explicitClears": ["title", "body"],
        ])
        let code = code([loose])
        XCTAssertTrue(code.contains("        if req.body != nil || req.title != nil {\n"
            + "            if body.title == nil { body.title = \"\" }\n"
            + "            if body.body == nil { body.body = \"\" }\n"
            + "        }"))
    }

    /// An operation declaring none renders exactly as before.
    func testAnOperationWithoutTheDeclarationIsUntouched() {
        let plain = operation("ReplaceThing", body: "ReplaceThingRequestContent", semantics: ["mode": "replace"])
        let code = code([plain])
        XCTAssertTrue(code.contains("            body: req,"))
        XCTAssertFalse(code.contains("var body = req"))
        XCTAssertFalse(code.contains("Explicit Clears"))
    }

    func testTheDocCommentNamesEachClear() {
        let code = code([replaceThing])
        XCTAssertTrue(code.contains("`note` as `\"\"`, `tagIds` as `[]`, `pinned` as `false`"))
        XCTAssertTrue(code.contains("/// An unset `dueOn` beside a set `startsOn` is sent as `startsOn`."))
    }

    // MARK: - refusals, each naming the field

    private func problems(_ semantics: [String: Any]) -> [String] {
        explicitClearProblems(operation("ReplaceThing", body: "ReplaceThingRequestContent", semantics: semantics))
    }

    func testAFieldAbsentFromTheRequestIsRefused() {
        XCTAssertEqual(problems(["explicitClears": ["ghost"]]),
                       ["ReplaceThing: explicitClears field `ghost` is not a member of the request body"])
    }

    func testAFieldWithNoSpellableClearIsRefused() {
        let found = problems(["explicitClears": ["shape"]])
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(found[0].contains("`shape`") && found[0].contains("no clear this generator can spell"), found[0])
    }

    func testARequiredMemberIsRefused() {
        XCTAssertEqual(problems(["explicitClears": ["name"]]),
                       ["ReplaceThing: explicitClears field `name` is a required member; the caller always sets it"])
    }

    func testACarveOutIsRefused() {
        XCTAssertEqual(problems(["explicitClears": ["kept"], "preservedOnOmission": ["kept"]]),
                       ["ReplaceThing: explicitClears field `kept` is a preservedOnOmission carve-out, which is never filled"])
    }

    func testABadDefaultIsRefused() {
        XCTAssertEqual(problems(["explicitClears": ["note"], "explicitClearDefaults": ["due_on": "starts_on"]]),
                       ["ReplaceThing: explicitClearDefaults field `due_on` is not in explicitClears"])
        XCTAssertEqual(problems(["explicitClears": ["due_on"], "explicitClearDefaults": ["due_on": "ghost"]]),
                       ["ReplaceThing: explicitClearDefaults source `ghost` for `due_on` is not a member of the request body"])
        XCTAssertEqual(problems(["explicitClears": ["note"], "explicitClearDefaults": ["note": "pinned"]]),
                       ["ReplaceThing: explicitClearDefaults source `pinned` (Bool) cannot fill `note` (String)"])
    }

    /// The live spec's declarations all render: nothing in openapi.json trips
    /// a refusal, and each declaring operation is one the generator fills.
    func testTheSpecDeclarationsAllRender() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("openapi.json"))
        let spec = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let verbs = loadGeneratedVerbs(path: root.appendingPathComponent("spec/generated-verbs.json").path)
        let ops = parseAllOperations(spec: spec, emittableVerbs: verbs).operations
        let declaring = ops.filter { !$0.explicitClears.isEmpty }
        XCTAssertEqual(
            Set(declaring.map(\.operationId)),
            ["ReplaceTodo", "UpdateTodolistOrGroup", "ReplaceDocument", "ReplaceScheduleEntry",
             "UpdateCloudFile", "UpdateGoogleDocument"])
        for op in declaring {
            XCTAssertEqual(explicitClearProblems(op), [], op.operationId)
            XCTAssertFalse(explicitClearFill(op).lines.isEmpty, op.operationId)
        }
    }
}
