import Foundation
import XCTest

@testable import BasecampGenerator

/// The generator's refusals for open enums and nested instants, and the open
/// enum's doc comment. The refusals are `fatalError`s in the generator run, so
/// these pin the functions that decide them.
final class OpenEnumAndInstantGeneratorTests: XCTestCase {
    private let instant: [String: Any] = ["type": "string", "format": "date-time"]

    // MARK: - Nested instants

    /// A direct `Date` member sorted before a `[Date]` one must not hide it.
    func testANestedInstantAfterADirectOneIsRefused() {
        let schemas: [String: Any] = [
            "Event": ["type": "object", "properties": [
                "at": instant,
                "zz_history": ["type": "array", "items": instant],
            ]],
        ]
        let refusals = nestedInstantRefusals(schemaName: "Event", schemas: schemas, typedDates: true)
        XCTAssertEqual(refusals.count, 1, "\(refusals)")
        XCTAssertTrue(refusals.first?.hasPrefix("Event.zz_history: [Date]") == true, "\(refusals)")
    }

    func testEveryNestedPlacementIsRefusedAndADirectOneIsNot() {
        let schemas: [String: Any] = [
            "Event": ["type": "object", "properties": [
                "a": ["type": "array", "items": instant],
                "b": ["type": "object", "additionalProperties": instant],
                "c": ["type": ["string", "null"], "format": "date-time"],
                "d": ["type": "array", "items": ["type": ["string", "null"], "format": "date-time"]],
                "e": ["type": "string", "format": "date"],
            ]],
        ]
        let refusals = nestedInstantRefusals(schemaName: "Event", schemas: schemas, typedDates: true)
        XCTAssertEqual(refusals.map { $0.prefix(while: { $0 != ":" }) }, ["Event.a", "Event.b", "Event.d"])
        XCTAssertEqual(nestedInstantRefusals(schemaName: "Event", schemas: schemas, typedDates: false), [])
    }

    /// A map typealias of instants is `[String: Date]`: refused, not let
    /// through because its value type alone reads `Date`.
    func testAMapTypealiasOfInstantsIsRefused() {
        let schemas: [String: Any] = [
            "Stamps": ["type": "object", "additionalProperties": instant],
            "Days": ["type": "object", "additionalProperties": ["type": "string", "format": "date"]],
        ]
        XCTAssertEqual(nestedInstantRefusals(schemaName: "Stamps", schemas: schemas, typedDates: true).count, 1)
        XCTAssertEqual(nestedInstantRefusals(schemaName: "Days", schemas: schemas, typedDates: true), [])
    }

    // MARK: - Open enums

    func testOnlyTheJsonBooleanTrueMarksAnEnumOpen() {
        let data = Data("""
            {"components": {"schemas": {
              "Yes": {"type": "string", "enum": ["a"], "x-basecamp-open-enum": true},
              "One": {"type": "string", "enum": ["a"], "x-basecamp-open-enum": 1},
              "Text": {"type": "string", "enum": ["a"], "x-basecamp-open-enum": "true"},
              "False": {"type": "string", "enum": ["a"], "x-basecamp-open-enum": false},
              "Missing": {"type": "string", "enum": ["a"]}
            }}}
            """.utf8)
        let strict = strictlyOpenEnumComponents(openapiData: data)
        XCTAssertEqual(strict, ["Yes"])
        let one: [String: Any] = ["type": "string", "enum": ["a"], "x-basecamp-open-enum": NSNumber(value: 1)]
        XCTAssertNotNil(openEnumRefusal(schemaName: "One", schema: one, strictOpenEnums: strict))
        let yes: [String: Any] = ["type": "string", "enum": ["a"], "x-basecamp-open-enum": true]
        XCTAssertNil(openEnumRefusal(schemaName: "Yes", schema: yes, strictOpenEnums: strict))
    }

    func testAnEmptyEnumIsRefused() {
        let empty: [String: Any] = ["type": "string", "enum": [String](), "x-basecamp-open-enum": true]
        let problem = openEnumRefusal(schemaName: "Empty", schema: empty, strictOpenEnums: ["Empty"])
        XCTAssertTrue(problem?.contains("no values") == true, "\(String(describing: problem))")
    }

    /// The schema's description — which cites the bc3 file the values come
    /// from — is the type's doc comment, every line of it.
    func testTheSchemaDescriptionIsTheTypesDocComment() {
        let schema: [String: Any] = [
            "type": "string", "enum": ["active", "trashed"], "x-basecamp-open-enum": true,
            "description": "A recording's status. Values from bc3 app/models/recording/status.rb\r\nSecond line.\n\nAfter a blank.",
        ]
        let code = emitEntityModel(schemaName: "RecordingStatus", schemas: ["RecordingStatus": schema], strictOpenEnums: ["RecordingStatus"])
        let header = code.components(separatedBy: "public struct RecordingStatus")[0]
        XCTAssertTrue(header.contains("""
            /// A recording's status. Values from bc3 app/models/recording/status.rb
            /// Second line.
            ///
            /// After a blank.
            ///
            /// An open enum (SPEC §10, Open Enums)
            """), header)
        for line in header.split(separator: "\n") where !line.hasPrefix("//") && !line.hasPrefix("import") {
            XCTFail("non-comment line before the type: \(line)")
        }
    }
}
