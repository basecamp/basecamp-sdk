import Foundation
import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// The one-pass person decode against the pipeline it replaced.
///
/// `BaseService` used to rewrite every body that mentioned `personable_type`
/// (`normalizePersonIds`: `JSONSerialization` in, rewrite, `JSONSerialization`
/// out) and then decode it. A generated `Person` now labels a sentinel while it
/// decodes (`KeyedDecodingContainer.decodePersonID`). The oracle here is that
/// old pipeline run for real — normalize, then decode — and the new path must
/// give the same person, or fail where it failed, on every body.
///
/// Decoding a normalized body runs the new decoder too, and that is sound as
/// an oracle: the normalizer turns every sentinel it labels into the number
/// `0`, so the one-pass label never fires on its output, and on a body it
/// left alone (no `personable_type`) the one pass never labels either.
final class PersonIdDecodeTests: XCTestCase {

    /// The 74 inputs of the person-id corpus (`FlexibleIntTests`).
    private static let corpus: [String] = [
        "7",
        "0",
        "-0",
        "+0",
        "+7",
        "-7",
        "007",
        "+007",
        "-007",
        "0009223372036854775807",
        "0000000000000000000000009",
        "",
        " ",
        "+",
        "-",
        " 7",
        "7 ",
        " 7 ",
        "\n7",
        "7\n",
        "\t7",
        "7\t",
        "1_0",
        "1_2",
        "0x10",
        "0b11",
        "0o17",
        "010",
        "0X1F",
        "7x",
        "x7",
        "12.0",
        "1e3",
        "12,3",
        "basecamp",
        "campfire",
        "LocalPerson",
        "\u{FF11}\u{FF12}\u{FF13}",
        "\u{FF17}",
        "\u{0660}\u{0661}\u{0662}",
        "\u{09ED}",
        "\u{06F7}",
        "9223372036854775806",
        "9223372036854775807",
        "9223372036854775808",
        "9223372036854775809",
        "-9223372036854775807",
        "-9223372036854775808",
        "-9223372036854775809",
        "18446744073709551614",
        "18446744073709551615",
        "18446744073709551616",
        "18446744073709551615x",
        "18446744073709551616x",
        "1844674407370955161x",
        "-18446744073709551615x",
        "-18446744073709551616x",
        "99999999999999999999999",
        "99999999999999999999999x",
        "00000000000000000000018446744073709551616",
        "0000000000000000000009223372036854775807",
        "9007199254740991",
        "9007199254740992",
        "9007199254740993",
        "90071992547409931",
        "-9007199254740993",
        "+9223372036854775807",
        "+9223372036854775808",
        "00",
        "0000",
        "-00",
        "\u{0660}",
        "\u{09ED}7",
        "7\u{09ED}",
    ]

    private static func quoted(_ raw: String) -> String {
        String(data: try! JSONEncoder().encode(raw), encoding: .utf8)!
    }

    private static let ids: [String?] = corpus.map(quoted) + [
        "7", "-7", "0", "9223372036854775807", "9223372036854775808", "7.0", "1e3",
        "null", "true", "[]", "{}", nil,
    ]
    private static let types: [String?] = [#""User""#, #""LocalPerson""#, "null", "5", nil]
    private static let labels: [String?] = [#""spoofed""#, "null", "5", "{}", nil]

    private func body(id: String?, type: String?, label: String?, labelFirst: Bool) -> String {
        var members = [#""name":"x""#]
        if let label, labelFirst { members.append(#""system_label":"# + label) }
        if let id { members.append(#""id":"# + id) }
        if let type { members.append(#""personable_type":"# + type) }
        if let label, !labelFirst { members.append(#""system_label":"# + label) }
        return "{" + members.joined(separator: ",") + "}"
    }

    /// A decoded value as canonical JSON, or nil when the read failed.
    private func outcome<T: Codable>(_ type: T.Type, _ data: Data) -> Data? {
        guard let value = try? BaseService.decoder.decode(type, from: data) else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try! encoder.encode(value)
    }

    private func assertSame<T: Codable>(_ type: T.Type, _ text: String, file: StaticString = #filePath, line: UInt = #line) {
        let data = Data(text.utf8)
        let old = outcome(type, BaseService.normalizePersonIds(in: data))
        let new = outcome(type, data)
        XCTAssertEqual(
            old.map { String(decoding: $0, as: UTF8.self) },
            new.map { String(decoding: $0, as: UTF8.self) },
            text, file: file, line: line)
    }

    func testTheOnePassReadsEveryBodyAsNormalizeThenDecodeDid() {
        var compared = 0
        for id in Self.ids {
            for type in Self.types {
                for label in Self.labels {
                    for labelFirst in [true, false] where label != nil || labelFirst {
                        assertSame(Person.self, body(id: id, type: type, label: label, labelFirst: labelFirst))
                        compared += 1
                    }
                }
            }
        }
        XCTAssertEqual(compared, Self.ids.count * Self.types.count * (Self.labels.count * 2 - 1))
    }

    private struct Envelope: Codable {
        let creator: Person
        let people: [Person]
    }

    func testNestedPeopleReadAsTheyDid() {
        for raw in Self.corpus {
            let person = #"{"id":"# + Self.quoted(raw) + #","name":"x","personable_type":"User"}"#
            let untyped = #"{"id":"# + Self.quoted(raw) + #","name":"y"}"#
            assertSame(Envelope.self, #"{"creator":"# + person + #","people":["# + untyped + "," + person
                + #",{"id":7,"name":"z","personable_type":"User"}]}"#)
        }
    }

    func testASentinelIsLabelledWithoutAnyRewrite() throws {
        let labelled = try BaseService.decoder.decode(
            Person.self, from: Data(#"{"id":"campfire","name":"Campfire","personable_type":"LocalPerson"}"#.utf8))
        XCTAssertEqual(labelled.id, 0)
        XCTAssertEqual(labelled.systemLabel, "campfire")
        let untyped = try BaseService.decoder.decode(
            Person.self, from: Data(#"{"id":"campfire","name":"Campfire"}"#.utf8))
        XCTAssertEqual(untyped.id, 0)
        XCTAssertNil(untyped.systemLabel)
        XCTAssertThrowsError(try BaseService.decoder.decode(
            Person.self, from: Data(#"{"id":"9223372036854775808","name":"x","personable_type":"User"}"#.utf8)))
    }

    /// The differential above runs the new decoder on both sides, so a change
    /// to how it reads an ordinary `system_label` would move both alike. These
    /// pin the outcomes outright.
    func testTheWireLabelIsReadOnlyWhereNoSentinelLabels() throws {
        func decode(_ text: String) throws -> Person {
            try BaseService.decoder.decode(Person.self, from: Data(text.utf8))
        }
        let numeric = try decode(#"{"id":7,"name":"x","personable_type":"User","system_label":"kept"}"#)
        XCTAssertEqual(numeric.id, 7)
        XCTAssertEqual(numeric.systemLabel, "kept")
        let noID = try decode(#"{"name":"x","personable_type":"User","system_label":"kept"}"#)
        XCTAssertEqual(noID.id, 0)
        XCTAssertEqual(noID.systemLabel, "kept")
        XCTAssertThrowsError(try decode(#"{"id":7,"name":"x","personable_type":"User","system_label":{}}"#))
        for text in [
            #"{"system_label":{},"id":"basecamp","name":"x","personable_type":"LocalPerson"}"#,
            #"{"id":"basecamp","name":"x","personable_type":"LocalPerson","system_label":{}}"#,
        ] {
            let person = try decode(text)
            XCTAssertEqual(person.id, 0)
            XCTAssertEqual(person.systemLabel, "basecamp")
        }
    }
}
